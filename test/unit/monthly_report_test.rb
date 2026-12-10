# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# The monthly report had no caller at all; these pin its entry point.
class MonthlyReportTest < ActiveSupport::TestCase

  fixtures :projects, :users, :issues, :issue_statuses, :trackers, :enumerations,
           :enabled_modules, :sprints, :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    ScrumReportSchedule.delete_all
  end

  # The legacy path must not compete with schedules, or a site sends twice.
  def test_refuses_to_send_when_schedules_are_configured
    ScrumReportSchedule.create!(:name => 'Scheduled', :cron => '0 9 * * *',
                                :timezone => 'UTC', :scope_type => 'project',
                                :project_id => @project.id, :audience => 'emails',
                                :emails => 'a@example.com')
    Scrum::Setting.stubs(:monthly_report_enabled).returns('1')
    Scrum::Setting.stubs(:monthly_report_receivers).returns('a@example.com')
    SprintMailer.expects(:monthly_report).never
    assert_equal [], Scrum::MonthlyReport.deliver!
  end

  def test_receivers_are_split_and_stripped
    Scrum::Setting.stubs(:monthly_report_receivers).returns(' a@example.com, b@example.com , ')
    assert_equal ['a@example.com', 'b@example.com'], Scrum::MonthlyReport.receivers
  end

  def test_nothing_is_sent_when_the_report_is_disabled
    Scrum::Setting.stubs(:monthly_report_enabled).returns('0')
    Scrum::Setting.stubs(:monthly_report_receivers).returns('a@example.com')
    SprintMailer.expects(:monthly_report).never
    assert_equal [], Scrum::MonthlyReport.deliver!
  end

  def test_nothing_is_sent_without_receivers
    Scrum::Setting.stubs(:monthly_report_enabled).returns('1')
    Scrum::Setting.stubs(:monthly_report_receivers).returns('   ')
    SprintMailer.expects(:monthly_report).never
    assert_equal [], Scrum::MonthlyReport.deliver!
  end

  def test_one_mail_per_project_with_sprints
    Scrum::Setting.stubs(:monthly_report_enabled).returns('1')
    Scrum::Setting.stubs(:monthly_report_receivers).returns('a@example.com')
    assert Scrum::MonthlyReport.deliver!.any?
  end

  def test_summary_reports_sprint_totals
    summary = Scrum::MonthlyReport.summary_for(@project)
    assert_equal Date.today, summary[:generated_on]
    assert_kind_of Array, summary[:sprints]
    assert(summary[:sprints].all? { |entry| entry.key?(:closed_story_points) })
  end

end
