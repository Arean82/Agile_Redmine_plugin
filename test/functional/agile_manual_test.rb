# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The User Manual button on the Agile (global) settings tab opens the plugin's
# USER_MANUAL.md rendered by Redmine, so the manual shown in the popup is the
# same file shipped with the plugin and cannot drift from it.
class AgileManualTest < Redmine::ControllerTest
  tests AgileManualController

  fixtures :users

  def test_requires_login
    get :show
    assert_response :redirect
    assert_match %r{/login}, @response.location
  end

  def test_renders_the_user_manual_file
    @request.session[:user_id] = 1
    get :show
    assert_response :success
    assert_select '#agile-user-manual h1', :text => /Agile Redmine plugin/
    assert_select '#agile-user-manual h2', :minimum => 5
  end
end
