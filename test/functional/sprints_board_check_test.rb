# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The board poller reads a version string from board_check; the endpoint has to
# answer JSON with the version and the issue count for the sprint.
class SprintsBoardCheckTest < Redmine::ControllerTest
  tests SprintsController
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations,
           :enabled_modules, :sprints, :sprint_efforts, :pending_efforts

  def setup
    @request.session[:user_id] = 1
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @sprint = Sprint.create!(:name => 'Poll sprint', :project => @project, :user => User.find(1),
                             :sprint_start_date => Date.today, :sprint_end_date => Date.today + 9,
                             :status => 'open')
  end

  def teardown
    Sprint.where(:id => @sprint.id).destroy_all
    @token.destroy
  end

  def test_board_check_answers_the_version_and_count
    get :board_check, :params => { :id => @sprint.id, :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)
    assert body.key?('version'), 'the poller compares the version'
    assert_equal 0, body['count']
  end

  def test_the_version_changes_when_an_issue_moves
    issue = Issue.find(1)
    issue.update_columns(:sprint_id => @sprint.id, :project_id => @project.id, :status_id => 1,
                         :tracker_id => @project.trackers.first.id)
    get :board_check, :params => { :id => @sprint.id, :format => 'json', :key => @token.value }
    first = JSON.parse(@response.body)['version']

    issue.update_columns(:status_id => 2, :updated_on => Time.current + 5)
    get :board_check, :params => { :id => @sprint.id, :format => 'json', :key => @token.value }
    second = JSON.parse(@response.body)['version']

    assert_not_equal first, second
  ensure
    issue.update_columns(:sprint_id => nil)
  end
end
