# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# End-to-end over HTTP: the same call the drag handler and the keyboard handler
# make. A browser-level system test is deliberately not used — Redmine's own
# system suite does not run reliably in the build environment (Chrome/CDP
# failures), and a test that cannot be executed proves nothing.
class ScrumBoardFlowTest < Redmine::IntegrationTest

  # IntegrationTest does not inherit the fixture path that the plugin helper
  # registers on ActiveSupport::TestCase, so add it here as well.
  plugin_fixtures = File.expand_path('../fixtures', __dir__)
  self.fixture_paths += [plugin_fixtures] unless fixture_paths.include?(plugin_fixtures)

  fixtures :projects, :users, :issues, :issue_statuses, :trackers, :enumerations,
           :enabled_modules, :sprints, :sprint_efforts, :pending_efforts, :members,
           :member_roles, :roles, :issue_statuses

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    @sprint = sprints(:scrum_sprint_open)
    @task = issues(:issues_002)
    @pbi = issues(:issues_001)
    @pbi.update_columns(:sprint_id => @sprint.id, :tracker_id => 1, :status_id => 1)
    @task.update_columns(:sprint_id => @sprint.id, :tracker_id => 2, :status_id => 1,
                         :parent_id => @pbi.id)
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([1])
    Scrum::Setting.stubs(:pbi_status_ids).returns([1, 2, 3])
    Scrum::Setting.stubs(:task_tracker_ids).returns([2])
    Scrum::Setting.stubs(:task_status_ids).returns([1, 2])
  end

  def test_board_renders_with_grid_semantics_and_focusable_cards
    log_user('admin', 'admin')
    get "/sprints/#{@sprint.id}"

    assert_response :success
    assert_select 'table.sprint-board[role=grid]'
    assert_select "table#task_#{@task.id}[tabindex=0][aria-label]"
  end

  def test_moving_a_card_through_the_endpoint_persists_the_status
    log_user('admin', 'admin')
    get "/sprints/#{@sprint.id}"
    assert_select "td#pbi_#{@pbi.id}_status_1 table#task_#{@task.id}"

    post "/projects/#{@project.id}/sprints/change_issue_status",
         :params => {:task => "task_#{@task.id}", :status => 2, :format => 'js'}

    assert_response :success
    assert_equal 2, @task.reload.status_id

    get "/sprints/#{@sprint.id}"
    assert_select "td#pbi_#{@pbi.id}_status_2 table#task_#{@task.id}"
    assert_select "td#pbi_#{@pbi.id}_status_1 table#task_#{@task.id}", :count => 0
  end

  def test_blocking_wip_policy_refuses_the_move_and_keeps_the_status
    log_user('admin', 'admin')
    # one task already sits in the target column, so a limit of 1 is reached
    other = Issue.new(:project => @project, :tracker_id => 2, :status_id => 2,
                      :subject => 'already in the column', :author => User.find(1),
                      :priority => IssuePriority.first, :parent_issue_id => @pbi.id)
    other.save!
    other.update_columns(:sprint_id => @sprint.id)

    Scrum::Setting.stubs(:wip_limit_for).returns(1)
    Scrum::Setting.stubs(:wip_limit_blocks?).returns(true)

    post "/projects/#{@project.id}/sprints/change_issue_status",
         :params => {:task => "task_#{@task.id}", :status => 2, :format => 'js'}

    assert_equal 1, @task.reload.status_id, 'a blocking WIP policy must refuse the move'
  ensure
    Scrum::Setting.unstub(:wip_limit_for)
    Scrum::Setting.unstub(:wip_limit_blocks?)
    other&.destroy
  end

  def test_live_region_for_announcements_is_present
    log_user('admin', 'admin')
    get "/sprints/#{@sprint.id}"

    assert_select '#scrum-announcer[aria-live=polite]'
  end

end
