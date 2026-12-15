# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The plugin settings page is the only place an administrator can change a setting,
# so four 1.4.0 settings that were declared in init.rb and documented in the README
# but had no field on the page could not be changed at all. This test renders the
# real page and saves the fields through it.
class ScrumSettingsPageTest < Redmine::IntegrationTest

  fixtures :projects, :users, :enabled_modules, :roles, :members, :member_roles,
           :trackers, :issue_statuses, :enumerations

  def setup
    log_user('admin', 'admin')
    @previous = Setting.plugin_Agile_Redmine_plugin
  end

  def teardown
    Setting.plugin_Agile_Redmine_plugin = @previous
  end

  def settings_page
    get '/settings/plugin/Agile_Redmine_plugin'
    assert_response :success
    response.body
  end

  def test_the_progress_and_overlap_settings_are_on_the_page
    body = settings_page

    %w[allow_sprint_overlap project_progress_method
       project_progress_include_subtasks project_progress_show_in_sidebar].each do |key|
      assert_includes body, "settings[#{key}]", "#{key} has no field on the settings page"
    end
  end

  def test_the_help_dialog_covers_the_new_settings
    body = settings_page

    assert_includes body, I18n.t(:help_settings_timebox_title)
    assert_includes body, I18n.t(:help_settings_gate_title)
    assert_includes body, I18n.t(:help_settings_progress_title)
  end

  def test_progress_and_overlap_settings_are_saved_through_the_page
    post '/settings/plugin/Agile_Redmine_plugin', :params => {
      :settings => {
        'project_progress_method' => 'estimate_hours',
        'project_progress_include_subtasks' => '1',
        'project_progress_show_in_sidebar' => '0',
        'allow_sprint_overlap' => '0'
      }
    }
    assert_response :redirect

    saved = Setting.plugin_Agile_Redmine_plugin
    assert_equal 'estimate_hours', saved['project_progress_method']
    assert_equal '1', saved['project_progress_include_subtasks']
    assert_equal '0', saved['project_progress_show_in_sidebar']
    assert_equal '0', saved['allow_sprint_overlap']
    assert_equal 'estimate_hours', Scrum::Setting.project_progress_method
    assert_not Scrum::Setting.allow_sprint_overlap
  end
end
