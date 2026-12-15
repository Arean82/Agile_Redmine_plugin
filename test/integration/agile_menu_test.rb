# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class AgileMenuTest < Redmine::IntegrationTest
  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules

  def setup
    @saved_settings = Setting.plugin_Agile_Redmine_plugin
    set_agile_menu('top_menu')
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
    set_agile_menu('none')
    get '/agile'
    assert_response :success
    assert_select '#top-menu a.scrum-agile-menu', :count => 0
  end

  def test_account_menu_location
    set_agile_menu('account_menu')
    get '/agile'
    assert_select '#account a.scrum-agile-menu'
    # #account sits inside nav#top-menu, so the general menu is the selector that
    # proves the entry did not also land there.
    assert_select '#top-menu .general-menu a.scrum-agile-menu', :count => 0
  end

  # The admin page may be drawn by Redmine's own layout (#admin-menu) or by a
  # plugin that replaces it with a card grid; the entry is the link and its icon,
  # not the wrapper around them.
  def test_admin_menu_location
    set_agile_menu('admin_menu')
    get '/admin'
    assert_response :success
    assert_select 'a[href="/agile"]'
    assert_select 'a[href="/agile"] use[href*="icon--agile"]'
    assert_select '#top-menu a[href="/agile"]', :count => 0
  end

  def test_admin_menu_location_is_admin_only
    set_agile_menu('admin_menu')
    post '/logout'
    log_user('jsmith', 'jsmith')
    get '/admin'
    assert_select 'a[href="/agile"]', :count => 0
    get '/projects'
    assert_response :success
    assert_select '#top-menu a[href="/agile"]', :count => 0
  end

  def test_icon_is_always_shown
    set_agile_menu('account_menu')
    get '/agile'
    assert_select '#account a.scrum-agile-menu use[href*="icon--agile"]'
  end

  private

  def set_agile_menu(location)
    Setting.plugin_Agile_Redmine_plugin = {
      'enable_global_agile' => '1',
      'enable_global_board' => '0',
      'agile_menu_location' => location
    }
  end
end
