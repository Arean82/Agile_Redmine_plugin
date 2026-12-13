# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class ScrumWbsTest < Redmine::ControllerTest
  tests SprintsController
  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations, :sprints

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @sprint = Sprint.where(:project_id => @project.id, :is_product_backlog => false).first ||
              Sprint.create!(:name => 'WBS Sprint', :project => @project,
                             :sprint_start_date => Date.today, :sprint_end_date => Date.today + 14)
  end

  def test_wbs_renders
    get :wbs, :params => { :id => @sprint.id }
    assert_response :success
    assert_select 'h2', /Work Breakdown Structure/
  end

  def test_wbs_create_child_and_reparent
    parent = Issue.create!(:project => @project, :author_id => 1, :tracker_id => 1,
                           :subject => 'WBS Parent PBI', :sprint_id => @sprint.id)

    post :wbs_create_child, :params => { :id => @sprint.id, :parent_id => parent.id, :subject => 'WBS Child Task' }
    assert_response :success
    body = JSON.parse(response.body)
    assert body['ok']
    child_id = body['issue']['id']

    post :wbs_reparent, :params => { :id => @sprint.id, :issue_id => child_id, :parent_id => '' }
    assert_response :success
    assert_nil Issue.find(child_id).parent_id
  end
end
