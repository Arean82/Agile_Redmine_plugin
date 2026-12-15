# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# XP metrics over a set of issues and a date range: pairing totals, the build
# pass rate and the share of technical work.
class XpMetricsTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enumerations, :enabled_modules

  FROM = Date.new(2026, 1, 1)
  TO = Date.new(2026, 1, 10)
  DRIVER = 1
  NAVIGATOR = 2
  OTHER = 3

  def setup
    @created = []
    @issue_a = new_issue('XP pairing item', 1)
    @issue_b = new_issue('XP refactor item', 2)
    AgilePairSession.where(:issue_id => [@issue_a.id, @issue_b.id]).delete_all
    AgileCiStatus.where(:issue_id => [@issue_a.id, @issue_b.id]).delete_all
  end

  def teardown
    Issue.where(:id => @created).destroy_all
  end

  def new_issue(subject, tracker_id)
    issue = Issue.create!(:project_id => 1, :author_id => 1, :tracker_id => tracker_id,
                          :status_id => 1, :subject => subject)
    @created << issue.id
    issue
  end

  def metrics(options = {})
    Scrum::XpMetrics.new([@issue_a, @issue_b], FROM, TO, options)
  end

  def session(started, ended = nil, driver: DRIVER, navigator: NAVIGATOR, issue: @issue_a)
    AgilePairSession.create!(:issue_id => issue.id, :driver_id => driver, :navigator_id => navigator,
                             :started_at => started, :ended_at => ended)
  end

  def test_pairing_totals_and_per_member_split
    session(Time.zone.parse('2026-01-03 10:00'), Time.zone.parse('2026-01-03 11:30'))   # 90 min
    session(Time.zone.parse('2026-01-04 10:00'), Time.zone.parse('2026-01-04 10:30'),
            driver: NAVIGATOR, navigator: OTHER)                                         # 30 min
    session(Time.zone.parse('2026-01-05 10:00'))                                          # running

    pairing = metrics.pairing

    assert_equal 3, pairing[:sessions]
    assert_equal 2, pairing[:finished]
    assert_equal 1, pairing[:running]
    assert_equal 120.0, pairing[:minutes]
    by_user = pairing[:per_member].index_by { |row| row[:user_id] }
    assert_equal 1, by_user[DRIVER][:drive_sessions]
    assert_equal 90.0, by_user[DRIVER][:minutes]
    assert_equal 1, by_user[NAVIGATOR][:navigate_sessions]
    assert_equal 120.0, by_user[NAVIGATOR][:minutes]
    assert_equal 30.0, by_user[OTHER][:minutes]
    assert_equal 2, pairing[:pairs].size
    assert_equal 90.0, pairing[:pairs].first[:minutes]
  end

  def test_pairing_ignores_sessions_outside_the_range
    session(Time.zone.parse('2025-12-20 10:00'), Time.zone.parse('2025-12-20 11:00'))
    session(Time.zone.parse('2026-02-01 10:00'), Time.zone.parse('2026-02-01 11:00'))

    assert_equal 0, metrics.pairing[:sessions]
  end

  def test_ci_pass_rate_counts_only_decided_outcomes
    AgileCiStatus.record!(@issue_a.id, 'passed', 'r1', nil, Time.zone.parse('2026-01-03 10:00'))
    AgileCiStatus.record!(@issue_a.id, 'failed', 'r2', nil, Time.zone.parse('2026-01-04 10:00'))
    AgileCiStatus.record!(@issue_a.id, 'running', 'r3', nil, Time.zone.parse('2026-01-05 10:00'))
    AgileCiStatus.record!(@issue_a.id, 'passed', 'r4', nil, Time.zone.parse('2026-01-06 10:00'))

    ci = metrics.ci

    assert_equal 4, ci[:total]
    assert_equal 2, ci[:by_state]['passed']
    assert_equal 1, ci[:by_state]['failed']
    assert_equal 1, ci[:by_state]['running']
    assert_equal 66.7, ci[:pass_rate_pct]
  end

  def test_ci_pass_rate_is_nil_without_a_decided_build
    AgileCiStatus.record!(@issue_a.id, 'running', 'r1', nil, Time.zone.parse('2026-01-03 10:00'))

    assert_nil metrics.ci[:pass_rate_pct]
  end

  def test_technical_work_share_uses_the_mapped_trackers
    work = metrics(:spike_tracker_ids => [1]).technical_work

    assert_equal 2, work[:total]
    assert_equal 1, work[:spike]
    assert_equal 0, work[:refactor]
    assert_equal 50.0, work[:share_pct]
    assert work[:mapped]
  end

  def test_technical_work_reports_no_mapping
    work = metrics.technical_work

    assert_not work[:mapped]
    assert_equal 0.0, work[:share_pct]
  end
end
