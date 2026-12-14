# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class ScrumPluginTest < ActiveSupport::TestCase
  def test_plugin_registered
    plugin = Redmine::Plugin.find(:Agile_Redmine_plugin)
    assert_not_nil plugin
    assert_equal 'Arean Narrayan', plugin.author
  end

  def test_tracker_task_trackers_accepts_optional_project
    assert_nothing_raised do
      Tracker.task_trackers
      Tracker.task_trackers(nil)
    end
  end

  def test_sprint_model_validations_and_spillover_method
    sprint = Sprint.new
    assert_respond_to sprint, :spillover_incomplete_issues
    assert_respond_to sprint, :next_sprint
    assert_respond_to sprint, :sps_by_pbi_creation_date
  end

  def test_issue_query_patch_no_recursion
    query = IssueQuery.new(:name => 'Test')
    assert_nothing_raised do
      query.available_filters
    end
  end
end
