# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class SprintsControllerTest < Redmine::ControllerTest
  def test_api_auth_actions_registered
    assert_includes SprintsController.accept_api_auth_actions, :index
    assert_includes SprintsController.accept_api_auth_actions, :show
    assert_includes SprintsController.accept_api_auth_actions, :create
    assert_includes SprintsController.accept_api_auth_actions, :update
    assert_includes SprintsController.accept_api_auth_actions, :destroy
    assert_includes SprintsController.accept_api_auth_actions, :spillover
    assert_includes SprintsController.accept_api_auth_actions, :change_issue_status
  end

  def test_scrum_controller_api_auth_actions_registered
    assert_includes ScrumController.accept_api_auth_actions, :change_story_points
    assert_includes ScrumController.accept_api_auth_actions, :create_pbi
    assert_includes ScrumController.accept_api_auth_actions, :create_task
    assert_includes ScrumController.accept_api_auth_actions, :pbi_tasks
  end
end

# Closing a sprint: refused while open issues remain in manual spillover mode,
# and spilled over first in automatic mode.
class SprintsCloseTest < Redmine::ControllerTest
  tests SprintsController
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations,
           :enabled_modules

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    Sprint.where(:project_id => @project.id, :name => ['Close sprint', 'Close backlog']).destroy_all
    @sprint = Sprint.create!(:name => 'Close sprint', :project => @project, :user => User.find(1),
                             :sprint_start_date => Date.today - 2, :sprint_end_date => Date.today + 7,
                             :status => 'open')
    @issue = Issue.find(1)
    @issue.update_columns(:project_id => @project.id, :tracker_id => @project.trackers.first.id,
                          :status_id => IssueStatus.where(:is_closed => false).first.id,
                          :sprint_id => @sprint.id, :closed_on => nil)
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([@project.trackers.first.id])
    Scrum::Setting.stubs(:pbi_status_ids).returns([@issue.status_id])
    Scrum::Setting.stubs(:spillover_target).returns('backlog')
  end

  def teardown
    Scrum::Setting.unstub(:pbi_tracker_ids)
    Scrum::Setting.unstub(:pbi_status_ids)
    Scrum::Setting.unstub(:spillover_target)
    Scrum::Setting.unstub(:spillover_mode)
    @issue.update_columns(:sprint_id => nil)
    Sprint.where(:project_id => @project.id, :name => ['Close sprint', 'Close backlog']).destroy_all
  end

  def make_backlog
    Sprint.create!(:name => 'Close backlog', :project => @project, :user => User.find(1),
                   :is_product_backlog => true, :status => 'open')
  end

  def test_manual_mode_refuses_to_close_a_sprint_with_open_issues
    Scrum::Setting.stubs(:spillover_mode).returns('manual')

    patch :update, :params => { :id => @sprint.id, :sprint => { :status => 'closed' } }

    assert_response :success
    assert_equal 'open', @sprint.reload.status
    assert_equal @sprint.id, @issue.reload.sprint_id, 'the issue must stay in its sprint when the close is refused'
    assert_match I18n.t(:error_sprint_close_open_issues, :count => 1), @response.body
  end

  def test_automatic_mode_spills_over_then_closes
    Scrum::Setting.stubs(:spillover_mode).returns('automatic')
    backlog = make_backlog

    patch :update, :params => { :id => @sprint.id, :sprint => { :status => 'closed' } }

    assert_equal 'closed', @sprint.reload.status
    assert_equal backlog.id, @issue.reload.sprint_id, 'unfinished work must move out before the close'
  end
end
