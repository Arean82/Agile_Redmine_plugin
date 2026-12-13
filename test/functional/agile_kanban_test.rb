# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class AgileKanbanTest < Redmine::ControllerTest
  tests AgileKanbanController
  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:kanban)
    @project.reload
  end

  def test_kanban_works_without_scrum_module
    @project.disable_module!(:scrum)
    @project.enable_module!(:kanban)

    get :index, :params => { :project_id => @project.identifier }
    assert_response :success
    assert_select 'h2', /eCookbook/
    assert_select 'span.ak-badge', /KANBAN/i
  end

  def test_move_rejects_an_unknown_status
    post :move, :params => { :project_id => @project.identifier,
                             :issue_id => Issue.find(1).id, :status_id => 999_999 }
    assert_response :unprocessable_entity
  end
end
