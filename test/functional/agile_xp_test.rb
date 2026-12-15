# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The XP dashboard reads pairing, build states and technical work. It is gated
# by the XP practices: a Scrum project has no XP page, a Lean or Kanban project
# neither, and an XP project keeps the page and its JSON.
class AgileXpTest < Redmine::ControllerTest
  tests AgileXpController

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enumerations, :enabled_modules

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    @issue = Issue.find(1)
    AgilePairSession.where(:issue_id => @issue.id).delete_all
    AgileCiStatus.where(:issue_id => @issue.id).delete_all
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
  end

  def teardown
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgilePairSession.where(:issue_id => @issue.id).delete_all
    AgileCiStatus.where(:issue_id => @issue.id).delete_all
  end

  def xp!
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'xp')
  end

  def api_params(extra = {})
    { :project_id => @project.identifier, :format => 'json', :key => @token.value }.merge(extra)
  end

  def test_xp_page_renders_the_three_sections
    xp!
    AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 3,
                             :started_at => Time.current - 2.hours, :ended_at => Time.current - 1.hour)
    AgileCiStatus.record!(@issue.id, 'passed', 'abc', nil, Time.current - 1.hour)

    get :index, :params => { :project_id => @project.identifier }

    assert_response :success
    assert_select '#xp-kpis'
    assert_select '#xp-pairing'
    assert_select '#xp-ci'
    assert_select '#xp-technical-work'
    assert_select '#xp-pairing-members'
    assert_select '#xp-pairing-chart svg'
    assert_select '#xp-ci-states'
    assert_select '#xp-ci-chart svg'
    assert_select 'a.icon-help', :minimum => 1
    assert_select 'div#helpDialog_', :text => /#{Regexp.escape(I18n.t(:help_xp_dashboard_h2_1))}/
  end

  def test_xp_json_reports_pairing_ci_and_technical_work
    xp!
    AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 3,
                             :started_at => Time.current - 2.hours, :ended_at => Time.current - 1.hour)
    AgileCiStatus.record!(@issue.id, 'passed', 'abc', nil, Time.current - 1.hour)

    get :index, :params => api_params

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 1, payload['pairing']['finished']
    assert_equal 60.0, payload['pairing']['minutes']
    assert_equal 100.0, payload['ci']['pass_rate_pct']
    assert payload['technical_work'].key?('share_pct')
  end

  def test_a_scrum_project_has_no_xp_page
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'scrum')

    get :index, :params => { :project_id => @project.identifier }

    assert_response :forbidden
  end

  def test_a_lean_project_has_no_xp_page
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'lean')

    get :index, :params => { :project_id => @project.identifier }

    assert_response :forbidden
  end

  def test_ci_history_needs_the_ci_status_practice
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'scrum',
                                    :extra_practices => %w[pairing])

    get :ci_history, :params => { :project_id => @project.identifier }

    assert_response :forbidden
  end

  def test_ci_history_lists_the_build_states_in_range
    xp!
    AgileCiStatus.record!(@issue.id, 'failed', 'ref-1', nil, Time.current - 2.hours)
    AgileCiStatus.record!(@issue.id, 'passed', 'ref-2', nil, Time.current - 1.hour)

    get :ci_history, :params => api_params

    assert_response :success
    history = JSON.parse(response.body)['history']
    assert_equal %w[passed failed], (history.map { |row| row['state'] })
    assert_equal 'passed', history.first['state']
  end

  def test_the_ci_history_page_renders_the_help_dialog
    xp!

    get :ci_history, :params => { :project_id => @project.identifier }

    assert_response :success
    assert_select 'div#helpDialog_', :text => /#{Regexp.escape(I18n.t(:help_xp_ci_history_h2_1))}/
  end

  def test_pairing_json_lists_the_members
    xp!
    AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 3,
                             :started_at => Time.current - 2.hours, :ended_at => Time.current - 1.hour)

    get :pairing, :params => api_params

    assert_response :success
    pairing = JSON.parse(response.body)['pairing']
    assert_equal 2, pairing['per_member'].size
    assert_equal 1, pairing['pairs'].size
  end
end
