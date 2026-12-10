# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# Admin screen for report schedules. Redmine standard: an admin-only controller
# rendered with the admin layout, like the core custom-field screens.
class ScrumSchedulesController < ApplicationController

  layout 'admin'
  menu_item :plugins, :only => [:index, :new, :create, :edit, :update]

  before_action :require_admin
  before_action :find_schedule, :only => [:edit, :update, :destroy, :send_now]

  def index
    per_page = per_page_option
    @schedule_count = ScrumReportSchedule.count
    @paginator = Redmine::Pagination::Paginator.new(@schedule_count, per_page, params[:page])
    @schedules = ScrumReportSchedule.order('enabled DESC', 'next_run_at ASC', 'name ASC')
                                   .limit(per_page).offset(@paginator.offset)
    @members_by_project = member_index_for(@schedules)
    @delivery_counts = delivery_counts_for(@schedules, @members_by_project)
    @out_of_scope_counts = out_of_scope_counts_for(@schedules, @members_by_project)
    @recent_deliveries = ScrumReportDelivery.recent_for(@schedules.map(&:id))
    @webhook_deliveries = ScrumWebhookDelivery.recent(20)
    @heartbeat = ScrumRunnerHeartbeat.latest
    @stale_after_minutes = 15
    @daemon_running = ScrumSchedulerLease.daemon_recent?
    @daemon_last_tick_at = ScrumSchedulerLease.last_tick_at
    @daemon_last_tick_by = ScrumSchedulerLease.last_tick_by
    @optouts = ScrumReportOptout.includes(:user).order('scrum_report_optouts.created_on DESC')
    @new_schedule = ScrumReportSchedule.new(:cron => '0 9 1 * *',
                                            :timezone => Time.zone.name,
                                            :scope_type => 'all_projects',
                                            :audience => 'project_members')
  end

  def new
    @schedule = ScrumReportSchedule.new(:timezone => Time.zone.name)
    render :edit
  end

  def create
    @schedule = ScrumReportSchedule.new(schedule_params)
    @schedule.author = User.current
    if @schedule.save
      flash[:notice] = l(:notice_successful_create)
      redirect_to scrum_schedules_path
    else
      render :edit
    end
  end

  def update
    @schedule.assign_attributes(schedule_params)
    if @schedule.save
      flash[:notice] = l(:notice_successful_update)
      redirect_to scrum_schedules_path
    else
      render :edit
    end
  rescue ActiveRecord::StaleObjectError
    @schedule.reload
    flash.now[:error] = l(:error_schedule_stale)
    render :edit
  end

  def destroy
    @schedule.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to scrum_schedules_path
  end

  def opt_out
    user = User.find_by(:login => params[:login].to_s.strip) || User.find_by(:id => params[:user_id])
    if user.nil?
      flash[:error] = l(:error_user_not_found)
    else
      ScrumReportOptout.opt_out!(user, params[:reason])
      flash[:notice] = l(:notice_user_opted_out, :user => user.name)
    end
    redirect_to scrum_schedules_path
  end

  def opt_in
    user = User.find_by(:id => params[:user_id])
    ScrumReportOptout.opt_in!(user)
    flash[:notice] = l(:notice_user_opted_in, :user => user ? user.name : params[:user_id])
    redirect_to scrum_schedules_path
  end

  # Runs the scheduler immediately, without waiting for a page-load tick and
  # without an OS cron entry.
  def run_now
    result = Scrum::SidekiqTicker.tick_once || Scrum::ScheduleRunner.run!
    flash[:notice] = l(:notice_scheduler_ran, :due => result[:due],
                                              :enqueued => result[:enqueued],
                                              :status => result[:status])
    redirect_to scrum_schedules_path
  rescue StandardError => e
    flash[:error] = l(:error_scheduler_failed, :message => e.message)
    redirect_to scrum_schedules_path
  end

  # Delivers now without waiting for the next tick and without touching
  # next_run_at, so a manual send does not shift the schedule.
  def send_now
    count = 0
    @schedule.target_projects.each do |project|
      @schedule.recipient_groups.each do |recipients|
        Scrum::ReportDeliveryJob.perform_later(@schedule.id, project.id, recipients)
        count += 1
      end
    end
    @schedule.update_column(:last_status, "manual (#{count})")
    flash[:notice] = l(:notice_report_queued, :count => count)
    redirect_to scrum_schedules_path
  end

  # Resends a stored webhook payload, so a receiver that was down can be
  # caught up without waiting for the next sprint event.
  def retry_webhook
    delivery = ScrumWebhookDelivery.find_by(:id => params[:id])
    if delivery.nil?
      flash[:error] = l(:error_webhook_delivery_not_found)
    elsif delivery.retry!
      flash[:notice] = l(:notice_webhook_requeued)
    else
      flash[:error] = l(:error_webhook_payload_unreadable)
    end
    redirect_to scrum_schedules_path
  end

  private

  # One pass over the opted-out users and one member load per project, instead of
  # reloading members for every row on the page.
  def delivery_counts_for(schedules, members)
    opted_out_ids = ScrumReportOptout.opted_out_user_ids
    opted_out_emails = ScrumReportOptout.opted_out_emails
    project_count = Project.active.has_module(:scrum).count
    schedules.each_with_object({}) do |schedule, counts|
      counts[schedule.id] = schedule.estimated_delivery_count(opted_out_ids,
                                                              opted_out_emails,
                                                              project_count,
                                                              members)
    end
  end

  # Selected users who are not members of any targeted project. They are skipped
  # on delivery, so the page has to say so instead of showing a larger estimate.
  def out_of_scope_counts_for(schedules, members)
    schedules.each_with_object({}) do |schedule, counts|
      counts[schedule.id] = schedule.out_of_scope_user_count(members)
    end
  end

  # Every project that can appear on this page, with its members preloaded once,
  # so the estimate does not run a query per schedule.
  def member_index_for(schedules)
    scoped = Project.active.has_module(:scrum).includes(:members => [:user, :roles]).to_a
    missing_ids = schedules.map(&:project_id).compact - scoped.map(&:id)
    extra = missing_ids.empty? ? [] : Project.where(:id => missing_ids)
                                           .includes(:members => [:user, :roles]).to_a
    (scoped + extra).each_with_object({}) do |project, index|
      index[project.id] = project.members.to_a
    end
  end

  def find_schedule
    @schedule = ScrumReportSchedule.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  def schedule_params
    permitted = [:name, :cron, :timezone, :scope_type, :project_id, :lock_version,
                 :audience, :emails, :attach_pdf, :enabled,
                 {:audience_role_ids => []}, {:audience_user_ids => []}]
    values = params[:scrum_report_schedule]
    return {} if values.nil?
    attributes = values.permit(*permitted).to_h
    role_ids = Array(attributes.delete('audience_role_ids')).reject(&:blank?)
    user_ids = Array(attributes.delete('audience_user_ids')).reject(&:blank?)
    selected = attributes['audience'] == 'users' ? user_ids : role_ids
    attributes['audience_ids'] = selected.join(',')
    attributes
  end

end
