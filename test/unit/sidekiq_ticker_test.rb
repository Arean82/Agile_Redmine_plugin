# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# The tick that used to depend on a page load now runs in the Sidekiq service.
class SidekiqTickerTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    Scrum::Setting.stubs(:max_report_deliveries).returns('200')
    Scrum::Setting.stubs(:scheduler_interval_seconds).returns('60')
    ScrumSchedulerLease.ensure_lease!
    ScrumSchedulerLease.unscoped.update_all(:owner => nil, :locked_until => nil,
                                            :last_tick_at => nil, :tick_count => 0)
    ScrumReportSchedule.delete_all
  end

  def teardown
    Scrum::SidekiqTicker.stop!
  end

  def due_schedule
    schedule = ScrumReportSchedule.create!(:name => 'Due', :cron => '0 9 * * *', :timezone => 'UTC',
                                           :scope_type => 'project', :project_id => @project.id,
                                           :audience => 'emails', :emails => 'a@example.com')
    schedule.update_column(:next_run_at, 5.minutes.ago)
    schedule
  end

  # A fake queue client, so the hook registration is tested without asserting
  # that an optional gem happens to be installed in the environment running the
  # test. That assertion failed on every CI leg that has no Sidekiq.
  class FakeSidekiqConfig
    attr_reader :events

    def initialize
      @events = []
    end

    def on(event, &_block)
      @events << event
      nil
    end
  end

  class FakeSidekiqClient
    attr_reader :config

    def initialize
      @config = FakeSidekiqConfig.new
    end

    def configure_server
      yield @config
      nil
    end
  end

  def test_install_is_a_safe_no_op_when_sidekiq_is_absent
    Scrum::SidekiqTicker.stubs(:sidekiq_available?).returns(false)
    refute Scrum::SidekiqTicker.install!, 'a deployment without Sidekiq must still boot'
  end

  def test_install_registers_startup_and_shutdown_hooks
    client = FakeSidekiqClient.new
    Scrum::SidekiqTicker.stubs(:sidekiq_available?).returns(true)
    Scrum::SidekiqTicker.stubs(:sidekiq_module).returns(client)
    assert Scrum::SidekiqTicker.install!
    assert_equal [:startup, :shutdown], client.config.events
  end

  def test_sidekiq_availability_never_raises
    assert_includes [true, false], Scrum::SidekiqTicker.sidekiq_available?
  end

  def test_interval_falls_back_to_the_default_when_too_small
    Scrum::Setting.stubs(:scheduler_interval_seconds).returns('1')
    assert_equal Scrum::SidekiqTicker::DEFAULT_INTERVAL, Scrum::SidekiqTicker.interval
  end

  def test_interval_uses_the_configured_value
    Scrum::Setting.stubs(:scheduler_interval_seconds).returns('120')
    assert_equal 120, Scrum::SidekiqTicker.interval
  end

  def test_start_and_stop_manage_the_thread
    assert Scrum::SidekiqTicker.start!
    assert Scrum::SidekiqTicker.running?
    refute Scrum::SidekiqTicker.start!, 'starting twice must be a no-op'
    assert Scrum::SidekiqTicker.stop!
    refute Scrum::SidekiqTicker.running?
  end

  def test_tick_once_runs_the_due_schedule_and_records_a_heartbeat
    due_schedule
    assert_difference 'ScrumRunnerHeartbeat.count', 1 do
      result = Scrum::SidekiqTicker.tick_once
      assert_not_nil result
      assert_equal 1, result[:due]
    end
    assert_equal 1, ScrumSchedulerLease.lease.tick_count
  end

  def test_tick_once_skips_when_a_lease_is_held
    due_schedule
    assert ScrumSchedulerLease.claim!('other-process')
    assert_nil Scrum::SidekiqTicker.tick_once
  end

  def test_tick_once_does_nothing_when_not_due_yet
    due_schedule
    ScrumSchedulerLease.unscoped.update_all(:last_tick_at => Time.now)
    assert_nil Scrum::SidekiqTicker.tick_once
  end

end
