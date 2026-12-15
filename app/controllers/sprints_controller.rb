# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require 'csv'

class SprintsController < ApplicationController

  API_DEFAULT_LIMIT = 25
  API_MAX_LIMIT = 100

  menu_item :sprint
  self.model_object = Sprint

  before_action :find_model_object,
                :only => [:show, :edit, :update, :destroy, :edit_effort, :update_effort, :burndown,
                          :stats, :sort, :spillover, :retrospective, :save_retrospective, :roadmap, :epics,
                          :board_check, :review,
                          :user_stats, :burndown_data, :wbs, :wbs_reparent, :wbs_create_child]
  before_action :find_project_from_association,
                :only => [:show, :edit, :update, :destroy, :edit_effort, :update_effort, :burndown,
                          :stats, :sort, :spillover, :retrospective, :save_retrospective, :roadmap, :epics,
                          :board_check, :review,
                          :user_stats, :burndown_data, :wbs, :wbs_reparent, :wbs_create_child]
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
  before_action :require_sprints_practice

  accept_api_auth :index, :show, :create, :update, :destroy, :spillover, :change_issue_status,
                  :user_stats, :burndown_data, :quick_note, :board_check,
                  :retrospective, :save_retrospective, :roadmap, :epics, :stats,
                  :wbs, :wbs_reparent, :wbs_create_child

  helper :custom_fields
  helper :scrum
  helper :timelog

  include Redmine::Utils::DateCalculation

  include Scrum::SprintBoardActions
  include Scrum::SprintEffortPlanning
  include Scrum::WbsActions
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
        all_sprints = @project.sprints_and_product_backlogs
        limit = api_limit(params[:limit])
        offset = api_offset(params[:offset])
        @sprints = all_sprints.limit(limit).offset(offset)
        render :json => {
          :total_count => all_sprints.count,
          :limit => limit,
          :offset => offset,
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
    board_scope = @sprint.pbis
    @board_pbi_count = board_scope.count
    @board_paginator = Redmine::Pagination::Paginator.new(@board_pbi_count, per_page_option, params[:page])
    @board_pbis = board_scope.limit(per_page_option).offset(@board_paginator.offset)
    respond_to do |format|
      format.html
      format.csv { send_data sprint_csv(@sprint.issues.visible.limit(Setting.issues_export_limit.to_i)),
                               :type => 'text/csv; header=present',
                                                             :filename => "sprint-#{@sprint.id}.csv" }
      format.pdf { send_data sprint_pdf, :type => 'application/pdf',
                                         :filename => "sprint-#{@sprint.id}.pdf",
                                         :disposition => 'inline' }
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
      next_name = Sprint.next_name_from(last_sprint.name)
      @sprint.name = next_name || Scrum::Setting.default_sprint_name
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
              :scope_locked => @sprint.scope_locked?,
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
    notice_msg = l(:notice_successful_update)

    # A sprint cannot be closed while unfinished work is still in it, so in
    # automatic spillover mode the work leaves first and the close then passes
    # the model's own check; in manual mode the check refuses the close and the
    # user runs spillover from its page.
    if was_open && @sprint.status == 'closed' && Scrum::Setting.spillover_mode == 'automatic' &&
       @sprint.open_issues.any?
      result = @sprint.spillover_incomplete_issues(User.current)
      if result[:success] && result[:moved_count].to_i > 0
        notice_msg = "#{l(:notice_successful_update)} #{result[:message]}"
      end
    end

    if @sprint.save
      # Check if automated sprint spillover is enabled and sprint was just closed
      if was_open && @sprint.status == 'closed'
        webhook_url = Scrum::Setting.webhook_url.to_s.strip
        if webhook_url.present?
          Scrum::WebhookNotifier.notify_later(webhook_url,
                                              {:text => "Sprint *#{@sprint.name}* in *#{@project.name}* was closed!"},
                                              'sprint_completed')
        end
        if Scrum::Setting.notify_on_sprint_completed == '1'
          recipients = @project.members.includes(:user).map(&:user).compact.select(&:mail).map(&:mail).uniq
          if recipients.any?
            begin
              SprintMailer.sprint_completed(@sprint.id, recipients).deliver_later
            rescue StandardError => e
              Rails.logger.warn("Scrum sprint report enqueue failed (#{e.class}: #{e.message}), sending inline")
              begin
                SprintMailer.sprint_completed(@sprint.id, recipients).deliver_now
              rescue StandardError => inner
                Rails.logger.error("Scrum sprint report email failed: #{inner.class}: #{inner.message}")
              end
            end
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

  # Sprint review: completed work, carry-over, improvement loop and build state,
  # all read from the sprint itself.
  def review
    @summary = @sprint.review_summary
    respond_to do |format|
      format.html
    end
  end

  # Version probe for the board poller: the member list and the newest journal of
  # the sprint's issues change whenever a card moves or is edited.
  def board_check
    issues = Issue.where(:sprint_id => @sprint.id)
    version = [issues.maximum(:updated_on), Journal.where(:journalized_type => 'Issue', :journalized_id => issues.select(:id)).maximum(:created_on)]
    respond_to do |format|
      format.json {
        render :json => {
          :version => version.compact.max.to_s,
          :count => issues.count
        }
      }
    end
  end

  def retrospective
    @retro_data = @sprint.retrospective ? @sprint.retrospective.to_h : {}
    respond_to do |format|
      format.html
      format.csv { send_data retrospective_csv, :type => 'text/csv; header=present',
                                               :filename => "retrospective-#{@sprint.id}.csv" }
      format.pdf { send_data retrospective_pdf, :type => 'application/pdf',
                                               :filename => "retrospective-#{@sprint.id}.pdf",
                                               :disposition => 'inline' }
      format.api { render :json => { :sprint_id => @sprint.id, :retrospective => @retro_data } }
    end
  end

  def save_retrospective
    SprintRetrospective.record!(@sprint.id, params, User.current)
    respond_to do |format|
      format.html {
        flash[:notice] = l(:notice_successful_update)
        redirect_to retrospective_sprint_path(@sprint)
      }
      format.api {
        render :json => {
          :sprint_id => @sprint.id,
          :retrospective => @sprint.retrospective ? @sprint.retrospective.to_h : {}
        }
      }
    end
  end

  def epics
    epic_scope = @sprint.pbis
    @epic_pbi_count = epic_scope.count
    @epic_paginator = Redmine::Pagination::Paginator.new(@epic_pbi_count, per_page_option, params[:page])
    @pbis = epic_scope.includes(:fixed_version, :status, :assigned_to)
                      .limit(per_page_option).offset(@epic_paginator.offset)
    children = Issue.where(:parent_id => @pbis.map(&:id)).visible.includes(:status, :assigned_to)
    @tasks_by_parent = children.group_by(&:parent_id)
    @epics = @pbis.group_by(&:fixed_version)
    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :sprint_id => @sprint.id,
          :total_count => @epic_pbi_count,
          :pbis => @pbis.map do |pbi|
            {
              :id => pbi.id,
              :subject => pbi.subject,
              :status_id => pbi.status_id,
              :status_name => pbi.status ? pbi.status.name : nil,
              :assigned_to_id => pbi.assigned_to_id,
              :version_id => pbi.fixed_version_id,
              :version_name => pbi.fixed_version ? pbi.fixed_version.name : nil,
              :story_points => pbi.story_points.to_f,
              :task_ids => (@tasks_by_parent[pbi.id] || []).map(&:id)
            }
          end
        }
      }
    end
  end

  def roadmap
    @sprints = @project.sprints.order(:sprint_start_date => :asc)
    @versions = @project.versions.order(:effective_date => :asc)
    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :project => { :id => @project.id, :name => @project.name },
          :sprints => @sprints.map do |sprint|
            {
              :id => sprint.id,
              :name => sprint.name,
              :status => sprint.status,
              :is_product_backlog => sprint.is_product_backlog,
              :start_date => sprint.sprint_start_date,
              :end_date => sprint.sprint_end_date,
              :story_points => sprint.story_points.to_f,
              :closed_story_points => sprint.closed_story_points.to_f
            }
          end,
          :versions => @versions.map do |version|
            {
              :id => version.id,
              :name => version.name,
              :effective_date => version.effective_date
            }
          end
        }
      }
    end
  end

  def spillover
    result = Scrum::ScopeLock.unlocked { @sprint.spillover_incomplete_issues(User.current) }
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
            :moved_tasks_count => result[:moved_tasks_count] || 0,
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

  RETROSPECTIVE_LABELS = {
    'went_well' => :label_retro_went_well,
    'didnt_go_well' => :label_retro_didnt_go_well,
    'action_items' => :label_retro_action_items
  }.freeze

  private

  # A missing, zero, negative or absurd limit is clamped rather than passed to
  # SQL: LIMIT -1 is rejected by PostgreSQL and a huge value loads the whole table.
  def api_limit(value)
    limit = value.to_i
    return API_DEFAULT_LIMIT if limit <= 0
    limit > API_MAX_LIMIT ? API_MAX_LIMIT : limit
  end

  def api_offset(value)
    offset = value.to_i
    offset.negative? ? 0 : offset
  end

  def retrospective_rows
    RETROSPECTIVE_LABELS.map do |key, label|
      [I18n.t(label), @retro_data[key].to_s]
    end
  end

  def retrospective_csv
    CSV.generate do |csv|
      csv << Scrum::CsvSanitizer.row([I18n.t(:label_sprint), @sprint.name])
      retrospective_rows.each { |row| csv << Scrum::CsvSanitizer.row(row) }
      csv << Scrum::CsvSanitizer.row([I18n.t(:label_updated_by), @retro_data['updated_by']])
    end
  end

  def retrospective_pdf
    Scrum::PdfExport.table("#{I18n.t(:label_retrospective)} - #{@sprint.name}",
                           [I18n.t(:label_retro_heading), I18n.t(:label_comment)],
                           retrospective_rows, 'P')
  end

  # Mirrors the board rather than flattening it: one block per status column,
  # each listing the PBIs in that column with their tasks nested underneath.
  def sprint_pdf
    Scrum::PdfExport.table(
      "#{l(:label_sprint_board)} - #{@sprint.name}",
      [l(:field_status), l(:label_pbi_plural), l(:field_subject),
       l(:field_tracker), l(:field_assigned_to),
       l(:label_story_points), l(:field_pending_effort)],
      sprint_board_rows)
  end

  def sprint_board_rows
    limit = Setting.issues_export_limit.to_i
    emitted = 0
    pbis = @sprint.pbis.to_a
    rows = []

    IssueStatus.task_statuses.each do |status|
      pbis.each do |pbi|
        break if emitted >= limit
        tasks = if pbi.is_simple_pbi?
                  pbi.status_id == status.id ? [pbi] : []
                else
                  pbi.children.select { |child| child.status_id == status.id && child.visible? }
                end
        next if tasks.empty?

        tasks.each do |task|
          break if emitted >= limit
          rows << [status.name,
                   pbi.is_simple_pbi? ? '' : pbi.subject,
                   task.subject,
                   task.tracker && task.tracker.name,
                   task.assigned_to && task.assigned_to.name,
                   task.is_simple_pbi? ? pbi.story_points.to_f : '',
                   task.pending_effort.to_f]
          emitted += 1
        end
      end
      break if emitted >= limit
    end

    rows
  end

  def sprint_csv(issues)
    CSV.generate do |csv|
      csv << [I18n.t(:field_id), I18n.t(:field_subject), I18n.t(:field_tracker),
              I18n.t(:field_status), I18n.t(:field_assigned_to),
              I18n.t(:field_pending_effort), I18n.t(:label_story_points)]
      issues.each do |issue|
        csv << Scrum::CsvSanitizer.row([issue.id, issue.subject,
                                        issue.tracker && issue.tracker.name,
                                        issue.status && issue.status.name,
                                        issue.assigned_to && issue.assigned_to.name,
                                        issue.pending_effort.to_f, issue.story_points.to_f])
      end
    end
  end

end
