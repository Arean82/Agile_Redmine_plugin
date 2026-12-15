# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The agile_sprints REST surface: list, show with sums, create, update and delete.
# Reads follow view_sprint_board, writes follow manage_sprints, and every action
# accepts an API key.
class AgileSprintsController < ApplicationController
  accept_api_auth :index, :show, :create, :update, :destroy

  before_action :find_project_by_project_id, :only => [:index, :create]
  before_action :find_sprint, :only => [:show, :update, :destroy]
  before_action :authorize

  SHARING_BY_CODE = {0 => 'none', 1 => 'descendants', 2 => 'hierarchy', 3 => 'tree', 4 => 'system'}.freeze
  STATUS_BY_CODE = {0 => 'open', 1 => 'open', 2 => 'closed'}.freeze

  def index
    sprints = @project.sprints
    sprints = sprints.where('name LIKE ?', "%#{params[:name]}%") if params[:name].present?

    if params[:status].present?
      case params[:status]
      when 'active'
        today = Date.today
        sprints = sprints.where(:status => 'open')
                         .where('sprint_start_date <= ? AND sprint_end_date >= ?', today, today)
      when 'open', 'closed'
        sprints = sprints.where(:status => params[:status])
      else
        render_api_errors(translate(:error_agile_sprints_invalid_status))
        return
      end
    end

    from = parameter_date(:from)
    to = parameter_date(:to)
    return if from == :invalid || to == :invalid

    sprints = sprints.where('sprint_end_date >= ?', from) if from
    sprints = sprints.where('sprint_start_date <= ?', to) if to
    sprints = sprints.where('shared = ? OR project_id = ?', true, @project.id) if truthy?(params[:include_shared])

    total = sprints.count
    limit = sprint_limit
    offset = [params[:offset].to_i, 0].max
    rows = sprints.order(:sprint_start_date, :id).limit(limit).offset(offset)

    render_payload({
      :project_id => @project.id,
      :project_name => @project.name,
      :sprints => rows.map { |sprint| sprint_json(sprint) },
      :total_count => total,
      :offset => offset,
      :limit => limit
    }, 'sprints')
  end

  def show
    payload = sprint_json(@sprint).merge(:sprint => sums_json(@sprint))
    payload[:issues] = issue_rows(@sprint) if params[:include].to_s == 'issues'
    render_payload(payload, 'sprint')
  end

  def create
    sprint = @project.sprints.build(:user => User.current)
    apply_attributes(sprint)
    if sprint.save
      render_payload(sprint_json(sprint), 'sprint', :status => :created)
    else
      render_api_errors(sprint.errors.full_messages.join(', '))
    end
  end

  def update
    apply_attributes(@sprint)
    if @sprint.save
      head :no_content
    else
      render_api_errors(@sprint.errors.full_messages.join(', '))
    end
  end

  # Deleting a sprint keeps its issues: they are only unlinked from it.
  def destroy
    @sprint.issues.update_all(:sprint_id => nil)
    @sprint.destroy
    head :no_content
  end

  private

  def find_sprint
    @sprint = Sprint.find_by(:id => params[:id] || params[:sprint_id])
    render_404 and return if @sprint.nil?

    @project = @sprint.project
  end

  def apply_attributes(sprint)
    data = params[:agile_sprint] || {}
    sprint.name = data[:name] if data.key?(:name)
    sprint.description = data[:description] if data.key?(:description)
    sprint.sprint_goal = data[:goal] if data.key?(:goal)
    sprint.sprint_start_date = data[:start_date] if data.key?(:start_date)
    sprint.sprint_end_date = data[:end_date] if data.key?(:end_date)
    sprint.status = mapped_status(data[:status]) if data.key?(:status)
    sprint.sharing = mapped_sharing(data[:sharing]) if data.key?(:sharing)
  end

  def mapped_status(value)
    return value.to_s if %w(open active closed).include?(value.to_s)

    STATUS_BY_CODE.fetch(value.to_i, sprint_default_status)
  end

  def sprint_default_status
    'open'
  end

  def mapped_sharing(value)
    return value.to_s if Sprint::SHARING.include?(value.to_s)

    SHARING_BY_CODE.fetch(value.to_i, 'none')
  end

  # The same payload as JSON or as XML, so a client that speaks either format
  # reads the same fields.
  def render_payload(payload, root, options = {})
    respond_to do |format|
      format.json { render({:json => payload}.merge(options)) }
      format.xml { render({:xml => payload.to_xml(:root => root)}.merge(options)) }
    end
  end

  def sprint_json(sprint)
    {
      :id => sprint.id,
      :project_id => sprint.project_id,
      :name => sprint.name,
      :description => sprint.description,
      :goal => sprint.sprint_goal,
      :start_date => sprint.sprint_start_date,
      :end_date => sprint.sprint_end_date,
      :status => sprint.agile_status,
      :sharing => sprint.sharing
    }
  end

  def sums_json(sprint)
    issues = sprint.issues.visible
    sums = {
      :story_points => issues.sum { |issue| issue.story_points.to_f }.round(2),
      :done_ratio => issues.empty? ? 0 : (issues.sum { |issue| issue.done_ratio.to_i } / issues.size.to_f).round(1),
      :total_issues => issues.size
    }
    if User.current.allowed_to?(:view_time_entries, @project)
      sums[:estimated_hours] = issues.sum { |issue| issue.estimated_hours.to_f }.round(2)
      sums[:spent_hours] = issues.sum { |issue| issue.spent_hours.to_f }.round(2)
    end
    sums
  end

  def issue_rows(sprint)
    sprint.issues.visible.map do |issue|
      { :id => issue.id, :subject => issue.subject, :story_points => issue.story_points,
        :done_ratio => issue.done_ratio, :estimated_hours => issue.estimated_hours,
        :spent_hours => issue.spent_hours }
    end
  end

  def parameter_date(key)
    raw = params[key]
    return nil if raw.blank?

    Date.parse(raw.to_s)
  rescue ArgumentError
    render_api_errors(translate(:error_agile_sprints_invalid_date))
    :invalid
  end

  def sprint_limit
    value = params[:limit].to_i
    value = 25 if value <= 0
    [value, 100].min
  end

  def truthy?(value)
    ['1', 'true', 'on'].include?(value.to_s.strip.downcase)
  end

  def translate(key, options = {})
    I18n.t(key, **options)
  end
end
