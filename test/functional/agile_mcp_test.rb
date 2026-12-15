# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The MCP endpoint: JSON-RPC 2.0 over POST, off until enabled, token-checked, and
# read-only. Tools read the same numbers the pages show and only visible projects.
class AgileMcpTest < Redmine::IntegrationTest
  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :trackers, :issue_statuses, :issues, :enumerations, :versions

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @previous = Setting.plugin_Agile_Redmine_plugin
    @token = 'test-mcp-token-1234'
    set_mcp(true, @token)
  end

  def teardown
    Setting.plugin_Agile_Redmine_plugin = @previous
  end

  def set_mcp(enabled, token)
    Setting.plugin_Agile_Redmine_plugin = (@previous || {}).merge(
      'mcp_enabled' => enabled ? '1' : '0', 'mcp_token' => token)
  end

  def rpc(method, params = {}, token: @token)
    headers = {'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json'}
    headers['HTTP_AUTHORIZATION'] = "Bearer #{token}" if token
    post '/agile_mcp',
         :params => {:jsonrpc => '2.0', :id => 1, :method => method, :params => params}.to_json,
         :headers => headers
  end

  def test_disabled_endpoint_answers_forbidden
    set_mcp(false, @token)

    rpc('tools/list')

    assert_response :forbidden
    assert_equal(-32000, JSON.parse(response.body)['error']['code'])
  end

  def test_a_missing_or_wrong_token_is_unauthorized
    rpc('tools/list', {}, :token => 'nope')
    assert_response :unauthorized

    rpc('tools/list', {}, :token => nil)
    assert_response :unauthorized
  end

  def test_initialize_answers_server_info
    rpc('initialize', {'protocolVersion' => '2025-06-18'})

    assert_response :success
    result = JSON.parse(response.body)['result']
    assert_equal 'Agile Redmine plugin', result['serverInfo']['name']
    assert result['capabilities'].key?('tools')
  end

  def test_tools_list_names_every_read_only_tool
    rpc('tools/list')

    names = JSON.parse(response.body)['result']['tools'].map { |tool| tool['name'] }
    assert_includes names, 'agile_project_progress'
    assert_includes names, 'agile_sprint_list'
    assert_includes names, 'agile_issue_history'
  end

  def test_tools_call_answers_project_progress
    rpc('tools/call', {'name' => 'agile_project_progress',
                       'arguments' => {'project' => @project.identifier}})

    assert_response :success
    result = JSON.parse(response.body)['result']
    payload = JSON.parse(result['content'].first['text'])
    assert_equal @project.identifier, payload['project']
    assert payload.key?('percentage')
  end

  def test_an_unknown_tool_is_a_json_rpc_error
    rpc('tools/call', {'name' => 'nope', 'arguments' => {}})

    assert_equal(-32602, JSON.parse(response.body)['error']['code'])
  end

  def test_a_project_the_token_cannot_see_is_refused
    project = Project.create!(:name => 'Hidden MCP', :identifier => 'hidden-mcp', :is_public => false)
    project.enable_module!(:scrum)

    rpc('tools/call', {'name' => 'agile_project_progress', 'arguments' => {'project' => 'hidden-mcp'}})

    payload = JSON.parse(JSON.parse(response.body)['result']['content'].first['text'])
    assert payload.key?('error')
  ensure
    project.destroy if project
  end

  def test_a_notification_gets_no_body
    post '/agile_mcp',
         :params => {:jsonrpc => '2.0', :method => 'notifications/initialized'}.to_json,
         :headers => {'CONTENT_TYPE' => 'application/json',
                      'HTTP_AUTHORIZATION' => "Bearer #{@token}"}

    assert_response :accepted
  end

  def test_a_get_answers_method_not_allowed
    get '/agile_mcp'
    assert_response :method_not_allowed
  end
end
