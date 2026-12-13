require File.expand_path('../../test_helper', __FILE__)

class ScrumCapacityAndPokerTest < ActiveSupport::TestCase
  fixtures :projects, :users, :issues, :sprints, :sprint_efforts

  def test_capacity_summary_structure
    sprint = Sprint.where(:is_product_backlog => false).first
    summary = sprint.capacity_summary
    assert_includes summary.keys, :capacity_hours
    assert_includes summary.keys, :committed_hours
    assert_includes summary.keys, :utilization_pct
    assert_includes summary.keys, :overloaded
  end

  def test_capacity_summary_uses_declared_effort
    sprint = Sprint.where(:is_product_backlog => false).first
    declared = sprint.efforts.sum(:effort).to_f
    assert_equal declared.round(2), sprint.capacity_summary[:capacity_hours]
  end

  def test_capacity_by_member_returns_rows
    sprint = Sprint.where(:is_product_backlog => false).first
    rows = sprint.capacity_by_member
    assert_kind_of Array, rows
    rows.each do |row|
      assert row.key?(:capacity_hours)
      assert row.key?(:committed_hours)
      assert row.key?(:overloaded)
    end
  end

  # The blank-validation wording differs between Rails versions ("can't" vs
  # "cannot"), so assert the error is present rather than match the string.
  def test_poker_vote_validation
    vote = ScrumPokerVote.new
    assert_not vote.valid?
    assert vote.errors[:issue_id].any?, 'issue_id should carry a blank error'
    assert vote.errors[:user_id].any?, 'user_id should carry a blank error'
    assert vote.errors[:story_points].any?, 'story_points should carry a blank error'
  end
end
