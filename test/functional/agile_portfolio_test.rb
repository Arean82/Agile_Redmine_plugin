# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class AgilePortfolioTest < Redmine::ControllerTest
  tests AgilePortfolioController

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    Scrum::Setting.stubs(:enable_global_agile).returns(true)
  end

  def teardown
    Scrum::Setting.unstub(:enable_global_agile)
  end

  def test_index_renders
    get :index
    assert_response :success
    assert_select 'h2', /Agile Portfolio/
  end

  def test_update_status_accepts_project_identifier
    post :update_status, :params => { :project_id => @project.identifier, :status => Project::STATUS_CLOSED }
    assert_response :success
    assert_equal Project::STATUS_CLOSED, @project.reload.status
  end
end
