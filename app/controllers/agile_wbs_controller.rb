# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class AgileWbsController < ApplicationController
  menu_item :agile_wbs
  accept_api_auth :index, :reparent, :create_child
  before_action :find_project_by_project_id
  before_action :authorize

  def index
    @filter_sprint_id = params[:sprint_id].presence
    @filter_tracker_id = params[:tracker_id].presence
    @filter_work_type = %w[spike refactor].include?(params[:work_type].to_s) ? params[:work_type].to_s : nil
    scope = @project.issues.visible.where(:parent_id => nil)
    scope = scope.where(:sprint_id => @filter_sprint_id) if @filter_sprint_id
    scope = scope.where(:tracker_id => @filter_tracker_id) if @filter_tracker_id
    if @filter_work_type
      tracker_ids = @filter_work_type == 'spike' ? Scrum::Setting.spike_tracker_ids : Scrum::Setting.refactor_tracker_ids
      scope = scope.where(:tracker_id => tracker_ids)
    end
    @wbs_roots = scope.includes(:status, :assigned_to, :tracker, :fixed_version)
                      .order(:id)
                      .to_a
    @filter_sprints = @project.module_enabled?(:scrum) ? @project.sprints.order(:sprint_start_date).to_a : []
    @filter_trackers = @project.trackers.sort_by(&:name)
    root_ids = @wbs_roots.map(&:root_id).uniq
    all_issues = if root_ids.any?
                   Issue.where(:root_id => root_ids)
                        .visible
                        .includes(:status, :assigned_to, :tracker, :fixed_version)
                        .order(:lft)
                        .to_a
                 else
                   []
                 end
    @wbs_children_by_parent = all_issues.group_by(&:parent_id)
    @wbs_rollups = Scrum::WbsRollup.compute(@wbs_roots, @wbs_children_by_parent)
    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :project_id => @project.id,
          :filters => { :sprint_id => @filter_sprint_id, :tracker_id => @filter_tracker_id,
                        :work_type => @filter_work_type },
          :nodes => wbs_json_nodes(@wbs_roots)
        }
      }
    end
  end

  def reparent
    issue = @project.issues.visible.find_by(:id => params[:issue_id])
    return render(:json => { :ok => false, :error => l(:error_issue_not_found) }, :status => :not_found) unless issue
    return render(:json => { :ok => false, :error => l(:notice_not_authorized) }, :status => :forbidden) unless User.current.allowed_to?(:edit_issues, @project)

    new_parent_id = params[:parent_id].presence
    if new_parent_id
      parent = @project.issues.visible.find_by(:id => new_parent_id)
      return render(:json => { :ok => false, :error => l(:error_issue_not_found) }, :status => :not_found) unless parent
      issue.parent_issue_id = parent.id
    else
      issue.parent_issue_id = nil
    end

    if issue.save
      render :json => { :ok => true, :issue_id => issue.id, :parent_id => issue.parent_id }
    else
      render :json => { :ok => false, :error => issue.errors.full_messages.join(', ') }, :status => :unprocessable_entity
    end
  end

  def create_child
    parent = @project.issues.visible.find_by(:id => params[:parent_id])
    return render(:json => { :ok => false, :error => l(:error_issue_not_found) }, :status => :not_found) unless parent
    return render(:json => { :ok => false, :error => l(:notice_not_authorized) }, :status => :forbidden) unless User.current.allowed_to?(:add_issues, @project)

    tracker = @project.trackers.find_by(:id => params[:tracker_id]) || parent.tracker
    return render(:json => { :ok => false, :error => l(:error_no_tracker_in_project) }, :status => :unprocessable_entity) unless tracker
    tracker_id = tracker.id
    child = Issue.new(
      :project => parent.project,
      :author => User.current,
      :tracker_id => tracker_id,
      :parent_issue_id => parent.id,
      :subject => params[:subject].to_s.strip
    )
    child.sprint_id = parent.sprint_id if @project.module_enabled?(:scrum) && parent.respond_to?(:sprint_id)

    if child.save
      render :json => { :ok => true, :issue => { :id => child.id, :subject => child.subject } }
    else
      render :json => { :ok => false, :error => child.errors.full_messages.join(', ') }, :status => :unprocessable_entity
    end
  end

  private

  def wbs_json_nodes(issues)
    issues.map do |issue|
      {
        :id => issue.id,
        :subject => issue.subject,
        :tracker_id => issue.tracker_id,
        :status_id => issue.status_id,
        :assigned_to_id => issue.assigned_to_id,
        :rollup => @wbs_rollups[issue.id],
        :children => wbs_json_nodes(@wbs_children_by_parent[issue.id] || [])
      }
    end
  end
end
