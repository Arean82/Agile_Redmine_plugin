# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# Exercises Sprint against real database rows instead of unsaved objects.
class SprintFixturesTest < ActiveSupport::TestCase
  fixtures :projects, :users, :issues, :trackers, :issue_statuses,
           :enumerations, :enabled_modules,
           :sprints, :sprint_efforts, :pending_efforts

  def setup
    @sprint = sprints(:scrum_sprint_open)
    @project = projects(:projects_001)
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([1])
    Scrum::Setting.stubs(:pbi_status_ids).returns([1, 2, 3])
    Scrum::Setting.stubs(:task_tracker_ids).returns([2])
    Scrum::Setting.stubs(:task_status_ids).returns([1, 2])
  end

  def test_fixtures_are_loaded
    assert_equal 'Fixture Sprint', @sprint.name
    assert_equal @project.id, @sprint.project_id
    assert_nil sprints(:scrum_product_backlog).sprint_start_date
  end

  def test_product_backlog_flag_is_honoured
    assert @sprint.open?
    assert @sprint.is_product_backlog == false
    assert sprints(:scrum_product_backlog).is_product_backlog?
  end

  def test_capacity_effort_is_summed_from_the_efforts_table
    assert_equal 8.0, @sprint.efforts.sum(:effort).to_f
  end

  def test_pending_effort_series_uses_the_sprint_working_days
    series = @sprint.pending_effort_series
    assert series[:points].any?
    series[:points].each do |point|
      assert_kind_of Date, point[:date]
      assert point[:date] >= @sprint.sprint_start_date
      assert point[:date] <= @sprint.sprint_end_date
    end
  end

  def test_pending_effort_series_is_empty_without_dates
    assert_equal [], sprints(:scrum_product_backlog).pending_effort_series[:points]
  end

  def test_estimated_effort_series_follows_recorded_capacity
    days = @sprint.estimated_effort_series
    assert days.any?
    assert_equal 8.0, days.first[:effort]
  end
end
