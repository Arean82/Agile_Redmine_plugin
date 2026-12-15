# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class AgilePortfolioController < ApplicationController
  before_action :require_login
  accept_api_auth :index, :update_status

  def index
    return render_403 unless Scrum::Setting.enable_global_agile

    @projects = ScrumPortfolioOrder.sort_projects(Project.visible.to_a)
    @columns = {
      Project::STATUS_ACTIVE => { :label => l(:project_status_active), :projects => [] },
      Project::STATUS_CLOSED => { :label => l(:project_status_closed), :projects => [] },
      Project::STATUS_ARCHIVED => { :label => l(:project_status_archived), :projects => [] }
    }
    @projects.each do |p|
      col = @columns[p.status] || @columns[Project::STATUS_ACTIVE]
      col[:projects] << p
    end
    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :columns => @columns.map do |status_id, column|
            {
              :status => status_id,
              :label => column[:label],
              :projects => column[:projects].map do |project|
                {
                  :id => project.id,
                  :identifier => project.identifier,
                  :name => project.name,
                  :status => project.status,
                  :open_issues => project.issues.visible.open.count,
                  :progress => Scrum::ProjectProgress.for(project)[:percentage]
                }
              end
            }
          end
        }
      }
    end
  end

  def update_status
    return render(:json => { :ok => false }, :status => :forbidden) unless Scrum::Setting.enable_global_agile && User.current.admin?

    project = Project.find_by(:identifier => params[:project_id].to_s) || Project.find_by(:id => params[:project_id])
    return render(:json => { :ok => false }, :status => :not_found) unless project

    new_status = params[:status].to_i
    if [Project::STATUS_ACTIVE, Project::STATUS_CLOSED, Project::STATUS_ARCHIVED].include?(new_status)
      project.update_column(:status, new_status)
      # Optional manual ordering inside the column, so a drag also remembers the
      # position a card was dropped at.
      ScrumPortfolioOrder.record!(project, params[:position]) if params[:position].present?
      render :json => { :ok => true, :position => ScrumPortfolioOrder.find_by(:project_id => project.id)&.position }
    else
      render :json => { :ok => false }, :status => :unprocessable_entity
    end
  end
end
