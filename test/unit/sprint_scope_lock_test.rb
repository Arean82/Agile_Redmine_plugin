# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# A locked sprint that has already started keeps its scope: only a sprint manager
# may move work in or out, spillover still works through the bypass, and a sprint
# that has not started stays open.
class SprintScopeLockTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @admin = User.find(1)
    @member = User.find(2)
    @issue = Issue.find(1)
    @issue.update_columns(:project_id => @project.id, :tracker_id => @project.trackers.first.id,
                          :status_id => 1, :sprint_id => nil)
    @previous_user = User.current
  end

  def teardown
    User.current = @previous_user
    Sprint.where(:project_id => @project.id, :name => ['Locked sprint', 'Future sprint']).destroy_all
    @issue.update_columns(:sprint_id => nil)
  end

  def make_sprint(name, start_date, locked)
    Sprint.create!(:name => name, :project => @project, :user => @admin,
                   :sprint_start_date => start_date, :sprint_end_date => start_date + 9,
                   :status => 'open', :scope_locked => locked)
  end

  def started_locked_sprint
    make_sprint('Locked sprint', Date.today - 2, true)
  end

  def test_a_member_cannot_move_work_into_a_started_locked_sprint
    sprint = started_locked_sprint
    User.current = @member

    @issue.reload.sprint_id = sprint.id

    refute @issue.save
    assert @issue.errors[:sprint_id].any?, 'expected the scope lock error on sprint_id'
    assert_equal I18n.t(:error_sprint_scope_locked), @issue.errors[:sprint_id].first
  end

  def test_a_member_cannot_move_work_out_of_a_started_locked_sprint
    sprint = started_locked_sprint
    @issue.update_columns(:sprint_id => sprint.id)
    User.current = @member

    @issue.reload.sprint_id = nil

    refute @issue.save
    assert_equal I18n.t(:error_sprint_scope_locked), @issue.errors[:sprint_id].first
  end

  def test_a_sprint_manager_may_change_the_scope
    sprint = started_locked_sprint
    User.current = @admin

    @issue.reload.sprint_id = sprint.id

    assert @issue.save, @issue.errors.full_messages.join(', ')
    assert_equal sprint.id, @issue.reload.sprint_id
  end

  def test_spillover_bypasses_the_lock
    sprint = started_locked_sprint
    @issue.update_columns(:sprint_id => sprint.id, :status_id => 1)
    User.current = @member

    Scrum::ScopeLock.unlocked do
      @issue.reload.sprint_id = nil
      assert @issue.save, @issue.errors.full_messages.join(', ')
    end
  end

  def test_a_sprint_that_has_not_started_stays_open
    sprint = make_sprint('Future sprint', Date.today + 5, true)
    User.current = @member

    refute sprint.scope_change_locked?
    @issue.reload.sprint_id = sprint.id
    assert @issue.save, @issue.errors.full_messages.join(', ')
  end

  def test_an_unlocked_started_sprint_stays_open
    sprint = make_sprint('Locked sprint', Date.today - 2, false)
    User.current = @member

    refute sprint.scope_change_locked?
    @issue.reload.sprint_id = sprint.id
    assert @issue.save, @issue.errors.full_messages.join(', ')
  end
end
