# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Only the newest build results are kept per issue, and only known states are
# accepted, so a misconfigured pipeline cannot flood the table.
class AgileCiStatusTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :issues, :issue_statuses, :trackers

  def setup
    @issue = Issue.find(1)
    AgileCiStatus.where(:issue_id => @issue.id).delete_all
  end

  def test_records_a_state_and_returns_the_latest
    AgileCiStatus.record!(@issue.id, 'running', 'abc123')
    AgileCiStatus.record!(@issue.id, 'failed', 'abc123')

    assert_equal 'failed', AgileCiStatus.latest_for(@issue.id).state
  end

  def test_unknown_state_is_rejected
    assert_nil AgileCiStatus.record!(@issue.id, 'exploded')
    assert_nil AgileCiStatus.latest_for(@issue.id)
  end

  def test_only_the_newest_rows_are_kept
    (AgileCiStatus::KEEP_PER_ISSUE + 5).times do |index|
      AgileCiStatus.record!(@issue.id, 'passed', "ref-#{index}", nil, Time.current - (100 - index).minutes)
    end

    assert_equal AgileCiStatus::KEEP_PER_ISSUE, AgileCiStatus.where(:issue_id => @issue.id).count
  end

  def test_deleting_an_issue_removes_its_build_states
    issue = Issue.create!(:project_id => 1, :author_id => 1, :tracker_id => 1,
                          :status_id => 1, :subject => 'CI cleanup item')
    AgileCiStatus.record!(issue.id, 'passed')

    issue.destroy!

    assert_equal 0, AgileCiStatus.where(:issue_id => issue.id).count
  end

  def test_issue_ids_are_independent
    other = Issue.find(2)
    AgileCiStatus.where(:issue_id => other.id).delete_all
    AgileCiStatus.record!(@issue.id, 'passed')
    AgileCiStatus.record!(other.id, 'failed')

    assert_equal 'passed', AgileCiStatus.latest_for(@issue.id).state
    assert_equal 'failed', AgileCiStatus.latest_for(other.id).state
  end
end
