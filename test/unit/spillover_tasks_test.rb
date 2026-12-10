# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# Spillover used to move the PBIs and leave their open tasks in the sprint that
# was just closed.
class SpilloverTasksTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  PBI_TRACKER = 1
  TASK_TRACKER = 2

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    @sprint = sprints(:scrum_sprint_open)
    @backlog = sprints(:scrum_product_backlog)
    @user = users(:users_001)
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([PBI_TRACKER])
    Scrum::Setting.stubs(:pbi_status_ids).returns([1, 2, 3])
    Scrum::Setting.stubs(:task_tracker_ids).returns([TASK_TRACKER])
    Scrum::Setting.stubs(:task_status_ids).returns([1, 2])
    Scrum::Setting.stubs(:spillover_mode).returns('manual')
    Scrum::Setting.stubs(:spillover_target).returns('next_sprint')
  end

  def pbi(subject = 'Open PBI')
    Issue.create!(:project => @project, :tracker_id => PBI_TRACKER, :status_id => 1,
                  :author => @user, :subject => subject, :sprint => @sprint)
  end

  def task(parent, status_id = 1, subject = 'Open task')
    Issue.create!(:project => @project, :tracker_id => TASK_TRACKER, :status_id => status_id,
                  :author => @user, :subject => subject, :sprint => @sprint,
                  :parent_issue_id => parent.id)
  end

  def test_an_open_task_follows_its_pbi
    parent = pbi
    child = task(parent)
    result = @sprint.spillover_incomplete_issues(@user)
    assert result[:success], result[:message]
    assert_equal @backlog.id, parent.reload.sprint_id
    assert_equal @backlog.id, child.reload.sprint_id
    assert_equal 1, result[:moved_tasks_count]
  end

  def test_a_closed_task_stays_behind
    parent = pbi
    closed_status = IssueStatus.where(:is_closed => true).first
    closed = task(parent, closed_status.id, 'Closed task')
    @sprint.spillover_incomplete_issues(@user)
    assert_equal @sprint.id, closed.reload.sprint_id
  end

  def test_the_message_reports_both_counts
    parent = pbi
    task(parent)
    result = @sprint.spillover_incomplete_issues(@user)
    assert_equal 1, result[:moved_count]
    assert_equal 1, result[:moved_tasks_count]
    assert_includes result[:message], '1'
  end

end
