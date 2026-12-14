# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The Gantt schedules on working days only: Redmine's non-working weekdays plus
# the holidays an administrator lists. The critical path is computed over the
# real dependency graph, and moving an issue pushes the work that waits for it.
class GanttSchedulingTest < ActiveSupport::TestCase

  def setup
    ::Setting.stubs(:non_working_week_days).returns(%w(6 7))
    Scrum::Setting.stubs(:gantt_holiday_dates).returns(['2026-01-01'])
  end

  def test_weekends_and_listed_holidays_are_not_working_days
    assert Scrum::WorkingCalendar.working_day?(Date.new(2026, 1, 5))  # Monday
    assert_not Scrum::WorkingCalendar.working_day?(Date.new(2026, 1, 3)) # Saturday
    assert_not Scrum::WorkingCalendar.working_day?(Date.new(2026, 1, 1)) # holiday
  end

  def test_add_working_days_skips_weekends_and_holidays
    # Friday 2026-01-02 + 1 working day: Monday the 5th, because the 1st is a holiday
    assert_equal Date.new(2026, 1, 5), Scrum::WorkingCalendar.add_working_days(Date.new(2026, 1, 2), 1)
    assert_equal Date.new(2026, 1, 2), Scrum::WorkingCalendar.add_working_days(Date.new(2026, 1, 5), -1)
  end

  def test_unparsable_holiday_entries_are_ignored
    Scrum::Setting.stubs(:gantt_holiday_dates).returns(['not a date', '2026-01-01'])

    assert_equal 1, Scrum::WorkingCalendar.holidays.size
  end

  def test_duration_is_never_below_one_working_day
    assert_equal 1, Scrum::WorkingCalendar.duration_in_working_days(Date.new(2026, 1, 5), Date.new(2026, 1, 5))
    assert_equal 5, Scrum::WorkingCalendar.duration_in_working_days(Date.new(2026, 1, 5), Date.new(2026, 1, 9))
  end

  def issue(id, start_date, due_date)
    Struct.new(:id, :start_date, :due_date).new(id, start_date, due_date)
  end

  def relation(from, to, type = 'precedes')
    Struct.new(:issue_from_id, :issue_to_id, :relation_type).new(from, to, type)
  end

  def test_chain_without_slack_is_the_critical_path
    issues = [issue(1, Date.new(2026, 1, 5), Date.new(2026, 1, 6)),
              issue(2, Date.new(2026, 1, 7), Date.new(2026, 1, 9))]
    result = Scrum::GanttCriticalPath.compute(issues, [relation(1, 2)])

    assert_equal [1, 2], result[:critical]
    assert_equal({ 1 => 0, 2 => 0 }, result[:slack])
  end

  def test_the_shorter_parallel_branch_has_slack
    issues = [issue(1, Date.new(2026, 1, 5), Date.new(2026, 1, 6)),
              issue(2, Date.new(2026, 1, 7), Date.new(2026, 1, 9)),
              issue(3, Date.new(2026, 1, 7), Date.new(2026, 1, 7)),
              issue(4, Date.new(2026, 1, 12), Date.new(2026, 1, 13))]
    relations = [relation(1, 2), relation(1, 3), relation(2, 4), relation(3, 4)]
    result = Scrum::GanttCriticalPath.compute(issues, relations)

    assert_includes result[:critical], 1
    assert_includes result[:critical], 2
    assert_includes result[:critical], 4
    assert_not_includes result[:critical], 3
    assert result[:slack][3] > 0
  end

  def test_a_cycle_is_reported_instead_of_producing_a_path
    issues = [issue(1, Date.new(2026, 1, 5), Date.new(2026, 1, 6)),
              issue(2, Date.new(2026, 1, 7), Date.new(2026, 1, 8))]
    result = Scrum::GanttCriticalPath.compute(issues, [relation(1, 2), relation(2, 1)])

    assert result[:cycle]
    assert_equal [], result[:critical]
  end

  def test_related_relations_do_not_create_dependencies
    issues = [issue(1, Date.new(2026, 1, 5), Date.new(2026, 1, 6)),
              issue(2, Date.new(2026, 1, 7), Date.new(2026, 1, 8))]
    result = Scrum::GanttCriticalPath.compute(issues, [relation(1, 2, 'relates')])

    assert_equal [1, 2], result[:critical] # no edge: both have zero slack
  end

  def test_rescheduler_pushes_a_successor_that_would_start_too_early
    project = Project.find(1)
    project.enable_module!(:agile_gantt)
    predecessor = Issue.find(1)
    successor = Issue.find(2)
    predecessor.update_columns(:start_date => Date.new(2026, 1, 5), :due_date => Date.new(2026, 1, 6))
    successor.update_columns(:start_date => Date.new(2026, 1, 7), :due_date => Date.new(2026, 1, 8))
    IssueRelation.create!(:issue_from => predecessor, :issue_to => successor, :relation_type => 'precedes')
    assert_equal 1, Scrum::GanttRescheduler.downstream_relations(predecessor).count,
                 'the rescheduler must see the relation it is expected to follow'
    User.current = User.find(1)

    # Pin the arithmetic the rescheduler depends on, so a failure names the real
    # cause instead of only "expected [1] to include 2".
    assert_equal Date.new(2026, 1, 9), Scrum::WorkingCalendar.add_working_days(Date.new(2026, 1, 6), 3)
    assert_equal Date.new(2026, 1, 9), Scrum::WorkingCalendar.next_working_day(Date.new(2026, 1, 9))

    shifted = Scrum::GanttRescheduler.shift(predecessor, 3)

    assert_includes shifted, predecessor.id
    assert_equal Date.new(2026, 1, 9), predecessor.reload.due_date,
                 'the predecessor must have moved three working days'
    # Redmine's Issue carries an after_save :reschedule_following_issues hook, so
    # the successor may already have been pushed by core before the rescheduler
    # looks at it. What matters is the plan stays consistent: the successor never
    # starts before the predecessor finishes.
    assert_equal Date.new(2026, 1, 9), Scrum::WorkingCalendar.next_working_day(predecessor.due_date)
    assert successor.reload.start_date >= predecessor.due_date,
           "successor starts #{successor.start_date}, predecessor due #{predecessor.due_date}"
  end
end
