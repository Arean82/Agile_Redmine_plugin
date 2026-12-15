# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The methodology profile is enforced server-side: a practice the profile does
# not enable answers 403 to the page and to the JSON API, and only the visible
# menu entry disappears. A project without a profile keeps every practice.
class PracticeGateTest < Redmine::IntegrationTest

  plugin_fixtures = File.expand_path('../fixtures', __dir__)
  self.fixture_paths += [plugin_fixtures] unless fixture_paths.include?(plugin_fixtures)

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts

  def setup
    @project = projects(:projects_001)
    @project.enable_module!(:scrum)
    @project.enable_module!(:kanban)
    @project.reload
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    @board = ScrumBoard.create!(:project => @project, :name => 'Gate board')
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
    log_user('admin', 'admin')
  end

  def teardown
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def set_methodology(methodology)
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    return if methodology.nil?

    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => methodology)
  end

  # A .json request is an API request in Redmine: it carries no session, so the
  # key is appended to those paths.
  def get_page(path)
    url = path.end_with?('.json') ? "#{path}?key=#{@token.value}" : path
    get url
    response.status
  end

  def test_a_project_without_a_profile_reaches_every_artefact
    assert_equal 200, get_page("/projects/#{@project.identifier}/sprints.json")
    assert_equal 200, get_page(backlog_json_path)
    assert_equal 200, get_page("/projects/#{@project.identifier}/kanban_boards")
    assert_equal 200, get_page("/projects/#{@project.identifier}/scrum/stats")
  end

  def test_a_kanban_profile_refuses_sprints_and_the_product_backlog
    set_methodology('kanban')

    assert_response_403 "/projects/#{@project.identifier}/sprints.json"
    assert_response_403 backlog_json_path
    assert_response_403 "/projects/#{@project.identifier}/scrum/stats"
  end

  def test_a_kanban_profile_keeps_the_boards_and_the_flow_page
    set_methodology('kanban')

    assert_equal 200, get_page("/projects/#{@project.identifier}/kanban_boards")
    assert_equal 200, get_page("/projects/#{@project.identifier}/kanban_boards/#{@board.id}")
    assert_equal 200, get_page("/projects/#{@project.identifier}/kanban_boards/#{@board.id}/flow")
  end

  def test_a_scrum_profile_keeps_sprints_and_the_backlog
    set_methodology('scrum')

    assert_equal 200, get_page("/projects/#{@project.identifier}/sprints.json")
    assert_equal 200, get_page(backlog_json_path)
    assert_equal 200, get_page("/projects/#{@project.identifier}/scrum/stats")
  end

  def test_clearing_the_profile_restores_the_artefacts
    set_methodology('kanban')
    assert_response_403 "/projects/#{@project.identifier}/sprints.json"

    set_methodology(nil)

    assert_equal 200, get_page("/projects/#{@project.identifier}/sprints.json")
  end

  # The backlog index does not accept an API key, so the JSON route used here is
  # the backlog show action.
  def backlog_json_path
    "/product_backlog/#{sprints(:scrum_product_backlog).id}.json"
  end

  def assert_response_403(path)
    assert_equal 403, get_page(path), "#{path} should answer 403 for this profile"
  end
end
