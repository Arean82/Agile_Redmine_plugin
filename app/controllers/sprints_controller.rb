# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class SprintsController < ApplicationController

  menu_item :sprint
  self.model_object = Sprint

  before_action :find_model_object,
                :only => [:show, :edit, :update, :destroy, :edit_effort, :update_effort, :burndown,
                          :stats, :sort, :spillover, :retrospective, :save_retrospective, :roadmap, :epics,
                          :user_stats, :burndown_data]
  before_action :find_project_from_association,
                :only => [:show, :edit, :update, :destroy, :edit_effort, :update_effort, :burndown,
                          :stats, :sort, :spillover, :retrospective, :save_retrospective, :roadmap, :epics,
                          :user_stats, :burndown_data]
  before_action :find_quick_note_issue, :only => [:quick_note]
  before_action :find_project_by_project_id,
                :only => [:index, :new, :create, :change_issue_status, :burndown_index,
                          :stats_index]
  before_action :find_pbis, :only => [:sort]
  before_action :find_subprojects,
                :only => [:burndown]
  before_action :filter_by_project,
                :only => [:burndown]
  before_action :calculate_stats, :only => [:show, :burndown, :stats]
  before_action :authorize

  accept_api_auth :index, :show, :create, :update, :destroy, :spillover, :change_issue_status, :user_stats, :burndown_data

  helper :custom_fields
  helper :scrum
  helper :timelog

  include Redmine::Utils::DateCalculation

  include Scrum::SprintBoardActions
  include Scrum::SprintEffortPlanning
  include Scrum::SprintBurndown
  include Scrum::SprintStatistics

  def index
    respond_to do |format|
      format.html {
        if (current_sprint = @project.current_sprint)
          redirect_to sprint_path(current_sprint)
        else
          render_error l(:error_no_sprints)
        end
      }
      format.api {
        @sprints = @project.sprints_and_product_backlogs
        render :json => {
          :sprints => @sprints.map do |sprint|
            {
              :id => sprint.id,
              :name => sprint.name,
              :start_date => sprint.sprint_start_date,
              :end_date => sprint.sprint_end_date,
              :status => sprint.status,
              :is_product_backlog => sprint.is_product_backlog,
              :shared => sprint.shared,
              :description => sprint.description
            }
          end
        }
      }
    end
  rescue => _exception
    render_404
  end

  def show
    if @sprint.is_product_backlog?
      redirect_to project_product_backlog_index_path(@project) and return
    end
    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :sprint => {
            :id => @sprint.id,
            :name => @sprint.name,
            :start_date => @sprint.sprint_start_date,
            :end_date => @sprint.sprint_end_date,
            :status => @sprint.status,
            :is_product_backlog => @sprint.is_product_backlog,
            :shared => @sprint.shared,
            :description => @sprint.description,
            :pbis => @sprint.pbis.map do |pbi|
              {
                :id => pbi.id,
                :subject => pbi.subject,
                :tracker_id => pbi.tracker_id,
                :tracker_name => pbi.tracker.name,
                :status_id => pbi.status_id,
                :status_name => pbi.status.name,
                :assigned_to_id => pbi.assigned_to_id,
                :assigned_to_name => pbi.assigned_to ? pbi.assigned_to.name : nil,
                :story_points => pbi.story_points,
                :position => pbi.position,
                :pending_effort => pbi.pending_effort_children,
                :spent_hours => pbi.spent_hours,
                :is_simple_pbi => pbi.is_simple_pbi?,
                :tasks => pbi.children.select { |c| c.is_task? }.map do |task|
                  {
                    :id => task.id,
                    :subject => task.subject,
                    :status_id => task.status_id,
                    :status_name => task.status.name,
                    :assigned_to_id => task.assigned_to_id,
                    :assigned_to_name => task.assigned_to ? task.assigned_to.name : nil,
                    :estimated_hours => task.estimated_hours,
                    :spent_hours => task.spent_hours,
                    :pending_effort => task.pending_effort
                  }
                end
              }
            end
          }
        }
      }
    end
  end

  def new
    @sprint = Sprint.new(:project => @project, :is_product_backlog => params[:create_product_backlog])
    if @sprint.is_product_backlog
      @sprint.name = l(:label_product_backlog)
      @sprint.sprint_start_date = @sprint.sprint_end_date = Date.today
    elsif @project.sprints.empty?
      @sprint.name = Scrum::Setting.default_sprint_name
      @sprint.sprint_start_date = Date.today
      @sprint.sprint_end_date = add_working_days(@sprint.sprint_start_date, Scrum::Setting.default_sprint_days - 1)
      @sprint.shared = Scrum::Setting.default_sprint_shared
    else
      last_sprint = @project.sprints.last
      result = last_sprint.name.match(/^(.*)(\d+)(.*)$/)
      @sprint.name = result.nil? ? Scrum::Setting.default_sprint_name : (result[1] + (result[2].to_i + 1).to_s + result[3])
      @sprint.description = last_sprint.description
      @sprint.sprint_start_date = next_working_date(last_sprint.sprint_end_date + 1)
      last_sprint_duration = last_sprint.sprint_end_date - last_sprint.sprint_start_date
      @sprint.sprint_end_date = next_working_date(@sprint.sprint_start_date + last_sprint_duration)
      @sprint.shared = last_sprint.shared
    end
  end

  def create
    is_product_backlog = !(params[:create_product_backlog].nil?)
    @sprint = Sprint.new(:user => User.current, :project => @project, :is_product_backlog => is_product_backlog)
    @sprint.safe_attributes = params[:sprint]
    if request.post? and @sprint.save
      if is_product_backlog
        @project.product_backlogs << @sprint
        raise 'Fail to update project with product backlog' unless @project.save!
      end
      respond_to do |format|
        format.html {
          flash[:notice] = l(:notice_successful_create)
          redirect_back_or_default settings_project_path(@project, :tab => is_product_backlog ? 'product_backlogs' : 'sprints')
        }
        format.api {
          render :json => {
            :sprint => {
              :id => @sprint.id,
              :name => @sprint.name,
              :status => @sprint.status,
              :start_date => @sprint.sprint_start_date,
              :end_date => @sprint.sprint_end_date,
              :shared => @sprint.shared,
              :description => @sprint.description
            }
          }, :status => :created
        }
      end
    else
      respond_to do |format|
        format.html { render :action => :new }
        format.api { render_validation_errors(@sprint) }
      end
    end
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  def edit
    @product_backlog = @sprint if @sprint.is_product_backlog
  end

  def update
    was_open = @sprint.status == 'open'
    @sprint.safe_attributes = params[:sprint]
    if @sprint.save
      # Check if automated sprint spillover is enabled and sprint was just closed
      notice_msg = l(:notice_successful_update)
      if was_open && @sprint.status == 'closed'
        webhook_url = Scrum::Setting.webhook_url.to_s.strip
        if webhook_url.present?
          Scrum::WebhookNotifier.notify(webhook_url,
                                        :text => "Sprint *#{@sprint.name}* in *#{@project.name}* was closed!")
        end
        if Scrum::Setting.notify_on_sprint_completed == '1'
          recipients = @project.members.includes(:user).map(&:user).compact.select(&:mail).map(&:mail).uniq
          if recipients.any?
            begin
              SprintMailer.sprint_completed(@sprint.id, recipients).deliver_later
            rescue
              SprintMailer.sprint_completed(@sprint.id, recipients).deliver_now rescue nil
            end
          end
        end

        if Scrum::Setting.spillover_mode == 'automatic'
          result = @sprint.spillover_incomplete_issues(User.current)
          if result[:success] && result[:moved_count] > 0
            notice_msg = "#{l(:notice_successful_update)} #{result[:message]}"
          end
        end
      end

      respond_to do |format|
        format.html {
          flash[:notice] = notice_msg
          redirect_back_or_default settings_project_path(@project, :tab => 'sprints')
        }
        format.api {
          render :json => {
            :sprint => {
              :id => @sprint.id,
              :name => @sprint.name,
              :status => @sprint.status,
              :start_date => @sprint.sprint_start_date,
              :end_date => @sprint.sprint_end_date,
              :shared => @sprint.shared,
              :description => @sprint.description
            },
            :message => notice_msg
          }, :status => :ok
        }
      end
    else
      respond_to do |format|
        format.html { render :action => :edit }
        format.api { render_validation_errors(@sprint) }
      end
    end
  end

  def destroy
    if @sprint.issues.any?
      respond_to do |format|
        format.html {
          flash[:error] = l(:notice_sprint_has_issues)
          redirect_to settings_project_path(@project, :tab => 'sprints')
        }
        format.api { render_api_errors(l(:notice_sprint_has_issues)) }
      end
    else
      @sprint.destroy
      respond_to do |format|
        format.html {
          flash[:notice] = l(:notice_successful_delete)
          redirect_to settings_project_path(@project, :tab => 'sprints')
        }
        format.api { render_api_ok }
      end
    end
  rescue => e
    respond_to do |format|
      format.html {
        flash[:error] = l(:notice_unable_delete_sprint)
        redirect_to settings_project_path(@project, :tab => 'sprints')
      }
      format.api { render_api_errors(e.message) }
    end
  end

  def retrospective
    @retro_data = @sprint.retrospective ? @sprint.retrospective.to_h : {}
  end

  def save_retrospective
    SprintRetrospective.record!(@sprint.id, params, User.current)
    flash[:notice] = l(:notice_successful_update)
    redirect_to retrospective_sprint_path(@sprint)
  end

  def epics
    @pbis = @sprint.pbis.includes(:children, :fixed_version, :status, :assigned_to)
    @epics = @pbis.group_by(&:fixed_version)
  end

  def roadmap
    @sprints = @project.sprints.order(:sprint_start_date => :asc)
    @versions = @project.versions.order(:effective_date => :asc)
  end

  def spillover
    result = @sprint.spillover_incomplete_issues(User.current)
    respond_to do |format|
      format.html {
        if result[:success]
          flash[:notice] = result[:message]
        else
          flash[:error] = result[:message]
        end
        redirect_to sprint_path(@sprint)
      }
      format.api {
        if result[:success]
          target = result[:target]
          render :json => {
            :success => true,
            :message => result[:message],
            :moved_count => result[:moved_count] || 0,
            :target_sprint => target ? {
              :id => target.id,
              :name => target.name
            } : nil
          }, :status => :ok
        else
          render_api_errors(result[:message])
        end
      }
    end
  end

end
