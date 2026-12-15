# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Pairing sessions on an issue: the issue view starts and stops them with a
# plain POST, and the same actions answer the JSON API.
class AgilePairSessionsTest < Redmine::ControllerTest
  tests AgilePairSessionsController

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enabled_modules

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @issue = Issue.find(1)
    AgilePairSession.where(:issue_id => @issue.id).delete_all
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
  end

  def teardown
    AgilePairSession.where(:issue_id => @issue.id).delete_all
  end

  def test_html_start_records_the_session_and_redirects_to_the_issue
    post :create, :params => { :issue_id => @issue.id, :driver_id => 1, :navigator_id => 3 }

    assert_response :redirect
    session = AgilePairSession.where(:issue_id => @issue.id).order(:id).last
    assert_not_nil session
    assert_equal 1, session.driver_id
    assert_equal 3, session.navigator_id
    assert_nil session.ended_at
  end

  def test_starting_without_a_navigator_is_refused
    post :create, :params => { :issue_id => @issue.id, :driver_id => 1 }

    assert_response :redirect
    assert_equal 0, AgilePairSession.where(:issue_id => @issue.id).count
  end

  def test_stopping_a_session_stamps_the_end_once
    session = AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 3,
                                       :started_at => Time.zone.parse('2026-01-05 10:00'))

    post :stop, :params => { :issue_id => @issue.id, :id => session.id, :ended_at => '2026-01-05 10:30' }

    assert_response :redirect
    assert_equal 30.0, session.reload.minutes
  end

  def test_api_start_returns_the_session_with_no_duration_yet
    post :create, :params => { :issue_id => @issue.id, :driver_id => 1, :navigator_id => 3,
                               :format => 'json', :key => @token.value }

    assert_response 201
    payload = JSON.parse(response.body)
    assert_equal 1, payload['driver_id']
    assert_equal 3, payload['navigator_id']
    assert_nil payload['minutes']
  end

  def test_api_lists_the_sessions_newest_first
    first = AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 3,
                                     :started_at => Time.zone.parse('2026-01-05 10:00'),
                                     :ended_at => Time.zone.parse('2026-01-05 10:30'))
    AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 3,
                             :started_at => Time.zone.parse('2026-01-06 10:00'))

    get :index, :params => { :issue_id => @issue.id, :format => 'json', :key => @token.value }

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 2, payload['sessions'].size
    assert_equal 30.0, payload['sessions'].last['minutes']
    assert_equal first.id, payload['sessions'].last['id']
  end

  def test_a_foreign_session_is_not_found
    post :stop, :params => { :issue_id => @issue.id, :id => 999_999, :format => 'json', :key => @token.value }

    assert_response :not_found
  end

  def test_a_project_without_the_pairing_practice_is_refused
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'scrum')

    post :create, :params => { :issue_id => @issue.id, :driver_id => 1, :navigator_id => 3 }

    assert_response :forbidden
    assert_equal 0, AgilePairSession.where(:issue_id => @issue.id).count
  ensure
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def test_a_project_without_the_pairing_practice_is_refused_by_the_api_too
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'kanban')

    get :index, :params => { :issue_id => @issue.id, :format => 'json', :key => @token.value }

    assert_response :forbidden
  ensure
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def test_an_xp_project_keeps_the_pairing_sessions
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'xp')

    post :create, :params => { :issue_id => @issue.id, :driver_id => 1, :navigator_id => 3 }

    assert_response :redirect
    assert_equal 1, AgilePairSession.where(:issue_id => @issue.id).count
  ensure
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def test_starting_needs_the_log_pair_session_permission
    @request.session[:user_id] = 4

    post :create, :params => { :issue_id => @issue.id, :driver_id => 1, :navigator_id => 3 }

    assert_response :forbidden
    assert_equal 0, AgilePairSession.where(:issue_id => @issue.id).count
  end
end
