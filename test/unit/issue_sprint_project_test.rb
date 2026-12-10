# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# An issue may only join a sprint of its own project, or of a parent project
# that shares the sprint. Without this an issue could be attached to another
# project's sprint by posting sprint_id.
class IssueSprintProjectTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    @sprint = sprints(:scrum_sprint_open)
    @other_project = projects(:projects_002)
    EnabledModule.create!(:project_id => @other_project.id, :name => 'scrum')
    @other_project.reload
  end

  def new_issue(project, sprint)
    Issue.new(:project => project, :tracker => project.trackers.first,
              :subject => 'Sprint membership', :author => users(:users_001),
              :status => IssueStatus.first, :sprint => sprint)
  end

  def test_an_issue_joins_a_sprint_of_its_own_project
    issue = new_issue(@project, @sprint)
    assert issue.valid?, issue.errors.full_messages.join(', ')
  end

  def test_an_issue_cannot_join_another_projects_sprint
    issue = new_issue(@other_project, @sprint)
    refute issue.valid?
    assert issue.errors[:sprint_id].any?, 'sprint_id must carry the error'
  end

  def test_a_shared_sprint_is_allowed_for_a_child_project
    @sprint.update_column(:shared, true)
    child = Project.create!(:name => 'Child', :identifier => 'child-project',
                            :parent_id => @project.id)
    EnabledModule.create!(:project_id => child.id, :name => 'scrum')
    child.reload
    issue = new_issue(child, @sprint.reload)
    assert issue.valid?, issue.errors.full_messages.join(', ')
  end

  def test_an_unshared_sprint_is_refused_for_a_child_project
    child = Project.create!(:name => 'Child two', :identifier => 'child-project-two',
                            :parent_id => @project.id)
    EnabledModule.create!(:project_id => child.id, :name => 'scrum')
    child.reload
    issue = new_issue(child, @sprint.reload)
    refute issue.valid?
  end

  def test_an_issue_without_a_sprint_is_untouched
    issue = new_issue(@other_project, nil)
    assert issue.valid?, issue.errors.full_messages.join(', ')
  end

end
