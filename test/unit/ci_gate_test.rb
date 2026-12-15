# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# WS5: with the CI gate on, a PBI cannot close while the newest reported build is
# not passed — and nothing changes while the gate is off or the project does not
# run the ci_status practice.
class CiGateTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    @previous_user = User.current
    User.current = User.find(1)
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @issue = Issue.find(1)
    closed = IssueStatus.where(:is_closed => true).order(:position).first
    @issue.update_columns(:project_id => @project.id, :tracker_id => @project.trackers.first.id,
                          :status_id => IssueStatus.where(:is_closed => false).order(:position).first.id,
                          :sprint_id => nil)
    @closed_status = closed
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgileCiStatus.where(:issue_id => @issue.id).delete_all
  end

  def teardown
    AgileCiStatus.where(:issue_id => @issue.id).delete_all
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    User.current = @previous_user
  end

  def ci_project!
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'xp')
  end

  def close_issue
    @issue.reload
    @issue.status = @closed_status
    @issue.save
  end

  def test_gate_off_keeps_the_old_behaviour
    ci_project!
    AgileCiStatus.record!(@issue.id, 'failed', 'r1')

    with_settings :plugin_Agile_Redmine_plugin => { 'ci_gate_closing' => '0' } do
      assert close_issue, @issue.errors.full_messages.join(', ')
    end
  end

  def test_gate_on_refuses_with_a_failed_build
    ci_project!
    AgileCiStatus.record!(@issue.id, 'failed', 'r1')

    with_settings :plugin_Agile_Redmine_plugin => { 'ci_gate_closing' => '1' } do
      refute close_issue
      assert_match I18n.t(:error_ci_not_passed, :state => 'failed'), @issue.errors[:base].join(' ')
    end
  end

  def test_gate_on_allows_a_passed_build
    ci_project!
    AgileCiStatus.record!(@issue.id, 'failed', 'r1')
    AgileCiStatus.record!(@issue.id, 'passed', 'r2')

    with_settings :plugin_Agile_Redmine_plugin => { 'ci_gate_closing' => '1' } do
      assert close_issue, @issue.errors.full_messages.join(', ')
    end
  end

  def test_gate_only_applies_when_the_project_runs_ci_status
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'scrum')
    AgileCiStatus.record!(@issue.id, 'failed', 'r1')

    with_settings :plugin_Agile_Redmine_plugin => { 'ci_gate_closing' => '1' } do
      assert close_issue, @issue.errors.full_messages.join(', ')
    end
  end
end
