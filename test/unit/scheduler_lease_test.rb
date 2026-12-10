# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# The lease is what makes a cron-less schedule safe on a multi-worker server:
# only the process that wins the conditional UPDATE runs the tick.
class SchedulerLeaseTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    Scrum::Setting.stubs(:max_report_deliveries).returns('200')
    ScrumSchedulerLease.ensure_lease!
    ScrumSchedulerLease.unscoped.update_all(:owner => nil, :locked_until => nil,
                                            :last_tick_at => nil, :tick_count => 0)
  end

  def test_a_single_lease_row_exists
    assert_not_nil ScrumSchedulerLease.lease
  end

  def test_first_claim_wins_and_the_second_loses
    assert ScrumSchedulerLease.claim!('worker-a')
    refute ScrumSchedulerLease.claim!('worker-b')
    assert_equal 'worker-a', ScrumSchedulerLease.lease.owner
  end

  def test_an_expired_lease_can_be_taken_over
    ScrumSchedulerLease.unscoped.where(:id => 1)
                       .update_all(:owner => 'dead', :locked_until => 5.minutes.ago)
    assert ScrumSchedulerLease.claim!('worker-c')
    assert_equal 'worker-c', ScrumSchedulerLease.lease.owner
  end

  def test_release_frees_the_lease_and_counts_the_tick
    ScrumSchedulerLease.claim!('worker-a')
    ScrumSchedulerLease.release!
    assert_nil ScrumSchedulerLease.lease.locked_until
    assert_equal 1, ScrumSchedulerLease.lease.tick_count
    assert ScrumSchedulerLease.claim!('worker-b'), 'a released lease must be claimable'
  end

  def test_due_is_false_right_after_a_tick
    ScrumSchedulerLease.unscoped.where(:id => 1).update_all(:last_tick_at => Time.now)
    refute ScrumSchedulerLease.due?
  end

  def test_due_is_true_when_nothing_has_run
    ScrumSchedulerLease.unscoped.where(:id => 1).update_all(:last_tick_at => nil)
    assert ScrumSchedulerLease.due?
  end

  def test_tick_runs_the_runner_once
    ScrumReportSchedule.delete_all
    ScrumReportSchedule.create!(:name => 'Due', :cron => '0 9 * * *', :timezone => 'UTC',
                                :scope_type => 'project', :project_id => @project.id,
                                :audience => 'emails', :emails => 'a@example.com')
    ScrumReportSchedule.update_all(:next_run_at => 5.minutes.ago)

    result = ScrumSchedulerLease.tick!('worker-a')
    assert_not_nil result
    assert_equal 1, result[:due]

    # A tick releases the lease when it finishes, so a second run is allowed.
    # While one process holds the lease, another must not run.
    assert ScrumSchedulerLease.claim!('worker-b')
    ScrumReportSchedule.update_all(:next_run_at => 5.minutes.ago)
    assert_nil ScrumSchedulerLease.tick!('worker-c'), 'a held lease must block another process'
  end

  def test_the_tick_interval_follows_the_setting
    Scrum::Setting.stubs(:scheduler_interval_seconds).returns('15')
    assert_equal 15, ScrumSchedulerLease.interval_seconds
  end

  def test_the_tick_interval_is_floored_at_the_minimum
    Scrum::Setting.stubs(:scheduler_interval_seconds).returns('1')
    assert_equal ScrumSchedulerLease::MIN_INTERVAL_SECONDS,
                 ScrumSchedulerLease.interval_seconds
  end

  def test_the_lease_and_the_daemon_use_the_same_floor
    assert_equal Scrum::SidekiqTicker::MIN_INTERVAL,
                 ScrumSchedulerLease::MIN_INTERVAL_SECONDS
  end

end
