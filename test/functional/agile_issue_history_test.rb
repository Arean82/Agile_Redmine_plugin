# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The issue history page: the journaled changes of the agile fields plus the time
# spent in each status, gated by view_sprint_board and only for a visible issue.
class AgileIssueHistoryTest < Redmine::ControllerTest
  tests AgileIssueHistoryController
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations,
           :enabled_modules, :journals, :journal_details

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @issue = Issue.find(1)
  end

  def test_the_page_renders_the_changes_and_the_status_periods
    get :show, :params => { :issue_id => @issue.id }

    assert_response :success
    assert_select '#scrum-issue-history'
    assert_select '#scrum-issue-status-periods h3', :text => I18n.t(:label_time_in_status)
  end

  def test_csv_export_lists_the_changes
    get :show, :params => { :issue_id => @issue.id, :format => 'csv' }

    assert_response :success
    assert_includes @response.body, I18n.t(:label_history_field)
  end

  def test_a_user_without_the_permission_is_refused
    @request.session[:user_id] = 2
    Role.find(1).remove_permission!(:view_sprint_board)

    get :show, :params => { :issue_id => @issue.id }

    assert_response :forbidden
  ensure
    Role.find(1).add_permission!(:view_sprint_board)
  end

  def test_an_invisible_issue_is_not_found
    private_project = Project.create!(:name => 'Hidden project', :identifier => 'hidden-project',
                                      :is_public => false)
    private_project.enable_module!(:scrum)
    private_project.trackers << Tracker.first unless private_project.trackers.include?(Tracker.first)
    issue = Issue.create!(:project => private_project, :tracker => Tracker.first,
                          :status => IssueStatus.first, :subject => 'Hidden', :author => User.find(1))
    @request.session[:user_id] = 2

    get :show, :params => { :issue_id => issue.id }

    assert_response :not_found
  ensure
    issue.destroy if issue
    private_project.destroy if private_project
  end
end
