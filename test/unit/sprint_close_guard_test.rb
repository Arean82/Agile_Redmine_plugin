# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# A sprint cannot be closed while unfinished work is still in it: the close is
# refused on the transition only, so spillover-then-close passes and a sprint
# closed before this rule existed can still be edited.
class SprintCloseGuardTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @admin = User.find(1)
    @issue = Issue.find(1)
    @closed_status = IssueStatus.where(:is_closed => true).first
    @issue.update_columns(:project_id => @project.id, :tracker_id => @project.trackers.first.id,
                          :status_id => 1, :sprint_id => nil, :closed_on => nil)
  end

  def teardown
    Sprint.where(:project_id => @project.id, :name => ['Guard sprint', 'Guard closed sprint']).destroy_all
    @issue.update_columns(:sprint_id => nil)
  end

  def make_sprint(name = 'Guard sprint')
    Sprint.create!(:name => name, :project => @project, :user => @admin,
                   :sprint_start_date => Date.today - 9, :sprint_end_date => Date.today,
                   :status => 'open')
  end

  def test_closing_a_sprint_with_an_open_issue_is_refused
    sprint = make_sprint
    @issue.update_columns(:sprint_id => sprint.id)

    sprint.status = 'closed'

    refute sprint.save, 'the sprint closed with an open issue in it'
    assert_equal I18n.t(:error_sprint_close_open_issues, :count => 1), sprint.errors[:status].first
    assert_equal 'open', sprint.reload.status
  end

  def test_closing_a_sprint_whose_issues_are_closed_passes
    sprint = make_sprint
    @issue.update_columns(:sprint_id => sprint.id, :status_id => @closed_status.id, :closed_on => Time.current)

    sprint.status = 'closed'

    assert sprint.save, sprint.errors.full_messages.join(', ')
    assert_equal 'closed', sprint.reload.status
  end

  def test_a_sprint_without_issues_closes
    sprint = make_sprint

    sprint.status = 'closed'

    assert sprint.save
  end

  # The guard is on the transition: a sprint that is already closed can still be
  # edited even if a later change put an open issue back into it.
  def test_a_closed_sprint_can_still_be_edited_with_open_issues
    sprint = make_sprint('Guard closed sprint')
    sprint.update_columns(:status => 'closed')
    @issue.update_columns(:sprint_id => sprint.id)

    sprint.reload.name = 'Guard closed sprint'

    assert sprint.save, sprint.errors.full_messages.join(', ')
  end
end
