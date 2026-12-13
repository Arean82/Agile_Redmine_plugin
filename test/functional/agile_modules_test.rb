# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class AgileModulesTest < Redmine::ControllerTest
  tests AgileWbsController
  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:wbs)
    @project.reload
  end

  def test_wbs_works_without_scrum_module
    @project.disable_module!(:scrum)
    @project.enable_module!(:wbs)

    get :index, :params => { :project_id => @project.identifier }
    assert_response :success
    assert_select 'h2', /Work Breakdown Structure/
  end

  def test_reparent_rejects_an_issue_from_another_project
    other = Issue.where(:project_id => 2).first
    post :reparent, :params => { :project_id => @project.identifier,
                                 :issue_id => other.id, :parent_id => '' }
    assert_response :not_found
  end
end
