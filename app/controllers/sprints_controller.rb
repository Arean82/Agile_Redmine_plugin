# Copyright © Emilio González Montaña
# Licence: Attribution & no derivatives
#   * Attribution to the plugin web page URL should be done if you want to use it.
#     https://redmine.ociotec.com/projects/redmine-plugin-scrum
#   * No derivatives of this plugin (or partial) are allowed.
# Take a look to licence.txt file at plugin root folder for further details.

class SprintsController < ApplicationController

  menu_item :sprint
  self.model_object = Sprint

  before_action :find_model_object,
                :only => [:show, :edit, :update, :destroy, :edit_effort, :update_effort, :burndown,
                          :stats, :sort, :spillover, :retrospective, :save_retrospective, :roadmap, :epics]
  before_action :find_project_from_association,
                :only => [:show, :edit, :update, :destroy, :edit_effort, :update_effort, :burndown,
                          :stats, :sort, :spillover, :retrospective, :save_retrospective, :roadmap, :epics]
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
    redirect_to project_product_backlog_index_path(@project) if @sprint.is_product_backlog?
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
        webhook_url = Setting.plugin_scrum['webhook_url'].to_s.strip
        if webhook_url.present?
          Thread.new do
            begin
              require 'net/http'
              require 'uri'
              uri = URI.parse(webhook_url)
              Net::HTTP.post(uri, { text: "Sprint *#{@sprint.name}* in *#{@project.name}* was closed!" }.to_json, 'Content-Type' => 'application/json')
            rescue
            end
          end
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
        format.api { render_api_error(l(:notice_sprint_has_issues), :status => 422) }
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
      format.api { render_api_error(e.message, :status => 422) }
    end
  end

  def change_issue_status
    result = params[:task].to_s.match(/^(task|pbi)_(\d+)$/)
    issue_id = result ? result[2].to_i : (params[:issue_id] || params[:task_id]).to_i
    @issue = Issue.find(issue_id)
    @old_status = @issue.status

    # Do not change issue status if not necessary
    new_status = IssueStatus.find(params[:status].to_i)

    # Manage case where new status is allowed
    if new_status && @issue.new_statuses_allowed_to.include?(new_status)
      if new_status.is_closed? && Setting.plugin_scrum['dod_enforce'] == '1' && @issue.children.any? { |c| !c.closed? }
        @error_message = 'Definition of Done: All child tasks must be closed first.'
      else
        @issue.init_journal(User.current)
        @issue.status = new_status
        @issue.save!
        if Scrum::Setting.pbi_is_closed_if_tasks_are_closed && @issue.parent && @issue.parent.is_pbi? && new_status.is_closed?
          pbi = @issue.parent
          if pbi.children.all?(&:closed?) && (closed_id = Scrum::Setting.closed_pbi_status_id).present?
            closed_status = IssueStatus.find_by(id: closed_id)
            if closed_status && pbi.new_statuses_allowed_to.include?(closed_status)
              pbi.init_journal(User.current)
              pbi.status = closed_status
              pbi.save
            end
          end
        end
      end
    else
      # Exception replaced by an instance variable
      # Create error message if new status not allowed
      @error_message = l(:error_new_status_no_allowed,
                         :status_from => @old_status,
                         :status_to => new_status)
    end

    respond_to do |format|
      format.js { render 'scrum/update_issue' }
      format.api {
        if @error_message.blank?
          render :json => {
            :issue => {
              :id => @issue.id,
              :status_id => @issue.status_id,
              :status_name => @issue.status.name
            }
          }, :status => :ok
        else
          render_api_error(@error_message, :status => 422)
        end
      }
    end
  end

  def edit_effort
  end

  def update_effort
    params[:user].each_pair do |user_id, days|
      user_id = user_id.to_i
      days.each_pair do |day, effort|
        day = day.to_i
        date = @sprint.sprint_start_date + day.to_i
        sprint_effort = SprintEffort.where(:sprint_id => @sprint.id,
                                           :user_id => user_id,
                                           :date => date).first
        if sprint_effort.nil?
          unless effort.blank?
            sprint_effort = SprintEffort.new(:sprint_id => @sprint.id,
                                             :user_id => user_id,
                                             :date => @sprint.sprint_start_date + day,
                                             :effort => effort)
          end
        elsif effort.blank?
          sprint_effort.destroy
          sprint_effort = nil
        else
          sprint_effort.effort = effort
        end
        sprint_effort.save! unless sprint_effort.nil?
      end
    end
    flash[:notice] = l(:notice_successful_update)
    redirect_back_or_default settings_project_path(@project, :tab => 'sprints')
  end

  def burndown_index
    if @project.last_sprint
      redirect_to burndown_sprint_path(@project.last_sprint, :type => params[:type])
    else
      render_error l(:error_no_sprints)
    end
  rescue Exception => _exception
    render_404
  end

  MAX_SERIES = 10

  def burndown
    if @sprint.is_product_backlog
      redirect_to(burndown_product_backlog_path(@sprint))
    else
      if @pbi_filter and @pbi_filter[:filter_by_project] == 'without-total'
        @pbi_filter.delete(:filter_by_project)
        without_total = true
      else
        without_total = false
      end
      @only_one = @project.children.visible.empty?
      @x_axis_labels = []
      serie_label = @only_one ? l(:field_pending_effort) : "#{l(:field_pending_effort)} (#{l(:label_all)})"
      all_projects_serie = burndown_for_project(@sprint, @project, serie_label, @pbi_filter, @x_axis_labels)
      @series = []
      @series << all_projects_serie unless without_total
      unless @only_one
        if @pbi_filter.empty? and @subprojects.count > 2
          sub_series = recursive_burndown(@sprint, @project)
          @series += sub_series
        end
        @series.sort! { |serie_1, serie_2|
          closed = ((serie_1[:project].respond_to?('closed?') and serie_1[:project].closed?) ? 1 : 0) -
                   ((serie_2[:project].respond_to?('closed?') and serie_2[:project].closed?) ? 1 : 0)
          if 0 != closed
            closed
          else
            serie_2[:max_value] <=> serie_1[:max_value]
          end
        }
      end
      if params[:type] == 'effort'
        @series = [estimated_effort_serie(@sprint)] + @series
      end
      if @series.count > MAX_SERIES
        @warning = l(:label_limited_to_n_series, :n => MAX_SERIES)
        @series = @series.first(MAX_SERIES)
      end
    end
  end

  def stats_index
    if @project.last_sprint
      redirect_to stats_sprint_path(@project.last_sprint)
    else
      render_error l(:error_no_sprints)
    end
  rescue => _exception
    render_404
  end

  def stats
    @days = []
    @members_efforts = {}
    @estimated_efforts_totals = {:days => {}, :total => 0.0}
    @done_efforts_totals = {:days => {}, :total => 0.0}
    ((@sprint.sprint_start_date)..(@sprint.sprint_end_date)).each do |date|
      if @sprint.efforts.where(['date = ?', date]).count > 0
        @days << {:date => date, :label => "#{I18n.l(date, :format => :scrum_day)} #{date.day}"}
        if User.current.allowed_to?(:view_sprint_stats_by_member, @project)
          estimated_effort_conditions = ['date = ?', date]
          done_effort_conditions = ['spent_on = ?', date]
        else
          estimated_effort_conditions = ['date = ? AND user_id = ?', date, User.current.id]
          done_effort_conditions = ['spent_on = ? AND user_id = ?', date, User.current.id]
        end
        @sprint.efforts.where(estimated_effort_conditions).each do |sprint_effort|
          if sprint_effort.effort
            init_members_efforts(@members_efforts, sprint_effort.user)
            member_estimated_efforts_days = init_member_efforts_days(@members_efforts,
                                                                     @sprint,
                                                                     sprint_effort.user,
                                                                     date,
                                                                     true)
            member_estimated_efforts_days[date] += sprint_effort.effort
            @members_efforts[sprint_effort.user.id][:estimated_efforts][:total] += sprint_effort.effort
            @estimated_efforts_totals[:days][date] = 0.0 unless @estimated_efforts_totals[:days].include?(date)
            @estimated_efforts_totals[:days][date] += sprint_effort.effort
            @estimated_efforts_totals[:total] += sprint_effort.effort
          end
        end
        project_efforts_for_stats(@project, @sprint, date, done_effort_conditions, @members_efforts, @done_efforts_totals)
      end
    end
    @members_efforts = @members_efforts.values.sort{|a, b| a[:member] <=> b[:member]}

    @sps_by_pbi_category, @sps_by_pbi_category_total = @sprint.sps_by_pbi_category

    @sps_by_pbi_type, @sps_by_pbi_type_total = @sprint.sps_by_pbi_type

    @sps_by_pbi_creation_date, @sps_by_pbi_creation_date_total = @sprint.sps_by_pbi_creation_date

    @effort_by_activity, @effort_by_activity_total = @sprint.time_entries_by_activity

    if User.current.allowed_to?(:view_sprint_stats_by_member, @project)
      @efforts_by_member_and_activity = @sprint.efforts_by_member_and_activity
      @efforts_by_member_and_activity_chart = {:id => 'stats_efforts_by_member_and_activity', :height => 400}
    end
  end

  def sort
    new_pbis_order = []
    params.keys.each do |param|
      id = param.scan(/pbi\_(\d+)/)
      new_pbis_order << id[0][0].to_i if id and id[0] and id[0][0]
    end
    @pbis.each do |pbi|
      if (index = new_pbis_order.index(pbi.id))
        pbi.position = index + 1
        pbi.save!
      end
    end
    render :body => nil
  end

  def retrospective
    @retro_data = Setting.plugin_scrum["retro_sprint_#{@sprint.id}"] || {}
  end

  def save_retrospective
    s = Setting.plugin_scrum || {}
    s["retro_sprint_#{@sprint.id}"] = {
      'went_well' => params[:went_well].to_s,
      'didnt_go_well' => params[:didnt_go_well].to_s,
      'action_items' => params[:action_items].to_s,
      'updated_by' => User.current.name,
      'updated_at' => Time.now.strftime('%Y-%m-%d %H:%M')
    }
    Setting.plugin_scrum = s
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
          render :json => {
            :success => true,
            :message => result[:message],
            :moved_count => result[:moved_count] || 0,
            :target_sprint => result[:target_sprint] ? {
              :id => result[:target_sprint].id,
              :name => result[:target_sprint].name
            } : nil
          }, :status => :ok
        else
          render_api_error(result[:message], :status => 422)
        end
      }
    end
  end

  def user_stats
    user_id = params[:user_id]
    @user = User.find(user_id)
    
    # Check if user is a member of the project
    unless @project.members.exists?(:user_id => @user.id)
      render :json => { :error => "User is not a member of this project" }, :status => 403
      return
    end
    
    # Get all tasks in this sprint assigned to this user
    tasks = @sprint.tasks(:assigned_to_id => @user.id)
    
    # Calculate statistics
    total_pending_effort = 0.0
    total_spent_hours = 0.0
    completed_tasks = 0
    total_tasks = tasks.count
    
    tasks.each do |task|
      # Pending effort
      if task.pending_effort
        total_pending_effort += task.pending_effort
      elsif task.estimated_hours
        total_pending_effort += task.estimated_hours
      end
      
      # Spent hours
      total_spent_hours += task.spent_hours if task.spent_hours
      
      # Completed tasks (closed status)
      completed_tasks += 1 if task.closed?
    end
    
    # Get efforts from sprint_efforts table (daily planned effort)
    sprint_efforts = @sprint.efforts.where(:user_id => @user.id)
    total_planned_effort = sprint_efforts.sum(:effort).to_f
    
    # Get time entries for this user in this sprint
    time_entries = TimeEntry.where(
      :user_id => @user.id,
      :spent_on => @sprint.sprint_start_date..@sprint.sprint_end_date
    ).joins(:issue).where(:issues => { :sprint_id => @sprint.id })
    
    actual_effort_by_day = {}
    time_entries.group_by(&:spent_on).each do |date, entries|
      actual_effort_by_day[date] = entries.sum(&:hours).to_f
    end
    
    render :json => {
      :user => {
        :id => @user.id,
        :name => @user.name,
        :login => @user.login
      },
      :sprint => {
        :id => @sprint.id,
        :name => @sprint.name,
        :start_date => @sprint.sprint_start_date,
        :end_date => @sprint.sprint_end_date
      },
      :statistics => {
        :total_tasks => total_tasks,
        :completed_tasks => completed_tasks,
        :completion_percentage => total_tasks > 0 ? (completed_tasks * 100.0 / total_tasks).round(2) : 0,
        :total_pending_effort => total_pending_effort.round(2),
        :total_spent_hours => total_spent_hours.round(2),
        :total_planned_effort => total_planned_effort.round(2),
        :remaining_effort => (total_pending_effort - total_spent_hours).round(2),
        :actual_effort_by_day => actual_effort_by_day.map { |date, hours| { :date => date, :hours => hours.round(2) } }
      },
      :tasks => tasks.map do |task|
        {
          :id => task.id,
          :subject => task.subject,
          :status => task.status.name,
          :status_id => task.status_id,
          :closed => task.closed?,
          :estimated_hours => task.estimated_hours,
          :spent_hours => task.spent_hours,
          :pending_effort => task.pending_effort,
          :parent_pbi_id => task.parent_id,
          :parent_pbi_subject => task.parent ? task.parent.subject : nil
        }
      end
    }
  rescue ActiveRecord::RecordNotFound
    render :json => { :error => "User not found" }, :status => 404
  rescue => _exception
    render_404
  end

  def burndown_data
    type = params[:type] || 'effort'  # 'effort' or 'sps' (story points)
    
    if type == 'sps'
      # Story points burndown
      non_working_days = Setting.non_working_week_days.collect { |day| (day == '7') ? 0 : day.to_i }
      end_date = @sprint.sprint_end_date + 1
      data = []
      last_sps = @sprint.completed_sps_at_day(@sprint.sprint_start_date - 1)
      
      (@sprint.sprint_start_date..end_date).each do |day|
        if (day == end_date) || (!non_working_days.include?(day.wday))
          sps = @sprint.completed_sps_at_day(day)
          data << {
            :date => day,
            :label => "#{I18n.l(day, :format => :scrum_day)} #{day.day}",
            :pending_story_points => last_sps.round(2),
            :completed_story_points_today => (last_sps - sps).round(2),
            :total_completed_story_points => (@sprint.story_points - sps).round(2)
          }
          last_sps = sps
        end
      end
      
      render :json => {
        :sprint => {
          :id => @sprint.id,
          :name => @sprint.name,
          :start_date => @sprint.sprint_start_date,
          :end_date => @sprint.sprint_end_date
        },
        :type => 'story_points',
        :total_story_points => @sprint.story_points.round(2),
        :burndown_data => data
      }
    else
      # Effort burndown (hours)
      non_working_days = Setting.non_working_week_days.collect { |day| (day == '7') ? 0 : day.to_i }
      sprint_tasks = @sprint.tasks
      data = []
      last_pending_effort = pending_effort_at_day(sprint_tasks, @sprint.sprint_start_date - 1)
      
      (@sprint.sprint_start_date..@sprint.sprint_end_date).each do |date|
        if @sprint.efforts.where(['date >= ?', date]).any?
          if date <= Date.today
            pending_effort = pending_effort_at_day(sprint_tasks, date)
          else
            pending_effort = last_pending_effort
          end
          
          data << {
            :date => date,
            :label => "#{I18n.l(date, :format => :scrum_day)} #{date.day}",
            :pending_effort => last_pending_effort.round(2),
            :effort_completed_today => (last_pending_effort - pending_effort).round(2)
          }
          last_pending_effort = pending_effort
        end
      end
      
      # Calculate ideal line
      total_effort = data.first ? data.first[:pending_effort] : 0
      days_count = data.count
      ideal_per_day = days_count > 0 ? total_effort / days_count : 0
      
      data.each_with_index do |point, index|
        point[:ideal_effort] = (total_effort - (ideal_per_day * index)).round(2)
      end
      
      render :json => {
        :sprint => {
          :id => @sprint.id,
          :name => @sprint.name,
          :start_date => @sprint.sprint_start_date,
          :end_date => @sprint.sprint_end_date
        },
        :type => 'effort',
        :total_estimated_effort => total_effort.round(2),
        :burndown_data => data
      }
    end
  rescue => _exception
    render_404
  end

private

  def init_members_efforts(members_efforts, member)
    unless members_efforts.include?(member.id)
      members_efforts[member.id] = {
        :member => member,
        :estimated_efforts => {
          :days => {},
          :total => 0.0
        },
        :done_efforts => {
          :days => {},
          :total => 0.0
        }
      }
    end
  end

  def init_member_efforts_days(members_efforts, sprint, member, date, estimated)
    member_efforts_days = members_efforts[member.id][estimated ? :estimated_efforts : :done_efforts][:days]
    unless member_efforts_days.include?(date)
      member_efforts_days[date] = 0.0
    end
    return member_efforts_days
  end

  def project_efforts_for_stats(project, sprint, date, done_effort_conditions, members_efforts, done_efforts_totals)
    project.time_entries.where(done_effort_conditions).each do |time_entry|
      if time_entry.hours
        init_members_efforts(members_efforts, time_entry.user)
        member_done_efforts_days = init_member_efforts_days(members_efforts,
                                                            sprint,
                                                            time_entry.user,
                                                            date,
                                                            false)
        member_done_efforts_days[date] += time_entry.hours
        members_efforts[time_entry.user.id][:done_efforts][:total] += time_entry.hours
        done_efforts_totals[:days][date] = 0.0 unless done_efforts_totals[:days].include?(date)
        done_efforts_totals[:days][date] += time_entry.hours
        done_efforts_totals[:total] += time_entry.hours
      end
    end
    if sprint.shared
      project.children.visible.each do |sub_project|
        project_efforts_for_stats(sub_project, sprint, date, done_effort_conditions, members_efforts, done_efforts_totals)
      end
    end
  end

  def find_pbis
    @pbis = @sprint.pbis
  rescue => _exception
    render_404
  end

  def calculate_stats
    if Scrum::Setting.show_project_totals_on_sprint
      total_pbis_count = @sprint.pbis().count
      closed_pbis_count = @sprint.closed_pbis().count
      total_sps_count = @sprint.story_points()
      closed_sps_count = @sprint.closed_story_points()
      closed_total_percentage = (total_sps_count == 0.0) ? 0.0 : ((closed_sps_count * 100.0) / total_sps_count)
      @stats = {:total_pbis_count => total_pbis_count,
                :closed_pbis_count => closed_pbis_count,
                :total_sps_count => total_sps_count,
                :closed_sps_count => closed_sps_count,
                :closed_total_percentage => closed_total_percentage}
    end
  end

  def find_subprojects
    if @project and @sprint
      @subprojects = [[l(:label_all), calculate_path(@sprint)]]
      @subprojects << [l(:label_all_but_total), calculate_path(@sprint, 'without-total')] if action_name == 'burndown'
      @subprojects += find_recursive_subprojects(@project, @sprint)
    end
  end

  def find_recursive_subprojects(project, sprint, tabs = '')
    options = [[tabs + project.name, calculate_path(sprint, project)]]
    project.children.visible.to_a.each do |child|
      options += find_recursive_subprojects(child, sprint, tabs + '» ')
    end
    return options
  end

  def filter_by_project
    @pbi_filter = {}
    unless params[:filter_by_project].blank?
      @pbi_filter = {:filter_by_project => params[:filter_by_project]}
    end
  end

  def calculate_path(sprint, project = nil)
    options = {}
    path_method = :burndown_sprint_path
    if ['burndown'].include?(action_name)
      options[:type] = params[:type] unless params[:type].blank?
    end
    if project.nil?
      project_id = nil
    elsif project == 'without-total'
      options[:filter_by_project] = 'without-total'
      project_id = 'without-total'
    else
      options[:filter_by_project] = project.id
      project_id = project.id.to_s
    end
    result = send(path_method, sprint, options)
    if (project.nil? and params[:filter_by_project].blank?) or
       (project_id == params[:filter_by_project])
      @selected_subproject = result
    end
    return result
  end

  def burndown_for_project(sprint, project, label, pbi_filter = {}, x_axis_labels = nil)
    serie = {:data => [],
             :label => label,
             :project => pbi_filter.include?(:filter_by_project) ?
                         Project.find(pbi_filter[:filter_by_project]) :
                         project,
             :max_value => 0.0}

    if params[:type] == 'sps'
      last_sps = sprint.completed_sps_at_day(sprint.sprint_start_date - 1, pbi_filter)
      last_day = nil
      last_label = l(:label_begin) if Scrum::Setting.sprint_burndown_day_zero?
      sprint.completed_sps_by_day(pbi_filter).each do |date, sps|
        date_label = "#{I18n.l(date, :format => :scrum_day)} #{date.day}"
        last_label = date_label unless Scrum::Setting.sprint_burndown_day_zero?
        x_axis_labels << last_label unless x_axis_labels.nil?
        serie[:max_value] = last_sps if last_sps and last_sps > serie[:max_value]
        serie[:data] << {:day => date,
                         :pending_sps => last_sps,
                         :pending_sps_tooltip => l(:label_pending_sps_tooltip,
                                                   :date => last_label,
                                                   :sps => last_sps)}
        last_sps = sps
        last_day = date.day
        last_label = date_label if Scrum::Setting.sprint_burndown_day_zero?
      end
      if serie[:data].any?
        unless x_axis_labels.nil?
          if Scrum::Setting.sprint_burndown_day_zero?
            x_axis_labels << last_label
          else
            x_axis_labels[x_axis_labels.length - 1] = l(:label_end)
          end
        end
        serie[:max_value] = last_sps if last_sps and last_sps > serie[:max_value]
        serie[:data].last[:pending_sps_tooltip] = l(:label_pending_sps_tooltip,
                                                    :date => last_label,
                                                    :sps => last_sps)
      end
      @type = :sps
    else
      sprint_tasks = sprint.tasks(pbi_filter)
      last_pending_effort = pending_effort_at_day(sprint_tasks, sprint.sprint_start_date - 1)
      last_day = nil
      last_label = l(:label_begin) if Scrum::Setting.sprint_burndown_day_zero?
      ((sprint.sprint_start_date)..(sprint.sprint_end_date)).each do |date|
        sprint_efforts = sprint.efforts.where(['date >= ?', date])
        if sprint_efforts.any?
          if date <= Date.today
            pending_effort = pending_effort_at_day(sprint_tasks, date)
          end
          date_label = "#{I18n.l(date, :format => :scrum_day)} #{date.day}"
          last_label = date_label unless Scrum::Setting.sprint_burndown_day_zero?
          x_axis_labels << last_label unless x_axis_labels.nil?
          serie[:max_value] = last_pending_effort if last_pending_effort and last_pending_effort > serie[:max_value]
          serie[:data] << {:day => date,
                           :effort => last_pending_effort,
                           :tooltip => l(:label_pending_effort_tooltip,
                                         :date => last_label,
                                         :hours => last_pending_effort)}
          last_pending_effort = pending_effort
          last_day = date.day
          last_label = date_label if Scrum::Setting.sprint_burndown_day_zero?
        end
      end
      last_label = l(:label_end) unless Scrum::Setting.sprint_burndown_day_zero?
      x_axis_labels << last_label unless x_axis_labels.nil?
      serie[:max_value] = last_pending_effort if last_pending_effort and last_pending_effort > serie[:max_value]
      serie[:data] << {:day => last_day,
                       :effort => last_pending_effort,
                       :tooltip => l(:label_pending_effort_tooltip,
                                     :date => last_label,
                                     :hours => last_pending_effort)}
      @type = :effort
    end
    return serie
  end

  def estimated_effort_serie(sprint)
    serie = {:data => [],
             :label => l(:label_estimated_effort)}
    last_day = nil
    last_label = l(:label_begin) if Scrum::Setting.sprint_burndown_day_zero
    ((sprint.sprint_start_date)..(sprint.sprint_end_date)).each do |date|
      sprint_efforts = sprint.efforts.where(['date >= ?', date])
      if sprint_efforts.any?
        estimated_effort = sprint_efforts.collect{|effort| effort.effort}.compact.sum
        date_label = "#{I18n.l(date, :format => :scrum_day)} #{date.day}"
        last_label = date_label unless Scrum::Setting.sprint_burndown_day_zero
        serie[:data] << {:day => date,
                         :effort => estimated_effort,
                         :tooltip => l(:label_estimated_effort_tooltip,
                                       :date => last_label,
                                       :hours => estimated_effort)}
        last_day = date.day
        last_label = date_label if Scrum::Setting.sprint_burndown_day_zero
      end
    end
    last_label = l(:label_end) unless Scrum::Setting.sprint_burndown_day_zero
    serie[:data] << {:day => last_day,
                     :effort => 0,
                     :tooltip => l(:label_estimated_effort_tooltip,
                                   :date => last_label,
                                   :hours => 0)}
    return serie
  end

  def recursive_burndown(sprint, project)
    serie_name = "#{l(:field_pending_effort)} (#{project.name})"
    series = [burndown_for_project(@sprint, @project, serie_name,
                                   {:filter_by_project => project.id})]
    project.children.visible.to_a.each do |child|
      series += recursive_burndown(sprint, child)
    end
    return series
  end

  def pending_effort_at_day(tasks, date)
    efforts = []
    tasks.each do |task|
      if task.use_in_burndown?
        task_efforts = task.pending_efforts.where(['date <= ?', date])
        efforts << (task_efforts.any? ? task_efforts.last.effort : task.estimated_hours)
      end
    end
    return efforts.compact.sum
  end

  def quick_note
    issue = Issue.find(params[:issue_id])
    return render(json: { status: 'error', message: 'Unauthorized' }, status: :forbidden) unless issue.editable?(User.current)

    issue.init_journal(User.current, params[:notes].to_s)
    if issue.save
      render json: { status: 'ok', issue_id: issue.id }
    else
      render json: { status: 'error', message: issue.errors.full_messages.join(', ') }, status: :unprocessable_entity
    end
  end
end
