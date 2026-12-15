# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class AgileKanbanController < ApplicationController
  menu_item :agile_kanban
  accept_api_auth :index, :move
  before_action :find_project_by_project_id
  before_action :authorize

  def index
    @statuses = IssueStatus.sorted.to_a
    @issues_by_status = @project.issues.visible.open
                                .includes(:tracker, :assigned_to, :priority, :category)
                                .order(:id)
                                .group_by(&:status_id)
    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :project_id => @project.id,
          :columns => @statuses.map do |status|
            issues = @issues_by_status[status.id] || []
            {
              :status_id => status.id,
              :status_name => status.name,
              :wip_limit => Scrum::Setting.wip_limit_for(status.id),
              :issues => issues.map do |issue|
                {
                  :id => issue.id,
                  :subject => issue.subject,
                  :tracker_id => issue.tracker_id,
                  :priority_id => issue.priority_id,
                  :assigned_to_id => issue.assigned_to_id,
                  :estimated_hours => issue.estimated_hours.to_f,
                  :spent_hours => issue.spent_hours.to_f,
                  :done_ratio => issue.done_ratio,
                  :due_date => issue.due_date
                }
              end
            }
          end
        }
      }
    end
  end

  def move
    issue = @project.issues.visible.find_by(:id => params[:issue_id])
    return render(:json => { :ok => false, :error => l(:error_issue_not_found) }, :status => :not_found) unless issue

    new_status = IssueStatus.find_by(:id => params[:status_id])
    return render(:json => { :ok => false, :error => l(:error_invalid_status) }, :status => :unprocessable_entity) unless new_status

    unless issue.new_statuses_allowed_to.include?(new_status)
      return render(:json => { :ok => false, :error => l(:error_new_status_no_allowed, :status_from => issue.status, :status_to => new_status) }, :status => :unprocessable_entity)
    end

    project_scope = @project.issues
    if Scrum::WipGuard.blocked?(project_scope, new_status.id, issue)
      return render(:json => { :ok => false, :error => Scrum::WipGuard.limit_message(new_status.id) },
                    :status => :unprocessable_entity)
    end

    wip_warning = nil
    if Scrum::WipGuard.exceeded?(project_scope, new_status.id, issue)
      wip_warning = l(:warning_wip_limit_exceeded, :status => new_status.name,
                                                     :limit => Scrum::Setting.wip_limit_for(new_status.id))
    end

    issue.init_journal(User.current)
    issue.status = new_status
    if issue.save
      render :json => { :ok => true, :wip_warning => wip_warning }
    else
      render :json => { :ok => false, :error => issue.errors.full_messages.join(', ') }, :status => :unprocessable_entity
    end
  end
end
