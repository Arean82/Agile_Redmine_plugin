# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class ScrumReportsTest < Redmine::ControllerTest
  tests ScrumReportsController

  fixtures :users, :roles, :members, :member_roles, :projects, :enabled_modules

  def setup
    @user = users(:users_001)
    @request.session[:user_id] = @user.id
    ScrumReportOptout.delete_all
  end

  def test_page_requires_login
    @request.session[:user_id] = nil
    get :show
    assert_response :redirect
  end

  def test_page_renders_for_a_logged_user
    get :show
    assert_response :success
    assert_select 'input#scrum_opted_out'
  end

  def test_user_can_opt_out_and_back_in
    put :update, :params => {:opted_out => '1', :reason => 'too many mails'}
    assert_response :redirect
    assert ScrumReportOptout.opted_out?(@user)

    put :update, :params => {:opted_out => '0'}
    assert_response :redirect
    refute ScrumReportOptout.opted_out?(@user)
  end

  def test_account_menu_links_to_the_page
    assert(Redmine::MenuManager.items(:account_menu).children.any? { |item| item.name == :scrum_reports })
  end

end
