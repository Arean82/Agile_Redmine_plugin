# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class AgileGanttTest < Redmine::ControllerTest
  tests AgileGanttController

  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:agile_gantt)
  end

  def test_index_renders
    get :index, :params => { :project_id => @project.identifier }
    assert_response :success
    assert_select 'h2', /Agile Gantt/
  end

  def test_create_and_delete_baseline
    post :create_baseline, :params => { :project_id => @project.identifier, :name => 'Before' }
    assert_response :success
    body = JSON.parse(response.body)
    assert body['ok']
    baseline = AgileGanttBaseline.find(body['id'])
    assert_equal 'Before', baseline.name
    assert baseline.snapshot.is_a?(Hash)

    delete :destroy_baseline, :params => { :project_id => @project.identifier, :baseline_id => baseline.id }
    assert_response :success
    assert_nil AgileGanttBaseline.find_by(:id => baseline.id)
  end
end
