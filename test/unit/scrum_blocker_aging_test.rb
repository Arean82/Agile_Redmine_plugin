# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class ScrumBlockerAgingTest < ActiveSupport::TestCase
  fixtures :projects, :users, :issues, :trackers, :issue_statuses

  def test_blocked_days_returns_zero_when_not_blocked
    issue = Issue.first
    assert_equal 0, issue.blocked_days
  end
end
