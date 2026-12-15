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
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def teardown
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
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

  def test_hub_links_lean_and_xp_only_when_the_methodology_enables_them
    @request.session[:user_id] = 1
    @project.enable_module!(:kanban)
    @project.reload

    # No profile keeps every artefact available, so both links are there.
    get :index
    assert_response :success
    assert_select 'a[href$="/lean"]'
    assert_select 'a[href$="/xp"]'

    # A Scrum profile turns both engineering sets off.
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'scrum')
    get :index
    assert_response :success
    assert_select 'a[href$="/lean"]', :count => 0
    assert_select 'a[href$="/xp"]', :count => 0

    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'lean',
                                    :extra_practices => 'pairing')
    get :index
    assert_response :success
    assert_select 'a[href$="/lean"]'
    assert_select 'a[href$="/xp"]'
  end
end
