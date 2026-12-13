# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class ScrumCapacityAndPokerTest < ActiveSupport::TestCase
  fixtures :projects, :users, :issues, :sprints

  def test_capacity_summary_structure
    sprint = Sprint.where(:is_product_backlog => false).first
    summary = sprint.capacity_summary
    assert_includes summary.keys, :capacity_hours
    assert_includes summary.keys, :committed_hours
    assert_includes summary.keys, :utilization_pct
    assert_includes summary.keys, :overloaded
  end

  def test_poker_vote_validation
    vote = ScrumPokerVote.new
    assert_not vote.valid?
    assert_includes vote.errors[:issue_id], "can't be blank"
    assert_includes vote.errors[:user_id], "can't be blank"
    assert_includes vote.errors[:story_points], "can't be blank"
  end
end
