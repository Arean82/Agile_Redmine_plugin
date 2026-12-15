# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class ScrumController < ApplicationController

  menu_item :product_backlog, :except => [:stats]
  menu_item :overview, :only => [:stats]

  before_action :find_issue,
                :only => [:change_story_points, :change_remaining_story_points,
                          :change_pending_effort,
                          :change_assigned_to, :new_time_entry,
                          :create_time_entry, :edit_task, :update_task,
                          :change_pending_efforts, :pbi_tasks,
                          :poker_vote, :poker_reveal, :poker_commit]
  before_action :find_sprint,
                :only => [:new_pbi, :create_pbi,
                          :move_not_closed_pbis_to_last_sprint]
  before_action :find_pbi,
                :only => [:new_task, :create_task, :edit_pbi, :update_pbi,
                          :move_pbi, :move_to_last_sprint,
                          :move_to_product_backlog]
  before_action :find_project_by_project_id,
                :only => [:stats]

  before_action :authorize,
                :except => [:new_pbi, :create_pbi, :new_task, :create_task,
                            :move_to_last_sprint,
                            :move_not_closed_pbis_to_last_sprint,
                            :move_to_product_backlog,
                            :new_time_entry, :create_time_entry,
                            :global_board]
  before_action :authorize_add_issues,
                :only => [:new_pbi, :create_pbi, :new_task, :create_task]
  before_action :authorize_edit_issues,
                :only => [:move_to_last_sprint,
                          :move_not_closed_pbis_to_last_sprint,
                          :move_to_product_backlog]
  before_action :authorize_log_time,
                :only => [:new_time_entry, :create_time_entry]
  before_action :require_sprints_practice, :only => [:stats]

  helper :custom_fields
  helper :projects
  helper :scrum
  helper :timelog

  accept_api_auth :change_story_points, :change_remaining_story_points,
                  :change_pending_effort, :change_pending_efforts,
                  :change_assigned_to,
                  :create_pbi, :create_task, :pbi_tasks,
                  :update_pbi, :update_task,
                  :move_pbi, :move_to_last_sprint, :move_to_product_backlog,
                  :create_time_entry, :stats,
                  :poker_vote, :poker_reveal, :poker_commit

  def global_board
    @sprints = Sprint.joins(:project)
                     .where(projects: { status: Project::STATUS_ACTIVE })
                     .where(is_product_backlog: false, status: 'open')
                     .select { |s| User.current.allowed_to?(:view_sprint_board, s.project) }
    @task_statuses = IssueStatus.task_statuses
    @saved_views = if User.current.logged?
                     ScrumBoardQuery.where(:user_id => User.current.id).order(:name).to_a
                   else
                     []
                   end
  end

  def poker_vote
    return render_poker_not_estimable unless estimable_pbi?

    vote = ScrumPokerVote.find_or_initialize_by(:issue_id => @issue.id, :user_id => User.current.id)
    vote.story_points = params[:story_points].to_f
    vote.revealed = false
    vote.save!
    render :json => { :ok => true, :issue_id => @issue.id, :story_points => vote.story_points }
  end

  def poker_reveal
    return render_poker_not_estimable unless estimable_pbi?

    votes = ScrumPokerVote.where(:issue_id => @issue.id)
    votes.update_all(:revealed => true)
    render :json => {
      :ok => true,
      :votes => votes.includes(:user).map { |v| { :user => v.user&.name, :story_points => v.story_points } }
    }
  end

  def poker_commit
    return render_poker_not_estimable unless estimable_pbi?
    return render_403 unless @issue.editable?(User.current)

    @issue.init_journal(User.current)
    @issue.story_points = params[:story_points]
    @issue.save!
    ScrumPokerVote.where(:issue_id => @issue.id).delete_all
    render :json => { :ok => true, :story_points => @issue.story_points }
  end

  def change_story_points
    begin
      @issue.story_points = params[:value]
      respond_to do |format|
        format.html { render :body => nil, :status => 200 }
        format.api {
          render :json => {
            :issue => {
              :id => @issue.id,
              :story_points => @issue.story_points.to_f
            }
          }, :status => 200
        }
      end
    rescue => e
      respond_to do |format|
        format.html { render :body => nil, :status => 503 }
        format.api { render_api_errors(e.message) }
      end
    end
  end

  def change_remaining_story_points
    begin
      @issue.remaining_story_points = params[:value]
      respond_to do |format|
        format.html { render :body => nil, :status => 200 }
        format.api {
          render :json => {
            :issue => {
              :id => @issue.id,
              :remaining_story_points => @issue.remaining_story_points.to_f
            }
          }, :status => 200
        }
      end
    rescue => e
      respond_to do |format|
        format.html { render :body => nil, :status => 503 }
        format.api { render_api_errors(e.message) }
      end
    end
  end

  def change_pending_effort
    begin
      @issue.pending_effort = params[:value]
      respond_to do |format|
        format.html { render :body => nil, :status => 200 }
        format.api {
          render :json => {
            :issue => {
              :id => @issue.id,
              :pending_effort => @issue.pending_effort.to_f
            }
          }, :status => 200
        }
      end
    rescue => e
      respond_to do |format|
        format.html { render :body => nil, :status => 503 }
        format.api { render_api_errors(e.message) }
      end
    end
  end

  def change_pending_efforts
    params['pending_efforts'].each_pair do |id, value|
      pending_effort = PendingEffort.find_by(:id => id)
      raise "Pending effort ID #{id} not found" if pending_effort.nil?
      raise "Pending effort ID #{id} is not owned by this issue" if pending_effort.issue_id != @issue.id
      if value.blank?
        pending_effort.delete
      else
        pending_effort.effort = value.to_f
        pending_effort.save!
      end
    end
    respond_to do |format|
      format.html { redirect_to issue_path(@issue) }
      format.api {
        render :json => {
          :issue_id => @issue.id,
          :pending_efforts => @issue.pending_efforts.order(:date).map do |effort|
            { :id => effort.id, :date => effort.date, :effort => effort.effort.to_f }
          end
        }
      }
    end
  end

  def change_assigned_to
    @issue.init_journal(User.current)
    @issue.assigned_to = params[:value].blank? ? nil : User.find_by(:id => params[:value].to_i)
    @issue.save!
    respond_to do |format|
      format.js { render_task(@project, @issue, params) }
      format.api {
        render :json => {
          :issue => {
            :id => @issue.id,
            :assigned_to_id => @issue.assigned_to_id,
            :assigned_to_name => @issue.assigned_to ? @issue.assigned_to.name : nil
          }
        }, :status => 200
      }
    end
  rescue => e
    respond_to do |format|
      format.js { render :body => nil, :status => 500 }
      format.api { render_api_errors(e.message) }
    end
  end

  def new_time_entry
    @pbi_status_id = params[:pbi_status_id]
    @other_pbi_status_ids = params[:other_pbi_status_ids]
    @issue_id = params[:issue_id]
    respond_to do |format|
      format.js
    end
  end

  def create_time_entry
    begin
      time_entry = TimeEntry.new(params.require(:time_entry).permit(:hours, :spent_on, :comments, :activity_id, :user_id))
      time_entry.project_id = @project.id
      time_entry.issue_id = @issue.id
      time_entry.user_id = permitted_time_entry_user_id
      call_hook(:controller_timelog_edit_before_save, {:params => params, :time_entry => time_entry})
      time_entry.save!
      @time_entry = time_entry
    rescue StandardError => exception
      @exception = exception
      logger.error("Exception: #{exception.inspect}")
    end
    respond_to do |format|
      format.js
      format.api {
        if @exception.nil? && @time_entry && @time_entry.persisted?
          render :json => {
            :time_entry => {
              :id => @time_entry.id,
              :project_id => @time_entry.project_id,
              :issue_id => @time_entry.issue_id,
              :user_id => @time_entry.user_id,
              :hours => @time_entry.hours.to_f,
              :spent_on => @time_entry.spent_on,
              :activity_id => @time_entry.activity_id,
              :comments => @time_entry.comments
            }
          }, :status => :created
        else
          render_api_errors(@exception ? @exception.message : @time_entry.errors.full_messages)
        end
      }
    end
  end

  def new_pbi
    @pbi = Issue.new
    @pbi.project = @project
    @pbi.tracker = @project.trackers.find(params[:tracker_id])
    @pbi.status = @pbi.default_status
    @pbi.author = User.current
    @pbi.sprint = @sprint
    @top = true unless params[:top].nil? or (params[:top] == 'false')
    respond_to do |format|
      format.html
      format.js
    end
  end

  def create_pbi
    begin
      @continue = !(params[:create_and_continue].nil?)
      @top = !(params[:top].nil?)
      @pbi = Issue.new
      @pbi.project = @project
      @pbi.author = User.current
      @pbi.tracker_id = params[:issue][:tracker_id]
      @pbi.set_on_top if @top
      assign_sprint!(@pbi, @sprint)
      update_attributes(@pbi, params)
      @pbi.save!
    rescue StandardError => @exception
      logger.error("Exception: #{@exception.inspect}")
    end
    respond_to do |format|
      format.js
      format.api {
        if @exception.nil? && @pbi.persisted?
          render :json => {
            :pbi => {
              :id => @pbi.id,
              :subject => @pbi.subject,
              :tracker_id => @pbi.tracker_id,
              :status_id => @pbi.status_id,
              :story_points => @pbi.story_points,
              :sprint_id => @pbi.sprint_id
            }
          }, :status => :created
        else
          render_api_errors(@exception ? @exception.message : @pbi.errors.full_messages)
        end
      }
    end
  end

  def edit_pbi
    respond_to do |format|
      format.js
    end
  end

  def update_pbi
    return render_403 unless @pbi.editable?(User.current)
    begin
      @pbi.init_journal(User.current, params[:issue][:notes])
      update_attributes(@pbi, params)
      @pbi.save!
    rescue StandardError => @exception
      logger.error("Exception: #{@exception.inspect}")
    end
    respond_to do |format|
      format.js
      format.api {
        if @exception.nil? && @pbi.persisted?
          render :json => {
            :pbi => {
              :id => @pbi.id,
              :subject => @pbi.subject,
              :tracker_id => @pbi.tracker_id,
              :status_id => @pbi.status_id,
              :story_points => @pbi.story_points,
              :sprint_id => @pbi.sprint_id
            }
          }, :status => :created
        else
          render_api_errors(@exception ? @exception.message : @pbi.errors.full_messages)
        end
      }
    end
  end

  def move_pbi
    begin
      @position = params[:position]
      case params[:position]
        when 'top', 'bottom'
          @pbi.move_pbi_to(@position)
        when 'before'
          @other_pbi = params[:before_other_pbi]
          @pbi.move_pbi_to(@position, @other_pbi)
        when 'after'
          @other_pbi = params[:after_other_pbi]
          @pbi.move_pbi_to(@position, @other_pbi)
        else
          raise "Invalid position: #{@position.inspect}"
      end
    rescue StandardError => @exception
      logger.error("Exception: #{@exception.inspect}")
    end
    respond_to do |format|
      format.js
      format.api {
        if @exception.nil?
          render :json => { :success => true, :pbi_id => @pbi.id, :position => @pbi.position }
        else
          render_api_errors(@exception.message)
        end
      }
    end
  end

  def move_to_last_sprint
    begin
      raise "The project hasn't defined any Sprint yet" unless @project.last_sprint
      @previous_sprint = @pbi.sprint
      move_issue_to_sprint(@pbi, @project.last_sprint)
    rescue StandardError => @exception
      logger.error("Exception: #{@exception.inspect}")
    end
    respond_to do |format|
      format.js
      format.api {
        if @exception.nil?
          render :json => { :success => true, :pbi_id => @pbi.id, :sprint_id => @pbi.sprint_id }
        else
          render_api_errors(@exception.message)
        end
      }
    end
  end

  def move_not_closed_pbis_to_last_sprint
    begin
      last_sprint = @project.last_sprint
      raise "The project hasn't defined any Sprint yet" unless last_sprint
      not_closed_pbis = @sprint.not_closed_pbis
      if not_closed_pbis.empty?
        flash[:notice] = l(:label_nothing_to_move)
      else
        not_closed_pbis_links = []
        not_closed_pbis.each do |pbi|
          link = view_context.link_to_issue(pbi,
                                            :project => pbi.project != @project,
                                            :tracker => true)
          not_closed_pbis_links << link
          move_issue_to_sprint(pbi, last_sprint)
        end
        flash[:notice] = l(:label_pbis_moved,
                           :pbis => not_closed_pbis_links.join(', '))
      end
    rescue StandardError => exception
      logger.error("Exception: #{exception.inspect}")
      flash[:error] = exception
    end
    redirect_to sprint_path(@sprint)
  end

  def move_to_product_backlog
    begin
      product_backlog = @project.product_backlogs.find(params[:id])
      move_issue_to_sprint(@pbi, product_backlog)
    rescue StandardError => @exception
      logger.error("Exception: #{@exception.inspect}")
    end
    respond_to do |format|
      format.js
      format.api {
        if @exception.nil?
          render :json => { :success => true, :pbi_id => @pbi.id, :sprint_id => @pbi.sprint_id }
        else
          render_api_errors(@exception.message)
        end
      }
    end
  end

  def new_task
    @task = Issue.new
    @task.project = @pbi.project
    @task.tracker = Tracker.find(params[:tracker_id])
    @task.status = @task.default_status
    @task.parent = @pbi
    @task.author = User.current
    @task.sprint = @sprint
    if Scrum::Setting.inherit_pbi_attributes
      @task.inherit_from_issue(@pbi)
    end
    respond_to do |format|
      format.html
      format.js
    end
  rescue StandardError => e
    logger.error("Exception: #{e.inspect}")
    render_404
  end

  def create_task
    begin
      @continue = !(params[:create_and_continue].nil?)
      @task = Issue.new
      @task.project = @pbi.project
      @task.parent_issue_id = @pbi.id
      @task.author = User.current
      assign_sprint!(@task, @sprint)
      @task.tracker_id = params[:issue][:tracker_id]
      update_attributes(@task, params)
      @task.save!
      @task.pending_effort = params[:issue][:pending_effort]
    rescue StandardError => @exception
      logger.error("Exception: #{@exception.inspect}")
    end
    respond_to do |format|
      format.js
      format.api {
        if @exception.nil? && @task.persisted?
          render :json => {
            :task => {
              :id => @task.id,
              :subject => @task.subject,
              :tracker_id => @task.tracker_id,
              :status_id => @task.status_id,
              :parent_id => @task.parent_issue_id,
              :estimated_hours => @task.estimated_hours,
              :pending_effort => @task.pending_effort
            }
          }, :status => :created
        else
          render_api_errors(@exception ? @exception.message : @task.errors.full_messages)
        end
      }
    end
  end

  def edit_task
    respond_to do |format|
      format.js
    end
  end

  def update_task
    return render_403 unless @issue.editable?(User.current)
    begin
      @issue.init_journal(User.current, params[:issue][:notes])
      @old_status = @issue.status
      update_attributes(@issue, params)
      @issue.save!
      @issue.pending_effort = params[:issue][:pending_effort]
    rescue StandardError => @exception
      logger.error("Exception: #{@exception.inspect}")
    end
    respond_to do |format|
      format.js do
        render "scrum/update_issue"
      end
      format.api {
        if @exception.nil? && @issue.persisted?
          render :json => {
            :task => {
              :id => @issue.id,
              :subject => @issue.subject,
              :tracker_id => @issue.tracker_id,
              :status_id => @issue.status_id,
              :parent_id => @issue.parent_issue_id,
              :assigned_to_id => @issue.assigned_to_id,
              :estimated_hours => @issue.estimated_hours,
              :pending_effort => @issue.pending_effort.to_f
            }
          }, :status => :ok
        else
          render_api_errors(@exception ? @exception.message : @issue.errors.full_messages)
        end
      }
    end
  end

  def stats
    if User.current.allowed_to?(:view_time_entries, @project)
      cond = @project.project_condition(Setting.display_subprojects_issues?)
      @total_hours = TimeEntry.visible.where(cond).sum(:hours).to_f
    end

    @closed_story_points_per_sprint = @project.closed_story_points_per_sprint
    @closed_story_points_per_sprint_chart = {:id => 'closed_story_points_per_sprint', :height => 400}

    @hours_per_story_point = @project.hours_per_story_point
    @hours_per_story_point_chart = {:id => 'hours_per_story_point', :height => 400}

    @sps_by_pbi_category, @sps_by_pbi_category_total = @project.sps_by_category
    @sps_by_pbi_type, @sps_by_pbi_type_total = @project.sps_by_pbi_type
    @effort_by_activity, @effort_by_activity_total = @project.effort_by_activity
    @technical_work = technical_work_summary

    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :project => { :id => @project.id, :name => @project.name },
          :total_hours => (@total_hours || 0).to_f,
          :hours_per_story_point => @hours_per_story_point.as_json,
          :closed_story_points_per_sprint => @closed_story_points_per_sprint.as_json,
          :sps_by_pbi_category => @sps_by_pbi_category.as_json,
          :sps_by_pbi_category_total => @sps_by_pbi_category_total.to_f,
          :sps_by_pbi_type => @sps_by_pbi_type.as_json,
          :sps_by_pbi_type_total => @sps_by_pbi_type_total.to_f,
          :effort_by_activity => @effort_by_activity.as_json,
          :effort_by_activity_total => @effort_by_activity_total.to_f,
          :technical_work => @technical_work
        }
      }
    end
  end

  def pbi_tasks
    # Check if the issue is a PBI
    unless @issue.is_pbi?
      render :json => { :error => "Issue ##{@issue.id} is not a PBI" }, :status => 400
      return
    end
    
    # Get all tasks (children) of this PBI
    tasks = @issue.children.select { |child| child.is_task? && child.visible? }
    
    render :json => {
      :pbi => {
        :id => @issue.id,
        :subject => @issue.subject,
        :tracker_id => @issue.tracker_id,
        :tracker_name => @issue.tracker.name,
        :status_id => @issue.status_id,
        :status_name => @issue.status.name,
        :story_points => @issue.story_points.to_f,
        :sprint_id => @issue.sprint_id,
        :sprint_name => @issue.sprint ? @issue.sprint.name : nil,
        :closed => @issue.scrum_closed?
      },
      :total_tasks => tasks.count,
      :completed_tasks => tasks.select { |task| task.closed? }.count,
      :total_estimated_hours => tasks.sum { |task| task.estimated_hours.to_f }.round(2),
      :total_spent_hours => tasks.sum { |task| task.spent_hours.to_f }.round(2),
      :total_pending_effort => tasks.sum { |task| task.pending_effort.to_f }.round(2),
      :tasks => tasks.map do |task|
        {
          :id => task.id,
          :subject => task.subject,
          :tracker_id => task.tracker_id,
          :tracker_name => task.tracker.name,
          :status_id => task.status_id,
          :status_name => task.status.name,
          :assigned_to_id => task.assigned_to_id,
          :assigned_to_name => task.assigned_to ? task.assigned_to.name : nil,
          :estimated_hours => task.estimated_hours.to_f,
          :spent_hours => task.spent_hours.to_f,
          :pending_effort => task.pending_effort.to_f,
          :closed => task.closed?,
          :created_on => task.created_on,
          :updated_on => task.updated_on
        }
      end
    }
  rescue => _exception
    render_404
  end

private

  # Spikes, refactorings and pairing time for the project, so the stats page can
  # separate technical work from feature work.
  def technical_work_summary
    project_ids = @project.self_and_descendants.select(:id)
    scope = Issue.visible.where(:project_id => project_ids)
    summary = {}
    [[:spike, Scrum::Setting.spike_tracker_ids],
     [:refactor, Scrum::Setting.refactor_tracker_ids]].each do |kind, tracker_ids|
      issues = tracker_ids.any? ? scope.where(:tracker_id => tracker_ids).to_a : []
      summary[kind] = {
        :count => issues.size,
        :story_points => issues.sum { |issue| issue.story_points.to_f }.round(2),
        :closed => issues.count { |issue| issue.closed_on.present? }
      }
    end
    pairs = AgilePairSession.where(:issue_id => scope.select(:id))
                            .where.not(:ended_at => nil)
                            .pluck(:started_at, :ended_at)
    summary[:pairing] = {
      :sessions => AgilePairSession.where(:issue_id => scope.select(:id)).count,
      :minutes => (pairs.sum { |started_at, ended_at| (ended_at - started_at).to_f } / 60.0).round(1)
    }
    summary
  end

  def permitted_time_entry_user_id
    requested_id = params[:time_entry][:user_id]
    return User.current.id if requested_id.blank?
    requested_id = requested_id.to_i
    if requested_id == User.current.id ||
       (User.current.allowed_to?(:log_time_to_others, @project) && @project.users.exists?(:id => requested_id))
      requested_id
    else
      User.current.id
    end
  end

  def render_task(project, task, params)
    render :partial => "post_its/sprint_board/task",
           :status => 200,
           :locals => {:project => project,
                       :task => task,
                       :pbi_status_id => params[:pbi_status_id],
                       :other_pbi_status_ids => params[:other_pbi_status_ids].split(","),
                       :task_id => params[:task_id],
                       :read_only => false}
  end

  def find_sprint
    @sprint = Sprint.find(params[:sprint_id])
    @project = @sprint.project
  rescue
    logger.error("Sprint #{params[:sprint_id]} not found")
    render_404
  end

  def find_pbi
    @pbi = Issue.find(params[:pbi_id])
    @sprint = @pbi.sprint
    @project = @sprint.project
  rescue
    logger.error("PBI #{params[:pbi_id]} not found")
    render_404
  end

  def estimable_pbi?
    @issue.respond_to?(:is_pbi?) && @issue.is_pbi?
  end

  def render_poker_not_estimable
    render :json => { :ok => false, :error => l(:error_poker_not_pbi) }, :status => :unprocessable_entity
  end

  def authorize_action_on_current_project(action)
    if User.current.allowed_to?(action, @project)
      return true
    else
      render_403
      return false
    end
  end

  def authorize_add_issues
    authorize_action_on_current_project(:add_issues)
  end

  def authorize_log_time
    authorize_action_on_current_project(:log_time)
  end

  def authorize_edit_issues
    authorize_action_on_current_project(:edit_issues)
  end

  # Redmine decides which of these the current user may change, so a caller
  # cannot move an issue into a project it has no rights on by posting
  # issue[project_id]. The status workflow rule is checked after assignment.
  def update_attributes(issue, params)
    issue.safe_attributes = normalised_issue_attributes(params[:issue])
    raise 'New status is not allowed' unless issue.new_statuses_allowed_to.include?(issue.status)
  end

  def normalised_issue_attributes(values)
    attributes = {}
    (values || {}).each_pair { |key, value| attributes[key.to_s] = value }
    hours = attributes['estimated_hours']
    attributes['estimated_hours'] = hours.gsub(',', '.') if hours.is_a?(String)
    attributes
  end

  # The sprint is written directly rather than through safe_attributes, so the
  # permission it would have checked is checked here: a user may only put an
  # issue into a sprint of a project where it can add issues.
  def assign_sprint!(issue, sprint)
    if sprint.nil? or !User.current.allowed_to?(:add_issues, sprint.project)
      raise 'Not allowed to add issues to that sprint'
    end
    issue.sprint = sprint
  end

  def move_issue_to_sprint(issue, sprint)
    issue.init_journal(User.current)
    issue.sprint = sprint
    issue.save!
    issue.children.each do |child|
      unless child.closed?
        move_issue_to_sprint(child, sprint)
      end
    end
  end

end
