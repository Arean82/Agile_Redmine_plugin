# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class AgileOverviewTest < Redmine::ControllerTest
  tests AgileOverviewController

  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
  end

  def test_requires_login
    get :index
    assert_response :redirect
    assert_match %r{/login}, @response.location
  end

  def test_lists_a_project_board_the_user_can_open
    @request.session[:user_id] = 1
    get :index
    assert_response :success
    assert_select 'h2', /Agile boards/
    assert_select 'td', /eCookbook/
  end
end
