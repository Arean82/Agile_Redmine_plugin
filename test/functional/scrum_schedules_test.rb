# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class ScrumSchedulesTest < Redmine::ControllerTest
  tests ScrumSchedulesController

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    @previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    ActiveJob::Base.queue_adapter.enqueued_jobs.clear
    ScrumSchedulerLease.ensure_lease!
    ScrumSchedulerLease.unscoped.update_all(:owner => nil, :locked_until => nil,
                                            :last_tick_at => nil, :tick_count => 0)
  end

  def teardown
    ActiveJob::Base.queue_adapter = @previous_adapter
  end

  def login_as_admin
    @request.session[:user_id] = 1
  end

  def valid_params(overrides = {})
    {:scrum_report_schedule => {
      :name => 'Monthly report',
      :cron => '0 9 1 * *',
      :timezone => 'UTC',
      :scope_type => 'project',
      :project_id => @project.id,
      :audience => 'emails',
      :emails => 'stakeholder@example.com',
      :enabled => '1'
    }.merge(overrides)}
  end

  def test_index_requires_admin
    @request.session[:user_id] = users(:users_002).id
    get :index
    assert_response :forbidden
  end

  def test_index_lists_schedules_and_warns_when_the_runner_never_ran
    login_as_admin
    ScrumReportSchedule.delete_all
    ScrumRunnerHeartbeat.delete_all
    get :index
    assert_response :success
    assert_select 'div.flash.warning', :text => /runner has never run/i
  end

  def test_index_shows_the_last_heartbeat
    login_as_admin
    ScrumRunnerHeartbeat.record!(2, 3, 'ok')
    get :index
    assert_response :success
    assert_select 'p.nodata'
    assert_select 'div.flash.warning', :count => 0
  end

  def test_creates_a_schedule
    login_as_admin
    assert_difference 'ScrumReportSchedule.count', 1 do
      post :create, :params => valid_params
    end
    assert_response :redirect
    schedule = ScrumReportSchedule.order('id DESC').first
    assert_equal 'Monthly report', schedule.name
    assert_not_nil schedule.next_run_at
    assert_equal User.find(1).id, schedule.author_id
  end

  def test_rejects_an_invalid_cron
    login_as_admin
    assert_no_difference 'ScrumReportSchedule.count' do
      post :create, :params => valid_params(:cron => '99 99 * * *')
    end
    assert_response :success
    assert_select '#errorExplanation'
  end

  def test_updates_a_schedule
    login_as_admin
    post :create, :params => valid_params
    schedule = ScrumReportSchedule.order('id DESC').first

    put :update, :params => valid_params(:name => 'Renamed').merge(:id => schedule.id)
    assert_response :redirect
    assert_equal 'Renamed', schedule.reload.name
  end

  def test_deletes_a_schedule
    login_as_admin
    post :create, :params => valid_params
    schedule = ScrumReportSchedule.order('id DESC').first
    assert_difference 'ScrumReportSchedule.count', -1 do
      delete :destroy, :params => {:id => schedule.id}
    end
    assert_response :redirect
  end

  def test_send_now_queues_without_moving_the_schedule
    login_as_admin
    post :create, :params => valid_params
    schedule = ScrumReportSchedule.order('id DESC').first
    next_run = schedule.next_run_at

    assert_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size', 1 do
      post :send_now, :params => {:id => schedule.id}
    end
    assert_response :redirect
    assert_equal next_run, schedule.reload.next_run_at
    assert_match 'manual', schedule.last_status
  end

  def test_run_now_runs_the_scheduler_from_the_browser
    login_as_admin
    post :create, :params => valid_params
    ScrumReportSchedule.update_all(:next_run_at => 5.minutes.ago)

    assert_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size' do
      post :run_now
    end
    assert_response :redirect
    follow_redirect! rescue nil
    assert ScrumRunnerHeartbeat.latest, 'a heartbeat must be recorded'
  end

  def test_a_page_load_queues_a_scheduler_tick_when_due
    login_as_admin
    ScrumSchedulerLease.ensure_lease!
    ScrumSchedulerLease.unscoped.update_all(:last_tick_at => nil, :locked_until => nil,
                                            :last_tick_by => nil)

    get :index
    assert_response :success
    jobs = ActiveJob::Base.queue_adapter.enqueued_jobs.map { |job| job[:job].to_s }
    assert_equal 1, jobs.count('Scrum::SchedulerTickJob'), jobs.inspect
    assert_equal 1, ScrumSchedulerLease.lease.tick_count
  end

  def test_the_page_load_hook_stands_down_when_the_daemon_is_alive
    login_as_admin
    ScrumSchedulerLease.unscoped.update_all(:last_tick_by => 'host:sidekiq:3',
                                            :last_tick_at => Time.now, :locked_until => nil,
                                            :tick_count => 0)
    assert_no_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size' do
      get :index
    end
    assert_equal 0, ScrumSchedulerLease.lease.tick_count
  end

  def test_a_second_page_load_does_not_queue_another_tick
    login_as_admin
    get :index
    assert_no_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size' do
      get :index
    end
  end

  def test_index_reports_the_daemon_as_running
    login_as_admin
    ScrumSchedulerLease.unscoped.update_all(:last_tick_by => 'host:sidekiq:9',
                                            :last_tick_at => Time.now, :locked_until => nil)
    get :index
    assert_response :success
    assert_select 'p.nodata', :text => /running/i
  end

  def test_index_reports_the_daemon_as_stopped
    login_as_admin
    ScrumSchedulerLease.unscoped.update_all(:last_tick_by => nil, :last_tick_at => nil)
    get :index
    assert_response :success
    assert_select 'p.nodata', :text => /not running/i
  end

  def test_opt_out_and_opt_in_from_the_browser
    login_as_admin
    user = users(:users_002)

    assert_difference 'ScrumReportOptout.count', 1 do
      post :opt_out, :params => {:login => user.login, :reason => 'on leave'}
    end
    assert_response :redirect
    assert ScrumReportOptout.opted_out?(user)

    assert_difference 'ScrumReportOptout.count', -1 do
      post :opt_in, :params => {:user_id => user.id}
    end
    refute ScrumReportOptout.opted_out?(user)
  end

  def test_opt_out_with_an_unknown_login_reports_an_error
    login_as_admin
    assert_no_difference 'ScrumReportOptout.count' do
      post :opt_out, :params => {:login => 'nobody-here'}
    end
    assert_response :redirect
    assert_equal I18n.t(:error_user_not_found), flash[:error]
  end

  def test_delivery_job_sends_the_report
    schedule = ScrumReportSchedule.create!(:name => 'Job', :cron => '0 9 * * *',
                                           :timezone => 'UTC', :scope_type => 'project',
                                           :project_id => @project.id, :audience => 'emails',
                                           :emails => 'someone@example.com')
    assert_difference 'ActionMailer::Base.deliveries.size', 1 do
      Scrum::ReportDeliveryJob.perform_now(schedule.id, @project.id, ['someone@example.com'])
    end
  end

end
