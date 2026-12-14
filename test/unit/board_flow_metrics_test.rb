# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Board flow metrics are pure: they take issues and a range, so a board without
# sprints still gets throughput, WIP and cycle time with its percentiles.
class BoardFlowMetricsTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enumerations, :enabled_modules

  Stub = Struct.new(:id, :created_on, :closed_on)

  def issue(id, created, closed = nil)
    Stub.new(id, Time.zone.parse(created), closed && Time.zone.parse(closed))
  end

  def metrics(issues, from = '2026-01-05', to = '2026-01-09')
    Scrum::BoardFlowMetrics.new(issues, Date.parse(from), Date.parse(to))
  end

  def test_throughput_counts_closed_items_per_day
    subject = metrics([issue(1, '2026-01-05 09:00', '2026-01-06 17:00'),
                       issue(2, '2026-01-05 09:00', '2026-01-06 18:00'),
                       issue(3, '2026-01-07 09:00')])

    counts = subject.throughput.to_h { |entry| [entry[:date], entry[:count]] }

    assert_equal 2, counts[Date.new(2026, 1, 6)]
    assert_equal 0, counts[Date.new(2026, 1, 7)]
  end

  def test_wip_counts_items_open_at_the_end_of_each_day
    subject = metrics([issue(1, '2026-01-05 09:00', '2026-01-07 17:00'),
                       issue(2, '2026-01-06 09:00')])

    counts = subject.wip.to_h { |entry| [entry[:date], entry[:count]] }

    assert_equal 1, counts[Date.new(2026, 1, 5)]
    assert_equal 2, counts[Date.new(2026, 1, 6)]
    assert_equal 1, counts[Date.new(2026, 1, 7)]
  end

  def test_cycle_time_reports_mean_and_percentiles
    subject = metrics([issue(1, '2026-01-05 09:00', '2026-01-06 09:00'),
                       issue(2, '2026-01-05 09:00', '2026-01-07 09:00'),
                       issue(3, '2026-01-05 09:00', '2026-01-10 09:00')],
                      '2026-01-05', '2026-01-12')

    cycle = subject.cycle_time

    assert_equal [1.0, 2.0, 5.0], (cycle[:items].map { |item| item[:cycle_days] })
    assert_equal 2.7, cycle[:mean]
    assert_equal 2.0, cycle[:p50]
    assert_equal 5.0, cycle[:p85]
  end

  def test_cumulative_flow_counts_statuses_per_day_from_journal_history
    issue = Issue.create!(:project_id => 1, :author_id => 1, :tracker_id => 1,
                          :status_id => 1, :subject => 'Flow CFD issue')
    issue.reload
    issue.init_journal(User.find(1))
    issue.status_id = 2
    issue.save!
    journal = issue.journals.reorder(:id).last
    Journal.where(:id => journal.id).update_all(:created_on => Time.zone.parse('2026-01-07 12:00'))

    flow = Scrum::BoardFlowMetrics.new(Issue.where(:id => issue.id), Date.new(2026, 1, 5), Date.new(2026, 1, 8))
    cfd = flow.cumulative_flow([1])

    by_day = cfd[:days].to_h { |entry| [entry[:date], entry[:counts]] }
    assert_equal 1, by_day[Date.new(2026, 1, 5)][1]
    assert_equal 0, by_day[Date.new(2026, 1, 5)][2]
    assert_equal 0, by_day[Date.new(2026, 1, 7)][1]
    assert_equal 1, by_day[Date.new(2026, 1, 7)][2]
    assert_includes cfd[:status_ids], 2
  ensure
    Issue.where(:id => issue&.id).destroy_all
  end

  def test_metrics_are_zero_without_closed_items
    cycle = metrics([issue(1, '2026-01-05 09:00')]).cycle_time

    assert_equal [], cycle[:items]
    assert_equal 0.0, cycle[:mean]
  end
end
