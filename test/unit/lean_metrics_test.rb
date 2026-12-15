# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Lean flow analysis: flow efficiency, wait time, WIP age, rework and the value
# stream, all measured from real status changes, not from estimates.
class LeanMetricsTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enumerations, :enabled_modules

  # Statuses used: 1 working, 2 waiting (queue), 3 working (closed).
  ORDER = [1, 2, 3].freeze
  WAITING = [2].freeze
  FROM = Date.new(2026, 1, 1)
  TO = Date.new(2026, 1, 10)

  def setup
    @created_ids = []
  end

  def teardown
    Issue.where(:id => @created_ids).destroy_all
  end

  # The journals are written directly: saving an issue twice in a row merges
  # both status details into one journal, which would hide the timing.
  def build_issue(subject, transitions: [], closed_on: nil)
    issue = Issue.create!(:project_id => 1, :author_id => 1, :tracker_id => 1,
                          :status_id => 1, :subject => subject)
    previous = 1
    transitions.each do |time, to|
      journal = Journal.create!(:journalized_id => issue.id, :journalized_type => 'Issue',
                                :user_id => 1, :notes => '', :created_on => time, :updated_on => time)
      JournalDetail.create!(:journal_id => journal.id, :property => 'attr', :prop_key => 'status_id',
                            :old_value => previous.to_s, :value => to.to_s)
      previous = to
    end
    Issue.where(:id => issue.id).update_all(:created_on => Time.zone.parse('2026-01-01 00:00'),
                                            :closed_on => closed_on, :status_id => previous)
    @created_ids << issue.id
    issue.reload
  end

  def metrics(issues)
    Scrum::LeanMetrics.new(issues, FROM, TO, :order => ORDER, :waiting_status_ids => WAITING)
  end

  def test_flow_efficiency_is_active_work_over_lead_time
    issue = build_issue('Flow efficiency item',
                        :transitions => [[Time.zone.parse('2026-01-03 00:00'), 2],
                                         [Time.zone.parse('2026-01-05 00:00'), 3]],
                        :closed_on => Time.zone.parse('2026-01-06 00:00'))

    efficiency = metrics([issue]).flow_efficiency

    # created 01-01, working until 01-03 (2 days), waiting 01-03..01-05 (2),
    # working 01-05..01-06 (1) => active 3 of lead 5
    assert_equal 5.0, efficiency[:lead_days]
    assert_equal 3.0, efficiency[:active_days]
    assert_equal 2.0, efficiency[:wait_days]
    assert_equal 60.0, efficiency[:ratio]
  end

  def test_wait_time_reports_the_queue_share_and_the_status
    issue = build_issue('Wait time item',
                        :transitions => [[Time.zone.parse('2026-01-03 00:00'), 2],
                                         [Time.zone.parse('2026-01-05 00:00'), 3]],
                        :closed_on => Time.zone.parse('2026-01-06 00:00'))

    wait = metrics([issue]).wait_time

    assert_equal 2.0, wait[:total_days]
    assert_equal 40.0, wait[:share_pct]
    assert_equal [{:status_id => 2, :days => 2.0}], wait[:by_status]
  end

  def test_rework_counts_backward_stage_moves
    issue = build_issue('Rework item',
                        :transitions => [[Time.zone.parse('2026-01-02 00:00'), 2],
                                         [Time.zone.parse('2026-01-03 00:00'), 1],
                                         [Time.zone.parse('2026-01-04 00:00'), 3]],
                        :closed_on => Time.zone.parse('2026-01-05 00:00'))

    rework = metrics([issue]).rework

    assert_equal 3, rework[:transitions]
    assert_equal 1, rework[:backward]
    assert_equal 1, rework[:items_reworked]
    assert_equal 33.3, rework[:rate_pct]
  end

  def test_value_stream_lists_each_stage_with_its_dwell_time
    issue = build_issue('Value stream item',
                        :transitions => [[Time.zone.parse('2026-01-03 00:00'), 2],
                                         [Time.zone.parse('2026-01-05 00:00'), 3]],
                        :closed_on => Time.zone.parse('2026-01-06 00:00'))

    stages = metrics([issue]).value_stream[:stages]

    assert_equal [1, 2, 3], (stages.map { |stage| stage[:status_id] })
    assert_equal [false, true, false], (stages.map { |stage| stage[:waiting] })
    assert_equal 2.0, stages[0][:avg_dwell_days]
    assert_equal 2.0, stages[1][:avg_dwell_days]
    assert_equal 1.0, stages[2][:avg_dwell_days]
    assert_equal 40.0, stages[0][:share_pct]
  end

  def test_wip_age_measures_an_open_issue_since_its_last_change
    issue = build_issue('Open WIP item')
    Issue.where(:id => issue.id).update_all(:created_on => Time.zone.now - 4.days)

    age = metrics([issue.reload]).wip_age

    assert_equal 1, age[:count]
    assert_in_delta 4.0, age[:avg_days], 0.2
    assert_equal 1, age[:oldest].size
  end

  def test_days_in_status_reads_the_last_status_change_in_one_query
    issue = build_issue('Age item', :transitions => [[Time.zone.now - 2.days, 2]])
    Issue.where(:id => issue.id).update_all(:created_on => Time.zone.now - 9.days)

    assert_in_delta 2.0, issue.reload.days_in_status, 0.2
  end

  def test_days_in_status_falls_back_to_creation_without_a_move
    issue = build_issue('Never moved')
    Issue.where(:id => issue.id).update_all(:created_on => Time.zone.now - 3.days)

    assert_in_delta 3.0, issue.reload.days_in_status, 0.2
  end

  def test_wip_age_oldest_carries_the_subject_for_the_view
    issue = build_issue('Oldest open item')
    Issue.where(:id => issue.id).update_all(:created_on => Time.zone.now - 4.days)

    oldest = metrics([issue.reload]).wip_age[:oldest]

    assert_equal 'Oldest open item', oldest.first[:subject]
  end

  def test_without_a_classification_flow_efficiency_uses_cycle_over_lead
    issue = build_issue('Cycle fallback item',
                        :transitions => [[Time.zone.parse('2026-01-03 00:00'), 3]],
                        :closed_on => Time.zone.parse('2026-01-06 00:00'))
    computed = Scrum::LeanMetrics.new([issue], FROM, TO, :order => ORDER, :waiting_status_ids => [])
    efficiency = computed.flow_efficiency

    assert_equal 0.0, efficiency[:wait_days]
    # cycle = 01-03..01-06 = 3 days of a 5 day lead
    assert_equal 60.0, efficiency[:ratio]
  end
end
