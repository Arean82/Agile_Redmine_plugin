# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Route-level checks for the admin screens: the controller unit tests scope
# routing, so these go through the real stack.
class ScrumSchedulesPageTest < Redmine::IntegrationTest

  plugin_fixtures = File.expand_path('../fixtures', __dir__)
  self.fixture_paths += [plugin_fixtures] unless fixture_paths.include?(plugin_fixtures)

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
  end

  def test_settings_tab_links_to_the_schedule_page
    log_user('admin', 'admin')
    get '/settings/plugin/Agile_Redmine_plugin'
    assert_response :success
    assert_select 'a[href=?]', '/scrum_schedules', :text => I18n.t(:label_scrum_report_schedules)
  end

  def test_plugin_settings_page_offers_the_settings_help
    log_user('admin', 'admin')
    get '/settings/plugin/Agile_Redmine_plugin'

    assert_response :success
    # The help lookup compares params[:id] with the registered plugin id, so a
    # rename that misses it removes the Help link without any error.
    assert_select 'a.icon-help', :minimum => 1
    assert_select 'div#helpDialog_', :text => /#{Regexp.escape(I18n.t(:help_settings_title))}/
  end

  def test_settings_page_links_to_the_user_manual_and_always_shows_the_icon
    log_user('admin', 'admin')
    get '/settings/plugin/Agile_Redmine_plugin'

    assert_response :success
    assert_select 'a[href=?]', '/agile/manual', :text => I18n.t(:label_user_manual)
    assert_select 'input[name=?]', 'settings[agile_menu_icon]', :count => 0
  end

  # The manual opens in the same jQuery UI dialog the ? help uses, on this page,
  # not in a separate browser window. The link keeps its /agile/manual href so the
  # manual still opens without JavaScript.
  def test_the_user_manual_opens_in_a_dialog_like_the_help
    log_user('admin', 'admin')
    get '/settings/plugin/Agile_Redmine_plugin'

    assert_response :success
    assert_select 'a#helpLink_user_manual[href=?]', '/agile/manual'
    assert_select 'div#helpDialog_user_manual', :text => /Agile Redmine plugin/
    assert_select 'div#helpDialog_user_manual h2', :minimum => 20
    refute_includes response.body, 'window.open(this.href'
  end

  # The permissions sentence carries the link from render_scrum_help; without raw()
  # the dialog printed the anchor markup as text.
  def test_the_help_dialog_renders_the_permissions_link_as_a_link
    log_user('admin', 'admin')
    get '/settings/plugin/Agile_Redmine_plugin'

    assert_select 'div#helpDialog_ a[href=?]', '/roles/permissions'
    refute_includes response.body, '&lt;a href="/roles/permissions"'
  end

  def test_the_help_dialog_covers_the_mcp_box_and_the_sprint_cadence
    log_user('admin', 'admin')
    get '/settings/plugin/Agile_Redmine_plugin'

    assert_select 'div#helpDialog_',
                  :text => /#{Regexp.escape(I18n.t(:help_settings_mcp_title))}/
    assert_select 'div#helpDialog_',
                  :text => /#{Regexp.escape(I18n.t(:help_settings_timebox_cadence))}/
  end

  def test_schedule_page_is_reachable_by_an_admin
    log_user('admin', 'admin')
    get '/scrum_schedules'
    assert_response :success
    assert_select 'h2', :text => I18n.t(:label_scrum_report_schedules)
  end

  def test_schedule_page_is_closed_to_a_non_admin
    log_user('jsmith', 'jsmith')
    get '/scrum_schedules'
    assert_response :forbidden
  end

  def test_new_schedule_form_renders
    log_user('admin', 'admin')
    get '/scrum_schedules/new'
    assert_response :success
    assert_select 'input[name=?]', 'scrum_report_schedule[name]'
    assert_select 'select[name=?]', 'scrum_report_schedule[audience]'
    assert_select 'select[name=?]', 'scrum_report_schedule[timezone]'
  end

end
