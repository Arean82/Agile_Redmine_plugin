# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The release burndown of a version: points still open day by day, the ideal line
# to the due date, and the issue-count unit.
class VersionBurndownTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations, :versions

  def setup
    @project = Project.create!(:name => 'Burndown project', :identifier => 'burndown-project')
    @project.enable_module!(:scrum)
    @tracker = Tracker.first
    @project.trackers << @tracker unless @project.trackers.include?(@tracker)
    @project.reload
    @version = Version.create!(:project => @project, :name => 'Burndown release')
    @closed = IssueStatus.where(:is_closed => true).first
    @open = IssueStatus.where(:is_closed => false).first
    @previous = Setting.plugin_Agile_Redmine_plugin
    @field = IssueCustomField.create!(:name => 'Burndown points', :field_format => 'int',
                                      :is_for_all => true, :tracker_ids => [@tracker.id])
    Setting.plugin_Agile_Redmine_plugin = (@previous || {}).merge(
      'story_points_custom_field_id' => @field.id.to_s,
      'pbi_tracker_ids' => [@tracker.id.to_s])
    @issues = []
  end

  def teardown
    Setting.plugin_Agile_Redmine_plugin = @previous
    Issue.where(:id => @issues).delete_all
    @version.destroy
    @field.destroy
    @project.destroy
  end

  def add_issue(closed_on, points = nil)
    issue = Issue.new(:project => @project, :tracker => @tracker, :subject => 'Burndown issue',
                      :author => User.find(1), :fixed_version_id => @version.id)
    issue.status = closed_on ? @closed : @open
    issue.closed_on = closed_on
    issue.custom_field_values = {@field.id => points} if points
    issue.save!(:validate => false)
    Issue.find(issue.id).update_columns(:closed_on => closed_on) if closed_on
    @issues << issue.id
    Issue.find(issue.id)
  end

  def test_remaining_drops_on_the_close_date
    add_issue(Time.zone.local(2026, 4, 8, 12), 3)
    add_issue(nil, 5)

    series = Scrum::VersionBurndown.series(@version, :from => Date.new(2026, 4, 6), :to => Date.new(2026, 4, 10))

    assert_equal 8.0, series[:total]
    assert_equal [8.0, 8.0, 5.0, 5.0, 5.0], series[:remaining]
    assert_equal 1, series[:closed]
  end

  def test_ideal_line_runs_from_the_total_to_zero
    add_issue(nil, 4)

    series = Scrum::VersionBurndown.series(@version, :from => Date.new(2026, 4, 6), :to => Date.new(2026, 4, 10))

    assert_equal 4.0, series[:ideal].first
    assert_equal 0.0, series[:ideal].last
    assert_equal 5, series[:days].size
  end

  def test_issue_count_unit
    add_issue(Time.zone.local(2026, 4, 7, 12), 3)
    add_issue(nil, 8)

    series = Scrum::VersionBurndown.series(@version, :from => Date.new(2026, 4, 6), :to => Date.new(2026, 4, 8),
                                                  :unit => 'issues')

    assert_equal 'issues', series[:unit]
    assert_equal 2.0, series[:total]
    assert_equal [2.0, 1.0, 1.0], series[:remaining]
  end

  def test_the_version_page_hook_is_registered
    assert_includes Scrum::ViewHooks.instance_methods, :view_versions_show_bottom
  end

  def test_a_version_without_issues_answers_zero
    series = Scrum::VersionBurndown.series(@version, :from => Date.new(2026, 4, 6), :to => Date.new(2026, 4, 8))

    assert_equal 0.0, series[:total]
    assert_equal [0.0, 0.0, 0.0], series[:remaining]
  end
end
