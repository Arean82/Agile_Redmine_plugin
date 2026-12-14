# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The global board is a roll-up across active sprints, and it is a working board:
# every card carries its own allowed statuses, every column is a drop target with
# the status id the JS reads, and WIP limits apply here as they do on a sprint.
class GlobalBoardTest < Redmine::ControllerTest
  tests ScrumController

  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :enabled_modules, :enumerations, :sprints

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @sprint = Sprint.where(:project_id => @project.id, :is_product_backlog => false,
                           :status => 'open').first ||
              Sprint.create!(:name => 'Global Board Sprint', :project => @project, :status => 'open',
                             :sprint_start_date => Date.today, :sprint_end_date => Date.today + 14)
    @task = Issue.find(2)
    @task.update_columns(:sprint_id => @sprint.id, :status_id => 1)
  end

  def card
    css_select("div#global_card_#{@task.id}").first
  end

  def column
    css_select("div#global_sprint_#{@sprint.id}_status_1").first
  end

  def test_card_declares_allowed_statuses_and_is_draggable
    get :global_board

    assert_response :success
    assert_not_nil card
    assert_equal 'true', card['draggable']
    assert card['data-allowed-status-ids'].present?,
           'a draggable card must declare the statuses it may move to'
    assert_equal @task.id.to_s, card['data-issue-id']
    assert_equal @project.id.to_s, card['data-project-id']
    assert_equal @sprint.id.to_s, card['data-sprint-id']
  end

  def test_card_carries_the_swimlane_keys
    get :global_board

    assert card.key?('data-lane-assignee')
    assert card.key?('data-lane-priority')
  end

  def test_column_is_a_drop_target_with_status_and_wip_limit
    get :global_board

    assert_response :success
    assert_not_nil column
    assert_equal '1', column['data-status-id']
    assert column.key?('data-wip-limit')
    assert_equal 'global_sprint_' + @sprint.id.to_s + '_status_1', column['id']
  end

  def test_swimlane_selector_offers_the_three_dimensions
    get :global_board

    assert_select '#global-swimlane-select option', 3
    assert_select '#global-swimlane-select option[value=""]', 1
    assert_select '#global-swimlane-select option[value=assignee]', 1
    assert_select '#global-swimlane-select option[value=priority]', 1
  end

  def test_exceeded_wip_limit_flags_the_column
    Issue.find(3).update_columns(:sprint_id => @sprint.id, :status_id => 1)
    Scrum::Setting.stubs(:wip_limit_for).returns(1)

    get :global_board
    Scrum::Setting.unstub(:wip_limit_for)

    assert_response :success
    assert_select "div#global_sprint_#{@sprint.id}_status_1.scrum-wip-exceeded"
  end

  def test_read_only_role_gets_neither_draggable_cards_nor_allowed_statuses
    # Redmine's Reporter role holds edit_issues, so build a read-only role.
    role = Role.create!(:name => 'Scrum reader')
    role.add_permission!(:view_issues, :view_sprint_board)
    Member.find_by(:project_id => @project.id, :user_id => 3).role_ids = [role.id]
    @request.session[:user_id] = 3

    get :global_board

    assert_response :success
    assert_select "div#global_card_#{@task.id}", 1
    assert_nil css_select("div#global_card_#{@task.id}[draggable=true]").first
    assert_equal '[]', css_select("div#global_card_#{@task.id}").first['data-allowed-status-ids']
  end
end
