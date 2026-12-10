# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class ScheduleRunnerTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    Scrum::Setting.stubs(:max_report_deliveries).returns('200')
    # The test environment runs jobs inline; queue them instead so the runner
    # can be checked without sending mail.
    @previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    ActiveJob::Base.queue_adapter.enqueued_jobs.clear
  end

  def teardown
    ActiveJob::Base.queue_adapter = @previous_adapter
  end

  def due_schedule(attributes = {})
    schedule = ScrumReportSchedule.create!({:name => 'Due', :cron => '0 9 * * *',
                                            :scope_type => 'project', :project_id => @project.id,
                                            :audience => 'emails', :emails => 'a@example.com',
                                            :timezone => 'UTC'}.merge(attributes))
    schedule.update_column(:next_run_at, 5.minutes.ago)
    schedule
  end

  def test_queues_one_delivery_per_project_and_recipient_group
    schedule = due_schedule
    assert_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size', 1 do
      Scrum::ScheduleRunner.run!
    end
    assert_equal 'queued', schedule.reload.last_status
    assert schedule.next_run_at > Time.now
  end

  def test_skips_disabled_schedules
    schedule = due_schedule(:enabled => false)
    schedule.update_column(:next_run_at, 5.minutes.ago)
    assert_no_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size' do
      Scrum::ScheduleRunner.run!
    end
  end

  def test_records_a_heartbeat
    due_schedule
    assert_difference 'ScrumRunnerHeartbeat.count', 1 do
      Scrum::ScheduleRunner.run!
    end
    beat = ScrumRunnerHeartbeat.latest
    assert_equal 1, beat.due_count
    assert_equal 1, beat.enqueued_count
    assert_equal 'ok', beat.status
  end

  def test_heartbeat_is_recorded_even_with_nothing_due
    assert_difference 'ScrumRunnerHeartbeat.count', 1 do
      Scrum::ScheduleRunner.run!
    end
    assert_equal 0, ScrumRunnerHeartbeat.latest.due_count
  end

  def test_respects_the_delivery_cap
    due_schedule
    due_schedule(:name => 'Second')
    Scrum::Setting.stubs(:max_report_deliveries).returns('1')
    result = Scrum::ScheduleRunner.run!
    assert_equal 1, result[:enqueued]
    assert_equal 'capped', result[:status]
  end

  def test_two_runs_do_not_deliver_the_same_schedule_twice
    due_schedule
    Scrum::ScheduleRunner.run!
    assert_no_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size' do
      Scrum::ScheduleRunner.run!
    end
  end

  def test_heartbeat_trim_keeps_the_newest_rows
    (ScrumRunnerHeartbeat::KEEP_ROWS + 5).times do |index|
      ScrumRunnerHeartbeat.create!(:ran_at => index.minutes.ago, :due_count => 0, :enqueued_count => 0)
    end
    ScrumRunnerHeartbeat.trim!
    assert_equal ScrumRunnerHeartbeat::KEEP_ROWS, ScrumRunnerHeartbeat.count
  end

  # Redmine 7 keeps addresses in email_addresses; a lookup on users.mail raised
  # PG::UndefinedColumn and aborted the whole tick for a users-audience schedule.
  def test_a_users_audience_schedule_is_delivered_and_does_not_crash
    user = users(:users_001)
    due_schedule(:audience => 'users', :audience_ids => user.id.to_s)
    assert_difference 'ActiveJob::Base.queue_adapter.enqueued_jobs.size', 1 do
      Scrum::ScheduleRunner.run!
    end
  end

  def test_the_locale_of_a_single_user_audience_is_that_users_language
    user = users(:users_001)
    user.update_column(:language, 'fr')
    schedule = due_schedule(:audience => 'users', :audience_ids => user.id.to_s)
    assert_equal 'fr', Scrum::ScheduleRunner.locale_for(schedule, [user.mail]).to_s
  end

  def test_an_unknown_recipient_address_falls_back_to_the_default_language
    schedule = due_schedule(:audience => 'users', :audience_ids => users(:users_001).id.to_s)
    locale = Scrum::ScheduleRunner.locale_for(schedule, ['nobody@example.invalid'])
    assert_equal ::Setting.default_language.to_s, locale.to_s
  end

end
