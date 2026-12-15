# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The XP dashboard: pairing time, build pass rate and the share of technical
# work. Reading is gated by the XP practices — the page needs `pairing`, the
# build history needs `ci_status` — and by the view_sprint_board permission.
class AgileXpController < ApplicationController
  menu_item :agile_xp
  accept_api_auth :index, :pairing, :ci_history

  helper :scrum

  before_action :find_project_by_project_id
  before_action :authorize
  before_action :require_pairing_practice, :only => [:index, :pairing]
  before_action :require_ci_status_practice, :only => [:ci_history]

  def index
    load_metrics

    respond_to do |format|
      format.html
      format.api { render :json => index_json }
    end
  end

  def pairing
    load_metrics

    respond_to do |format|
      format.html { redirect_to project_agile_xp_path(@project, :from => @from, :to => @to) }
      format.api { render :json => { :project_id => @project.id, :from => @from, :to => @to,
                                     :pairing => @pairing } }
    end
  end

  def ci_history
    load_metrics

    respond_to do |format|
      format.html
      format.api { render :json => { :project_id => @project.id, :from => @from, :to => @to,
                                     :history => @ci_history } }
    end
  end

  private

  def load_metrics
    @from = parse_date(params[:from]) || (Date.today - 30)
    @to = parse_date(params[:to]) || Date.today
    @to = @from if @to < @from
    issues = @project.issues.visible.to_a
    metrics = Scrum::XpMetrics.new(issues, @from, @to,
                                   :spike_tracker_ids => Scrum::Setting.spike_tracker_ids,
                                   :refactor_tracker_ids => Scrum::Setting.refactor_tracker_ids)
    @pairing = metrics.pairing
    @ci = metrics.ci
    @technical_work = metrics.technical_work
    @ci_history = ci_history_rows
    user_ids = @pairing[:per_member].map { |row| row[:user_id] } +
               @pairing[:pairs].flat_map { |pair| [pair[:driver_id], pair[:navigator_id]] }
    @users = User.where(:id => user_ids.uniq).index_by(&:id)
  end

  # The newest build states reported inside the range, with the issue subject so
  # the table needs no per-row query.
  def ci_history_rows
    ids = @project.issues.visible.select(:id)
    statuses = AgileCiStatus.where(:issue_id => ids)
                            .where('reported_at >= ? AND reported_at < ?',
                                   @from.to_time, (@to + 1).to_time)
                            .recent
                            .limit(50)
                            .to_a
    subjects = Issue.where(:id => statuses.map(&:issue_id).uniq).pluck(:id, :subject).to_h
    statuses.map do |status|
      {:issue_id => status.issue_id, :subject => subjects[status.issue_id].to_s,
       :state => status.state, :ref => status.ref, :url => status.url,
       :reported_at => status.reported_at}
    end
  end

  def parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def index_json
    {
      :project_id => @project.id,
      :from => @from, :to => @to,
      :pairing => @pairing,
      :ci => @ci,
      :technical_work => @technical_work
    }
  end
end
