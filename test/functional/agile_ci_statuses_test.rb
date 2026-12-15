# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The inbound build report: a shared token, a known state, a web address for
# the details link and a parseable time, so a pipeline cannot store anything
# the issue view would refuse to render.
class AgileCiStatusesTest < Redmine::ControllerTest
  tests AgileCiStatusesController

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enabled_modules

  TOKEN = 'pipeline-secret'.freeze

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @issue = Issue.find(1)
    AgileCiStatus.where(:issue_id => @issue.id).delete_all
    Setting.plugin_Agile_Redmine_plugin =
      Setting.plugin_Agile_Redmine_plugin.merge('ci_token' => TOKEN)
    @params = { :issue_id => @issue.id, :state => 'passed', :token => TOKEN }
  end

  def teardown
    AgileCiStatus.where(:issue_id => @issue.id).delete_all
    Setting.plugin_Agile_Redmine_plugin =
      Setting.plugin_Agile_Redmine_plugin.merge('ci_token' => '')
  end

  def report(extra = {})
    post :create, :params => @params.merge(extra)
  end

  def test_a_valid_report_is_recorded
    report(:ref => 'abc123', :url => 'https://ci.example.com/build/1')

    assert_response 201
    status = AgileCiStatus.latest_for(@issue.id)
    assert_equal 'passed', status.state
    assert_equal 'abc123', status.ref
    assert_equal 'https://ci.example.com/build/1', status.url
  end

  def test_a_wrong_token_is_rejected
    report(:token => 'nope')

    assert_response 401
    assert_nil AgileCiStatus.latest_for(@issue.id)
  end

  def test_an_empty_token_setting_disables_the_endpoint
    Setting.plugin_Agile_Redmine_plugin =
      Setting.plugin_Agile_Redmine_plugin.merge('ci_token' => '')

    report(:token => '')

    assert_response 401
    assert_nil AgileCiStatus.latest_for(@issue.id)
  end

  def test_an_unknown_state_is_rejected
    report(:state => 'exploded')

    assert_response 422
    assert_nil AgileCiStatus.latest_for(@issue.id)
  end

  def test_a_url_that_is_not_http_is_rejected
    report(:url => 'javascript:alert(1)')

    assert_response 422
    assert_nil AgileCiStatus.latest_for(@issue.id)
  end

  def test_an_unparseable_reported_at_is_rejected
    report(:reported_at => 'not-a-time')

    assert_response 422
    assert_nil AgileCiStatus.latest_for(@issue.id)
  end

  def test_a_project_without_the_ci_status_practice_is_refused
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'scrum')

    report

    assert_response :forbidden
    assert_nil AgileCiStatus.latest_for(@issue.id)
  ensure
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def test_an_xp_project_accepts_the_report
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'xp')

    report

    assert_response 201
    assert_equal 'passed', AgileCiStatus.latest_for(@issue.id).state
  ensure
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def test_api_lists_the_build_history_newest_first
    Setting.rest_api_enabled = '1'
    token = Token.create!(:user => User.find(1), :action => 'api')
    AgileCiStatus.record!(@issue.id, 'failed', 'ref-1', nil, Time.current - 2.hours)
    AgileCiStatus.record!(@issue.id, 'passed', 'ref-2', nil, Time.current - 1.hour)

    get :index, :params => { :issue_id => @issue.id, :format => 'json', :key => token.value }

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal %w[passed failed], (payload['statuses'].map { |row| row['state'] })
    assert_equal 'ref-2', payload['statuses'].first['ref']
  end

  def test_build_history_needs_the_ci_status_practice
    Setting.rest_api_enabled = '1'
    token = Token.create!(:user => User.find(1), :action => 'api')
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'scrum')

    get :index, :params => { :issue_id => @issue.id, :format => 'json', :key => token.value }

    assert_response :forbidden
  ensure
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def test_an_unknown_issue_is_not_found
    report(:issue_id => 999_999)

    assert_response :not_found
  end
end
