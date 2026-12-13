require File.expand_path('../../test_helper', __FILE__)

# API-key coverage for the Agile module endpoints: each controller is asked for
# JSON with a real API token, so a missing accept_api_auth or a missing format
# branch fails here instead of in a client.
module ScrumApiKeyHelpers
  def api_token_for(user = users(:users_001))
    Setting.rest_api_enabled = '1'
    Token.create!(:user => user, :action => 'api')
  end

  def enable_module(name)
    @project.enable_module!(name)
    @project.reload
  end
end

class AgileKanbanApiTest < Redmine::ControllerTest
  tests AgileKanbanController
  include ScrumApiKeyHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers,
           :enabled_modules, :enumerations, :roles, :members, :member_roles, :tokens

  def setup
    @project = Project.find(1)
    enable_module(:kanban)
    @token = api_token_for
  end

  def test_index_returns_columns_as_json
    get :index, :params => { :project_id => @project.identifier, :format => 'json', :key => @token.value }
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal @project.id, payload['project_id']
    assert_kind_of Array, payload['columns']
  end

  def test_move_rejects_an_unknown_status
    post :move, :params => { :project_id => @project.identifier, :issue_id => Issue.find(1).id,
                             :status_id => 999_999, :format => 'json', :key => @token.value }
    assert_response :unprocessable_entity
  end
end

class AgileWbsApiTest < Redmine::ControllerTest
  tests AgileWbsController
  include ScrumApiKeyHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers,
           :enabled_modules, :enumerations, :roles, :members, :member_roles, :tokens

  def setup
    @project = Project.find(1)
    enable_module(:wbs)
    @token = api_token_for
  end

  def test_index_returns_a_tree
    get :index, :params => { :project_id => @project.identifier, :format => 'json', :key => @token.value }
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal @project.id, payload['project_id']
    assert_kind_of Array, payload['nodes']
  end
end

class AgileGanttApiTest < Redmine::ControllerTest
  tests AgileGanttController
  include ScrumApiKeyHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers,
           :enabled_modules, :enumerations, :roles, :members, :member_roles, :tokens

  def setup
    @project = Project.find(1)
    enable_module(:agile_gantt)
    @token = api_token_for
  end

  def test_index_returns_evm_and_issues
    get :index, :params => { :project_id => @project.identifier, :format => 'json', :key => @token.value }
    assert_response :success
    payload = JSON.parse(response.body)
    %w(evm issues sprints baselines).each { |key| assert payload.key?(key), "missing #{key}" }
    assert payload['evm'].key?('cpi')
    assert payload['evm'].key?('spi')
  end
end

class AgileOverviewApiTest < Redmine::ControllerTest
  tests AgileOverviewController
  include ScrumApiKeyHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers,
           :enabled_modules, :enumerations, :roles, :members, :member_roles, :tokens

  def setup
    @project = Project.find(1)
    enable_module(:scrum)
    @token = api_token_for
  end

  def test_index_lists_projects_with_agile_modules
    get :index, :params => { :format => 'json', :key => @token.value }
    assert_response :success
    payload = JSON.parse(response.body)
    assert_kind_of Array, payload['projects']
    assert(payload['projects'].any? { |project| project['id'] == @project.id })
  end
end

class ScrumPokerApiTest < Redmine::ControllerTest
  tests ScrumController
  include ScrumApiKeyHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers,
           :enabled_modules, :enumerations, :roles, :members, :member_roles, :tokens

  def setup
    @project = Project.find(1)
    enable_module(:scrum)
    @token = api_token_for
    @issue = Issue.find(1)
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([@issue.tracker_id])
  end

  def teardown
    Scrum::Setting.unstub(:pbi_tracker_ids)
  end

  def test_vote_with_api_key
    post :poker_vote, :params => { :id => @issue.id, :story_points => 3,
                                   :format => 'json', :key => @token.value }
    assert_response :success
    assert_equal 3.0, ScrumPokerVote.find_by(:issue_id => @issue.id, :user_id => @token.user_id).story_points
  end
end
