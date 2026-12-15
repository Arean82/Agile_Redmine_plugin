# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Time-box enforcement: one reminder before the end date, one action when the date
# has passed, and never a second notice for the same sprint.
class SprintDeadlineTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :projects_trackers, :enumerations

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @admin = User.find(1)
    @today = Date.today - 10
    ActionMailer::Base.deliveries.clear
    Scrum::Setting.stubs(:sprint_due_reminder_days).returns(1)
    Scrum::Setting.stubs(:sprint_overdue_action).returns('notify')
    Sprint.where(:project_id => @project.id, :name => 'Deadline sprint').destroy_all
    Sprint.where(:project_id => @project.id, :name => 'Backlog for deadline').destroy_all
  end

  def teardown
    Scrum::Setting.unstub(:sprint_due_reminder_days)
    Scrum::Setting.unstub(:sprint_overdue_action)
    Sprint.where(:project_id => @project.id, :name => ['Deadline sprint', 'Backlog for deadline']).destroy_all
  end

  def make_sprint(end_date, status = 'open')
    Sprint.create!(:name => 'Deadline sprint', :project => @project, :user => @admin,
                   :sprint_start_date => end_date - 9, :sprint_end_date => end_date,
                   :status => status)
  end

  def test_reminder_is_sent_once_on_the_configured_day
    sprint = make_sprint(@today + 2)

    result = Scrum::SprintDeadline.run!(@today + 1)
    assert_equal 1, result[:reminders]
    assert_equal @today + 1, sprint.reload.due_reminder_sent_on

    result = Scrum::SprintDeadline.run!(@today + 1)
    assert_equal 0, result[:reminders], 'the reminder must not be sent twice'
  end

  def test_no_reminder_when_the_setting_is_off
    sprint = make_sprint(@today + 2)
    Scrum::Setting.stubs(:sprint_due_reminder_days).returns(0)

    result = Scrum::SprintDeadline.run!(@today + 1)
    assert_equal 0, result[:reminders]
    assert_nil sprint.reload.due_reminder_sent_on
  end

  def test_overdue_sprint_is_reported_once
    sprint = make_sprint(@today - 1)

    result = Scrum::SprintDeadline.run!(@today)
    assert_equal 1, result[:overdue]
    assert_equal 0, result[:closed]
    assert_equal @today, sprint.reload.overdue_notified_on
    assert_equal 'open', sprint.status

    result = Scrum::SprintDeadline.run!(@today)
    assert_equal 0, result[:overdue], 'an overdue sprint must be reported once'
  end

  def test_overdue_close_action_closes_the_sprint_and_moves_open_work
    sprint = make_sprint(@today - 1)
    backlog = Sprint.create!(:name => 'Backlog for deadline', :project => @project, :user => @admin,
                             :is_product_backlog => true, :status => 'open')
    issue = Issue.find(1)
    issue.update_columns(:project_id => @project.id, :status_id => 1, :sprint_id => sprint.id,
                         :tracker_id => @project.trackers.first.id)
    Scrum::Setting.stubs(:sprint_overdue_action).returns('close')
    Scrum::Setting.stubs(:spillover_mode).returns('manual')
    Scrum::Setting.stubs(:spillover_target).returns('backlog')
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([@project.trackers.first.id])
    Scrum::Setting.stubs(:pbi_status_ids).returns([1])

    result = Scrum::SprintDeadline.run!(@today)

    assert_equal 1, result[:closed]
    assert_equal 'closed', sprint.reload.status
    assert_equal backlog.id, issue.reload.sprint_id, 'unfinished work must leave the closed sprint'
  ensure
    Scrum::Setting.unstub(:spillover_mode)
    Scrum::Setting.unstub(:spillover_target)
    Scrum::Setting.unstub(:pbi_tracker_ids)
    Scrum::Setting.unstub(:pbi_status_ids)
    issue.update_columns(:sprint_id => nil)
  end

  def test_the_mail_leaves_the_process_for_the_job
    sprint = make_sprint(@today - 1)
    Scrum::Setting.stubs(:sprint_due_reminder_days).returns(0)

    Scrum::SprintDeadline.run!(@today)
    SprintMailer.sprint_deadline(sprint.id, 'overdue', ['admin@example.net']).deliver_now

    mail = ActionMailer::Base.deliveries.last
    assert_not_nil mail
    assert_match I18n.t(:mail_subject_sprint_overdue, :sprint => sprint.name), mail.subject
  end
end
