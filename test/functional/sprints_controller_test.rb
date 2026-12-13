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
