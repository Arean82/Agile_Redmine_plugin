# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# A project can run several Kanban boards, each with its own columns. A board
# without columns falls back to the task statuses so it is usable immediately,
# and a column falls back to the plugin-wide WIP limit and policy.
class ScrumBoardTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :issue_statuses,
           :enabled_modules, :trackers

  def setup
    @project = Project.find(1)
    @project.enable_module!(:kanban)
    @project.reload
  end

  def test_board_name_is_unique_per_project_only
    ScrumBoard.create!(:project => @project, :name => 'Team A')
    other_project = Project.find(2)
    other_project.enable_module!(:kanban)

    assert_not ScrumBoard.new(:project => @project, :name => 'Team A').valid?
    assert ScrumBoard.new(:project => other_project, :name => 'Team A').valid?
  end

  def test_board_requires_a_name
    assert_not ScrumBoard.new(:project => @project, :name => '').valid?
  end

  def test_board_without_columns_falls_back_to_task_statuses
    board = ScrumBoard.create!(:project => @project, :name => 'Fallback')

    assert_equal IssueStatus.task_statuses.map(&:id), board.ordered_columns.map(&:status_id)
  end

  def test_columns_are_ordered_and_unique_per_board
    board = ScrumBoard.create!(:project => @project, :name => 'Ordered')
    first = ScrumBoardColumn.create!(:scrum_board => board, :status_id => 1, :position => 2)
    second = ScrumBoardColumn.create!(:scrum_board => board, :status_id => 2, :position => 1)

    assert_equal [second.id, first.id], board.reload.columns.map(&:id)
    assert_not ScrumBoardColumn.new(:scrum_board => board, :status_id => 1).valid?
  end

  def test_column_wip_limit_falls_back_to_the_plugin_setting
    board = ScrumBoard.create!(:project => @project, :name => 'Limits')
    column = ScrumBoardColumn.create!(:scrum_board => board, :status_id => 1)
    Scrum::Setting.stubs(:wip_limit_for).returns(6)

    assert_equal 6, column.wip_limit_or_default

    column.wip_limit = 3
    assert_equal 3, column.wip_limit_or_default
  end

  def test_column_policy_falls_back_to_the_plugin_setting
    board = ScrumBoard.create!(:project => @project, :name => 'Policies')
    column = ScrumBoardColumn.create!(:scrum_board => board, :status_id => 1)
    Scrum::Setting.stubs(:column_policy_for).returns('Finish first')

    assert_equal 'Finish first', column.policy_or_default

    column.policy = 'Own rule'
    assert_equal 'Own rule', column.policy_or_default
  end

  def test_column_rejects_a_non_positive_wip_limit
    board = ScrumBoard.create!(:project => @project, :name => 'Bad limit')
    column = ScrumBoardColumn.new(:scrum_board => board, :status_id => 1, :wip_limit => 0)

    assert_not column.valid?
  end

  def test_deleting_a_board_removes_its_columns
    board = ScrumBoard.create!(:project => @project, :name => 'Doomed')
    ScrumBoardColumn.create!(:scrum_board => board, :status_id => 1)

    board.destroy

    assert_equal 0, ScrumBoardColumn.where(:scrum_board_id => board.id).count
  end
end
