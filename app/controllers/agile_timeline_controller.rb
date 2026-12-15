# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Issue history API: events or durations for a list of issues over a window.
# Every issue is loaded through Issue.visible, so a foreign or invisible id is
# skipped instead of answered.
class AgileTimelineController < ApplicationController
  accept_api_auth :index

  ALLOWED_FIELDS = %w(status_id assigned_to_id agile_sprint_id story_points estimated_hours
                      done_ratio fixed_version_id tracker_id priority_id category_id
                      parent_id start_date due_date).freeze
  MAX_ISSUES = 100
  DEFAULT_LIMIT = 20

  def index
    return render :json => { :errors => [l(:notice_not_authorized)] }, :status => :unauthorized unless User.current.logged?

    fields = requested_fields
    return if fields.nil?

    from = parse_time(params[:from])
    to = parse_time(params[:to]) || Time.current
    return if from == :invalid || to == :invalid

    mode = params[:mode].to_s == 'durations' ? 'durations' : 'events'
    count_only = truthy?(params[:count_only])
    sections = Array(params[:include]).map(&:to_s).reject(&:empty?)
    sprint_member = params.dig(:fields, 'agile_sprint_id', 'values').present?

    builder = Scrum::IssuesTimeline.new([], :fields => fields, :from => from, :to => to, :mode => mode,
                                              :include => sections, :count_only => count_only,
                                              :sprint_member => sprint_member)
    unknown = builder.unknown_sections
    if unknown.any?
      return render_error_json(l(:error_agile_timeline_unknown_section, :section => unknown.join(', ')))
    end
    if count_only && sections.any?
      return render_error_json(l(:error_agile_timeline_include_with_count_only))
    end

    scope = timeline_scope
    total = scope.count
    issues = page(scope)

    result = payload(builder, issues, total, count_only)
    return if performed?

    respond_to do |format|
      format.json { render :json => { :issues_timeline => result } }
      format.xml { render :xml => { :issues_timeline => result }.to_xml(:root => 'timeline') }
    end
  end

  private

  def payload(builder, issues, total, count_only)
    offset = [params[:offset].to_i, 0].max
    if count_only
      return { :total => total, :issues => issues.map { |issue| builder.count_entry(issue) } }
    end

    rows = []
    row_issues = []
    capped = false
    events_seen = 0
    issues.each do |issue|
      events = builder.events_mode? ? builder.events_count(issue) : 0
      if builder.events_mode? && events_seen + events > Scrum::IssuesTimeline::MAX_EVENTS
        if rows.empty?
          render_error_json(l(:error_agile_timeline_narrow_window))
          return nil
        end
        capped = true
        break
      end
      events_seen += events
      rows << (builder.events_mode? ? builder.events_entry(issue) : builder.durations_entry(issue))
      row_issues << issue
    end

    has_more = capped || ((offset + rows.size) < total)
    result = { :window => builder.window, :total => total, :has_more => has_more,
               :next_offset => (has_more && rows.any? ? offset + rows.size : nil) }
    result[:refs] = builder.refs(row_issues) if builder.section?('refs')
    result[:issues] = rows
    result
  end

  def render_error_json(message)
    render :json => { :errors => [message] }, :status => :unprocessable_entity
  end

  def timeline_scope
    scope = Issue.visible
    ids = Array(params[:issue_ids]).map(&:to_i).reject(&:zero?).uniq.first(MAX_ISSUES)
    scope = scope.where(:id => ids) unless ids.empty?

    sprint_ids = Array(params.dig(:fields, 'agile_sprint_id', 'values')).map(&:to_i).reject(&:zero?)
    if ids.empty? && sprint_ids.any?
      scope = scope.where(:sprint_id => sprint_ids).or(scope.where(:id => sprint_history_ids(sprint_ids)))
    end
    scope
  end

  # Issues that were in one of these sprints at any point: their current sprint plus
  # every journaled sprint change into them.
  def sprint_history_ids(sprint_ids)
    ids = Journal.joins(:details)
                 .where(:journalized_type => 'Issue')
                 .where(:journal_details => {:property => 'attr', :prop_key => 'sprint_id',
                                             :value => sprint_ids.map(&:to_s)})
                 .distinct.pluck(:journalized_id)
    ids.presence || [0]
  end

  def page(scope)
    limit = [[params[:limit].to_i, 1].max, MAX_ISSUES].min
    limit = [DEFAULT_LIMIT, MAX_ISSUES].min if params[:limit].blank?
    offset = [params[:offset].to_i, 0].max
    scope.order(:id).limit(limit).offset(offset).to_a
  end

  def truthy?(value)
    ['1', 'true', 'on'].include?(value.to_s.strip.downcase)
  end

  def requested_fields
    raw = params[:fields]
    return [] if raw.blank?

    names = []
    unknown = []
    if raw.respond_to?(:each_pair)
      raw.each_pair do |key, value|
        unless ALLOWED_FIELDS.include?(key.to_s)
          unknown << key.to_s
          next
        end
        wide = value == 'all' || value == ['all'] || (value.respond_to?(:key?) && value['values'].present?)
        names << key.to_s if wide
      end
    end
    if unknown.any?
      render :json => { :errors => [l(:error_agile_timeline_unknown_field, :field => unknown.join(', '))] },
             :status => :unprocessable_entity
      return nil
    end
    names
  end

  def parse_time(value)
    return nil if value.blank?

    parsed = Time.zone.parse(value.to_s)
    return parsed.utc if parsed

    render_error_json(l(:error_agile_timeline_invalid_date))
    :invalid
  rescue ArgumentError
    render_error_json(l(:error_agile_timeline_invalid_date))
    :invalid
  end
end
