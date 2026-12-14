# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Lean flow metrics on a sprint: throughput per working day, a control chart of
# per-PBI cycle time with its mean, and flow efficiency as cycle time over lead
# time. All three are measured from issue timestamps, never estimated.
class SprintFlowMetricsTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enabled_modules, :sprints

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    # Sprint#pbis selects the configured PBI trackers and statuses; without this
    # the metrics see no PBIs at all and every number is legitimately zero.
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([1])
    Scrum::Setting.stubs(:pbi_status_ids).returns(IssueStatus.pluck(:id))
    @sprint = Sprint.create!(:name => 'Flow Sprint', :project => @project, :status => 'open',
                             :user_id => User.find(1).id,
                             :sprint_start_date => Date.new(2026, 1, 5),
                             :sprint_end_date => Date.new(2026, 1, 16))
  end

  # sprint_id is a guarded safe attribute (it requires edit_issues on the
  # project), and a unit test has no signed-in user, so the sprint is assigned
  # directly rather than through mass assignment.
  def closed_pbi(subject, created_on, closed_on)
    issue = Issue.create!(:project => @project, :author_id => 1, :tracker_id => 1,
                          :subject => subject)
    issue.update_columns(:sprint_id => @sprint.id,
                         :created_on => created_on, :closed_on => closed_on,
                         :status_id => IssueStatus.where(:is_closed => true).first.id)
    @sprint.reload
    issue
  end

  def test_throughput_counts_closed_pbis_per_working_day
    closed_pbi('Closed one', Time.zone.parse('2026-01-05 09:00'), Time.zone.parse('2026-01-07 17:00'))
    closed_pbi('Closed two', Time.zone.parse('2026-01-05 09:00'), Time.zone.parse('2026-01-07 18:00'))

    days = @sprint.throughput_by_day
    counts = days.to_h { |day| [day[:date], day[:count]] }

    assert_equal 2, counts[Date.new(2026, 1, 7)]
    assert_equal 0, counts[Date.new(2026, 1, 8)]
    assert_equal @sprint.sprint_working_days.size, days.size
  end

  def test_control_chart_orders_items_by_close_date_and_reports_the_mean
    first = closed_pbi('First', Time.zone.parse('2026-01-05 09:00'), Time.zone.parse('2026-01-07 09:00'))
    second = closed_pbi('Second', Time.zone.parse('2026-01-05 09:00'), Time.zone.parse('2026-01-11 09:00'))

    series = @sprint.cycle_time_series

    assert_equal [first.id, second.id], (series[:items].map { |item| item[:issue_id] })
    assert_equal 2.0, series[:items].first[:cycle_days]
    assert_equal 6.0, series[:items].last[:cycle_days]
    assert_equal 4.0, series[:mean]
  end

  def test_control_chart_is_empty_without_closed_pbis
    series = @sprint.cycle_time_series

    assert_equal [], series[:items]
    assert_equal 0.0, series[:mean]
  end

  def test_flow_efficiency_is_cycle_over_lead_time
    closed_pbi('Flow', Time.zone.parse('2026-01-05 09:00'), Time.zone.parse('2026-01-10 09:00'))

    efficiency = @sprint.flow_efficiency

    # No status journal exists, so cycle time falls back to the created time:
    # every day in the system counts as worked.
    assert_equal 5.0, efficiency[:lead_days]
    assert_equal 5.0, efficiency[:cycle_days]
    assert_equal 100.0, efficiency[:ratio]
  end

  def test_flow_efficiency_is_zero_without_closed_pbis
    efficiency = @sprint.flow_efficiency

    assert_equal 0.0, efficiency[:ratio]
    assert_equal 0.0, efficiency[:lead_days]
  end
end
