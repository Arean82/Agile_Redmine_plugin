# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Delivered progress: the method decides the weighting, a parent project is the
# size-weighted average of its children, and an empty project answers 0.
class ProjectProgressTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    Scrum::Setting.stubs(:story_points_custom_field_id).returns(nil)
    @project = Project.create!(:name => 'Progress project', :identifier => 'progress-project')
    @project.enable_module!(:scrum)
    @project.trackers << Tracker.find(1) unless @project.trackers.include?(Tracker.find(1))
    @project.reload
    @closed_status = IssueStatus.where(:is_closed => true).order(:position).first
    @open_status = IssueStatus.where(:is_closed => false).order(:position).first
  end

  def teardown
    Scrum::Setting.unstub(:story_points_custom_field_id)
    Issue.where(:project_id => @project.id).delete_all
    @project.destroy
  end

  def add_issue(status, attributes = {})
    issue = Issue.new({:project => @project, :tracker => Tracker.find(1), :author => User.find(1),
                       :subject => "Progress issue #{rand(100_000)}", :status => status,
                       :priority => IssuePriority.first}.merge(attributes))
    issue.save!
    issue
  end

  def test_the_project_list_offers_the_progress_column
    names = ProjectQuery.available_columns.map { |column| column.name.to_sym }

    assert_includes names, :agile_progress, 'the project list (and its CSV export) has no progress column'
  end

  def test_the_progress_column_value_is_a_percentage_for_agile_projects_only
    assert_equal "#{Scrum::ProjectProgress.for(@project)[:percentage]} %", @project.agile_progress

    plain = Project.create!(:name => 'No agile', :identifier => 'no-agile')
    assert_nil plain.agile_progress
  ensure
    plain.destroy if plain
  end

  def test_empty_project_answers_zero
    result = Scrum::ProjectProgress.for(@project)

    assert_equal 0.0, result[:percentage]
    assert_equal 0, result[:total]
  end

  def test_issue_count_uses_done_ratio
    add_issue(@closed_status)
    add_issue(@open_status, :done_ratio => 50)

    result = Scrum::ProjectProgress.for(@project, :method => 'issue_count')

    assert_equal 2, result[:total]
    assert_equal 1, result[:closed]
    assert_equal 75.0, result[:percentage]
  end

  def test_an_unknown_method_falls_back
    assert_includes Scrum::ProjectProgress::METHODS, Scrum::ProjectProgress.resolve_method('nonsense')
  end

  def test_breakdowns_are_grouped
    add_issue(@open_status)

    result = Scrum::ProjectProgress.for(@project, :method => 'issue_count')

    rows = result[:breakdowns][:by_tracker]
    assert rows.any?
    assert_equal(result[:total], rows.sum { |row| row[:total] })
  end

  def test_parent_project_is_a_size_weighted_rollup
    add_issue(@closed_status)
    child = Project.create!(:name => 'Progress child', :identifier => 'progress-child',
                            :parent_id => @project.id)
    child.enable_module!(:scrum)
    child.trackers << Tracker.find(1) unless child.trackers.include?(Tracker.find(1))
    child.reload
    3.times { add_issue_to(child, @open_status) }

    result = Scrum::ProjectProgress.for(@project, :method => 'issue_count')

    assert_equal 1, result[:children]
    assert result[:parent]
    assert_equal 25.0, result[:percentage]
  ensure
    Issue.where(:project_id => child.id).delete_all
    child.destroy
  end

  def add_issue_to(project, status)
    issue = Issue.new(:project => project, :tracker => Tracker.find(1), :author => User.find(1),
                      :subject => "Child issue #{rand(100_000)}", :status => status,
                      :priority => IssuePriority.first)
    issue.save!
    issue
  end
end
