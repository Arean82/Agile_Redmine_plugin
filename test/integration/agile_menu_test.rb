# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class AgileMenuTest < Redmine::IntegrationTest
  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules

  def setup
    @saved_settings = Setting.plugin_Agile_Redmine_plugin
    set_agile_menu('top_menu', '1')
    log_user('admin', 'admin')
  end

  def teardown
    Setting.plugin_Agile_Redmine_plugin = @saved_settings
  end

  def test_top_menu_entry_renders_with_icon
    get '/agile'
    assert_response :success
    assert_select '#top-menu a.scrum-agile-menu'
    assert_select '#top-menu a.scrum-agile-menu use[href*="icon--agile"]'
  end

  def test_hidden_location_removes_the_entry
    set_agile_menu('none', '1')
    get '/agile'
    assert_response :success
    assert_select '#top-menu a.scrum-agile-menu', :count => 0
  end

  def test_account_menu_location
    set_agile_menu('account_menu', '1')
    get '/agile'
    assert_select '#account a.scrum-agile-menu'
    # #account sits inside nav#top-menu, so the general menu is the selector that
    # proves the entry did not also land there.
    assert_select '#top-menu .general-menu a.scrum-agile-menu', :count => 0
  end

  def test_admin_menu_location
    set_agile_menu('admin_menu', '1')
    get '/admin'
    assert_response :success
    assert_select '#admin-menu a.scrum-agile-menu'
    assert_select '#top-menu a.scrum-agile-menu', :count => 0
  end

  def test_icon_can_be_disabled
    set_agile_menu('top_menu', '0')
    get '/agile'
    assert_select '#top-menu a.scrum-agile-menu'
    assert_select '#top-menu a.scrum-agile-menu use', :count => 0
  end

  private

  def set_agile_menu(location, icon)
    Setting.plugin_Agile_Redmine_plugin = {
      'enable_global_agile' => '1',
      'enable_global_board' => '0',
      'agile_menu_location' => location,
      'agile_menu_icon' => icon
    }
  end
end
