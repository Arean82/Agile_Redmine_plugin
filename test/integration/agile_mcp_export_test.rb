# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The XML download of the MCP endpoint settings: administrator only, the credential
# in clear text on purpose, and refused when there is no token to hand over.
class AgileMcpExportTest < Redmine::IntegrationTest
  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :trackers, :issue_statuses, :enumerations

  def setup
    @previous = Setting.plugin_Agile_Redmine_plugin
  end

  def teardown
    Setting.plugin_Agile_Redmine_plugin = @previous
  end

  def test_export_answers_the_document_to_an_admin
    Setting.plugin_Agile_Redmine_plugin = (@previous || {}).merge(
      'mcp_enabled' => '1', 'mcp_token' => 'export-token')
    log_user('admin', 'admin')

    get '/agile_mcp_settings/export'

    assert_response :success
    assert_equal 'no-store', response.headers['Cache-Control']
    assert_includes response.headers['Content-Disposition'].to_s, 'agile_mcp_settings.xml'
    assert_includes response.body, '<agile-mcp version="1">'
    assert_includes response.body, '<endpoint>http://www.example.com/agile_mcp</endpoint>'
    assert_includes response.body, '<token>export-token</token>'
    assert_includes response.body, 'agile_sprint_velocity'
  end

  def test_the_settings_page_shows_the_export_link
    log_user('admin', 'admin')

    get '/settings/plugin/Agile_Redmine_plugin'

    assert_response :success
    assert_select 'a#agile_mcp_export_xml[href=?]', '/agile_mcp_settings/export'
  end

  def test_export_redirects_with_a_message_when_no_token_is_stored
    Setting.plugin_Agile_Redmine_plugin = (@previous || {}).merge('mcp_enabled' => '0', 'mcp_token' => '')
    log_user('admin', 'admin')

    get '/agile_mcp_settings/export'

    assert_response :redirect
    assert_match %r{/settings/plugin/Agile_Redmine_plugin}, response.location
    assert_equal I18n.t(:text_agile_mcp_export_no_token), flash[:error]
  end

  def test_export_is_admin_only
    log_user('jsmith', 'jsmith')

    get '/agile_mcp_settings/export'

    assert_response :forbidden
  end

  # The settings form posts the token in clear text; it must be stored encrypted
  # and the endpoint must accept the clear text through the settings reader.
  def test_a_token_submitted_in_clear_text_is_stored_encrypted
    log_user('admin', 'admin')

    post '/settings/plugin/Agile_Redmine_plugin', :params => {
      :settings => { 'mcp_enabled' => '1', 'mcp_token' => 'typed-in-clear' }
    }
    assert_response :redirect

    stored = Setting.plugin_Agile_Redmine_plugin['mcp_token'].to_s
    assert_not_equal 'typed-in-clear', stored
    assert Scrum::Secret.encrypted?(stored)
    assert_equal 'typed-in-clear', Scrum::Setting.mcp_token
  end

end
