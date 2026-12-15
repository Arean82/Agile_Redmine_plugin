# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Scope burndown carries the remaining scope from sprint to sprint and estimates
# how many sprints are left at the average done.
class ScopeBurndownTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    Sprint.where(:project_id => @project.id).destroy_all
  end

  def teardown
    Sprint.where(:project_id => @project.id).destroy_all
  end

  FakeSprint = Struct.new(:id, :name, :sprint_start_date, :story_points_value, :closed_points_value) do
    def story_points
      story_points_value
    end

    def closed_story_points
      closed_points_value
    end
  end

  FakeProject = Struct.new(:sprints)

  def fake_project(*sprints)
    FakeProject.new(sprints)
  end

  def test_an_empty_project_has_no_estimate
    result = Scrum::ScopeBurndown.for_project(fake_project)

    assert_equal [], result[:rows]
    assert_nil result[:estimated_sprints_left]
  end

  def test_carries_the_remaining_scope_between_sprints
    first = FakeSprint.new(1, 'SB one', Date.today - 28, 10.0, 6.0)
    second = FakeSprint.new(2, 'SB two', Date.today - 14, 9.0, 5.0)

    result = Scrum::ScopeBurndown.for_project(fake_project(first, second))

    rows = result[:rows]
    assert_equal 2, rows.size
    assert_equal 0.0, rows[0][:start]
    assert_equal 4.0, rows[0][:remaining]
    assert_equal 4.0, rows[1][:start]
    assert_equal 5.0, rows[1][:added]
    assert_equal 4.0, result[:remaining_scope]
    assert_equal 5.5, result[:avg_done]
    assert_equal 1, result[:estimated_sprints_left]
  end

  def test_a_project_that_finished_nothing_has_no_estimate
    only = FakeSprint.new(1, 'SB idle', Date.today - 14, 5.0, 0.0)

    result = Scrum::ScopeBurndown.for_project(fake_project(only))

    assert_equal 5.0, result[:remaining_scope]
    assert_nil result[:estimated_sprints_left]
  end
end
