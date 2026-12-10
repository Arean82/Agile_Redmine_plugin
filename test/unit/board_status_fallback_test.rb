# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# The shipped defaults for the board status lists are empty. `where(id: [])`
# returned nothing, so a fresh install rendered a board with zero columns.
class BoardStatusFallbackTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def teardown
    Scrum::Setting.unstub(:task_status_ids)
    Scrum::Setting.unstub(:pbi_status_ids)
  end

  def test_an_empty_task_status_list_falls_back_to_the_open_statuses
    Scrum::Setting.stubs(:task_status_ids).returns([])
    statuses = IssueStatus.task_statuses
    assert statuses.any?, 'the board must not render zero columns on a fresh install'
    refute statuses.any?(&:is_closed?), 'closed statuses are not board columns'
  end

  def test_an_empty_pbi_status_list_falls_back_to_the_open_statuses
    Scrum::Setting.stubs(:pbi_status_ids).returns([])
    assert IssueStatus.pbi_statuses.any?
  end

  def test_a_configured_list_is_used_unchanged
    Scrum::Setting.stubs(:task_status_ids).returns([2])
    assert_equal [2], IssueStatus.task_statuses.map(&:id)
  end

  def test_a_configured_list_is_not_widened_by_the_fallback
    Scrum::Setting.stubs(:task_status_ids).returns([2])
    assert_equal 1, IssueStatus.task_statuses.count
  end

  def test_the_configured_flag_reports_both_lists
    Scrum::Setting.stubs(:task_status_ids).returns([])
    Scrum::Setting.stubs(:pbi_status_ids).returns([1])
    refute IssueStatus.status_list_configured?
  end

end
