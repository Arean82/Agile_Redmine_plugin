# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Retrospective action items of one sprint: read under view_sprint_board, write
# under edit_sprint_board, scoped to the sprint's project.
class AgileRetroActionsController < ApplicationController
  accept_api_auth :index, :create, :update, :destroy

  before_action :find_sprint_from_sprint_id, :only => [:index, :create]
  before_action :find_action, :only => [:update, :destroy]
  before_action :authorize

  def index
    respond_to do |format|
      format.html { redirect_to retrospective_sprint_path(@sprint) }
      format.api { render :json => actions_json(@sprint) }
    end
  end

  def create
    action = @sprint.retro_actions.build(:project_id => @sprint.project_id,
                                         :created_by_id => User.current.id)
    action.description = params[:description].to_s.strip
    action.owner_id = params[:owner_id].presence
    action.due_date = params[:due_date].presence

    if action.description.blank?
      respond_to do |format|
        format.html do
          flash[:error] = l(:error_retro_action_description_blank)
          redirect_to retrospective_sprint_path(@sprint)
        end
        format.api { render_api_errors(l(:error_retro_action_description_blank)) }
      end
      return
    end

    if action.save
      respond_to do |format|
        format.html do
          flash[:notice] = l(:notice_retro_action_saved)
          redirect_to retrospective_sprint_path(@sprint)
        end
        format.api { render :json => { :action => action.as_json }, :status => :created }
      end
    else
      respond_to do |format|
        format.html do
          flash[:error] = action.errors.full_messages.join(', ')
          redirect_to retrospective_sprint_path(@sprint)
        end
        format.api { render_api_errors(action.errors.full_messages.join(', ')) }
      end
    end
  end

  def update
    action = @action
    if params.key?(:description)
      action.description = params[:description].to_s.strip
    end
    if params.key?(:owner_id)
      action.owner_id = params[:owner_id].presence
    end
    if params.key?(:due_date)
      action.due_date = params[:due_date].presence
    end
    if params.key?(:done)
      action.done_on = truthy?(params[:done]) ? (action.done_on || Date.today) : nil
    end

    if action.save
      respond_to do |format|
        format.html do
          flash[:notice] = l(:notice_retro_action_saved)
          redirect_to retrospective_sprint_path(action.sprint)
        end
        format.api { render :json => { :action => action.as_json } }
      end
    else
      respond_to do |format|
        format.html do
          flash[:error] = action.errors.full_messages.join(', ')
          redirect_to retrospective_sprint_path(action.sprint)
        end
        format.api { render_api_errors(action.errors.full_messages.join(', ')) }
      end
    end
  end

  def destroy
    sprint = @action.sprint
    @action.destroy
    respond_to do |format|
      format.html do
        flash[:notice] = l(:notice_successful_delete)
        redirect_to retrospective_sprint_path(sprint)
      end
      format.api { render_api_ok }
    end
  end

  private

  def truthy?(value)
    ['1', 'true', 'on', 'yes'].include?(value.to_s.strip.downcase)
  end

  def find_sprint_from_sprint_id
    @sprint = Sprint.find_by(:id => params[:sprint_id])
    render_404 and return if @sprint.nil?

    @project = @sprint.project
  end

  def find_action
    @action = AgileRetroAction.find_by(:id => params[:id])
    render_404 and return if @action.nil?

    @project = @action.project
  end

  def actions_json(sprint)
    actions = AgileRetroAction.for_sprint(sprint)
    {
      :sprint_id => sprint.id,
      :total_count => actions.size,
      :stats => sprint.retro_action_stats,
      :actions => actions.map(&:as_json)
    }
  end
end
