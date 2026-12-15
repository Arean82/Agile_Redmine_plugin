# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Multiple boards per project: listing, creating, opening, and managing the
# columns that make a board a board.
class AgileKanbanBoardsTest < Redmine::ControllerTest
  tests AgileKanbanBoardsController

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enabled_modules, :enumerations

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:kanban)
    @project.reload
    @board = ScrumBoard.create!(:project => @project, :name => 'Team A')
  end

  def test_index_lists_the_project_boards
    get :index, :params => { :project_id => @project.identifier }

    assert_response :success
    assert_select 'a', :text => 'Team A'
  end

  def test_show_renders_columns_from_the_board
    ScrumBoardColumn.create!(:scrum_board => @board, :status_id => 1, :wip_limit => 2,
                             :policy => 'Finish first')

    get :show, :params => { :project_id => @project.identifier, :id => @board.id }

    assert_response :success
    assert_select "div#kb_col_1[data-status-id=1][data-wip-limit=2]"
    assert_select '.scrum-column-policy', :text => 'Finish first'
  end

  def test_show_falls_back_to_task_statuses_without_columns
    get :show, :params => { :project_id => @project.identifier, :id => @board.id }

    assert_response :success
    assert_select 'div.agile-kanban-col', IssueStatus.task_statuses.size
  end

  def test_create_adds_a_board
    post :create, :params => { :project_id => @project.identifier, :name => 'Team B' }

    assert_response :success
    payload = JSON.parse(response.body)
    assert payload['ok']
    assert_not_nil ScrumBoard.find_by(:project_id => @project.id, :name => 'Team B')
  end

  def test_create_rejects_a_duplicate_name
    post :create, :params => { :project_id => @project.identifier, :name => 'Team A' }

    assert_response :unprocessable_entity
  end

  def test_column_crud
    post :create_column, :params => { :project_id => @project.identifier, :id => @board.id,
                                      :status_id => 1, :wip_limit => 3, :policy => 'Rule' }
    assert_response :success
    column_id = JSON.parse(response.body)['column']['id']

    patch :update_column, :params => { :project_id => @project.identifier, :id => @board.id,
                                       :column_id => column_id, :policy => 'New rule' }
    assert_response :success
    assert_equal 'New rule', ScrumBoardColumn.find(column_id).policy

    delete :destroy_column, :params => { :project_id => @project.identifier, :id => @board.id,
                                         :column_id => column_id }
    assert_response :success
    assert_nil ScrumBoardColumn.find_by(:id => column_id)
  end

  def test_unknown_column_is_not_found
    patch :update_column, :params => { :project_id => @project.identifier, :id => @board.id,
                                       :column_id => 999_999, :policy => 'x' }

    assert_response :not_found
  end

  def test_board_of_another_project_is_not_found
    other = Project.find(2)
    other.enable_module!(:kanban)
    foreign = ScrumBoard.create!(:project => other, :name => 'Theirs')

    get :show, :params => { :project_id => @project.identifier, :id => foreign.id }

    assert_response :not_found
  end

  def test_api_lists_boards
    Setting.rest_api_enabled = '1'
    token = Token.create!(:user => User.find(1), :action => 'api')

    get :index, :params => { :project_id => @project.identifier, :format => 'json',
                             :key => token.value }

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal ['Team A'], (payload['boards'].map { |board| board['name'] })
  end

  def test_flow_page_draws_the_three_charts
    ScrumBoardColumn.create!(:scrum_board => @board, :status_id => 1, :wip_limit => 2)
    issue = Issue.create!(:project => @project, :author_id => 1, :tracker_id => 1,
                          :status_id => 1, :subject => 'Closed in range', :closed_on => Date.today)

    get :flow, :params => { :project_id => @project.identifier, :id => @board.id,
                            :from => (Date.today - 7).to_s, :to => Date.today.to_s }

    assert_response :success
    assert_select '#flow-throughput svg'
    assert_select '#flow-wip svg'
    assert_select '#flow-cfd'
    assert_select '#flow-control-chart svg'
    assert_select '#flow-series'
    assert_select '#flow-cycle'
    assert_not_nil issue
  end

  def test_flow_returns_json_metrics
    Setting.rest_api_enabled = '1'
    token = Token.create!(:user => User.find(1), :action => 'api')

    get :flow, :params => { :project_id => @project.identifier, :id => @board.id,
                            :format => 'json', :key => token.value }

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal @board.id, payload['board_id']
    assert payload['cycle_time'].key?('p50')
    assert payload['cycle_time'].key?('p85')
  end

  def test_column_stage_type_is_stored_and_returned
    post :create_column, :params => { :project_id => @project.identifier, :id => @board.id,
                                      :status_id => 2, :stage_type => 'waiting' }
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 'waiting', payload['column']['stage_type']
    column_id = payload['column']['id']
    assert ScrumBoardColumn.find(column_id).waiting?

    patch :update_column, :params => { :project_id => @project.identifier, :id => @board.id,
                                       :column_id => column_id, :stage_type => 'working' }
    assert_response :success
    assert_equal 'working', JSON.parse(response.body)['column']['stage_type']
  end

  def test_flow_metrics_include_closed_issues_whose_status_is_not_a_column
    Setting.rest_api_enabled = '1'
    token = Token.create!(:user => User.find(1), :action => 'api')
    ScrumBoardColumn.create!(:scrum_board => @board, :status_id => 1, :position => 1)
    closed_status = IssueStatus.where(:is_closed => true).first
    closed_issue = Issue.create!(:project_id => @project.id, :author_id => 1, :tracker_id => 1,
                                 :status_id => closed_status.id, :subject => 'Closed not on the board',
                                 :closed_on => Date.today)

    get :flow, :params => { :project_id => @project.identifier, :id => @board.id,
                            :format => 'json', :key => token.value,
                            :from => (Date.today - 3).to_s, :to => Date.today.to_s }

    assert_response :success
    payload = JSON.parse(response.body)
    closed_today = payload['throughput'].find { |row| row['date'] == Date.today.to_s }
    assert_not_nil closed_today
    assert_operator closed_today['count'], :>=, 1
  ensure
    Issue.where(:id => closed_issue&.id).destroy_all
  end

  def test_flow_json_reports_lean_metrics_for_a_lean_project
    Setting.rest_api_enabled = '1'
    token = Token.create!(:user => User.find(1), :action => 'api')
    ScrumBoardColumn.create!(:scrum_board => @board, :status_id => 1, :position => 1)
    ScrumBoardColumn.create!(:scrum_board => @board, :status_id => 2, :position => 2, :stage_type => 'waiting')
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'lean')

    get :flow, :params => { :project_id => @project.identifier, :id => @board.id,
                            :format => 'json', :key => token.value }

    assert_response :success
    payload = JSON.parse(response.body)
    %w[flow_efficiency wait_time wip_age rework forecast value_stream].each do |key|
      assert payload.key?(key), "lean flow JSON is missing #{key}"
    end
  ensure
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def test_board_filters_cards_by_newest_build_state
    ScrumBoardColumn.create!(:scrum_board => @board, :status_id => 1)
    failing = Issue.create!(:project => @project, :author_id => 1, :tracker_id => 1,
                            :status_id => 1, :subject => 'Failing build')
    passing = Issue.create!(:project => @project, :author_id => 1, :tracker_id => 1,
                            :status_id => 1, :subject => 'Passing build')
    AgileCiStatus.record!(failing.id, 'failed')
    AgileCiStatus.record!(passing.id, 'passed')

    get :show, :params => { :project_id => @project.identifier, :id => @board.id,
                            :ci_state => 'failed' }

    assert_response :success
    assert_select ".ak-card[data-issue-id=?]", failing.id.to_s
    assert_select ".ak-card[data-issue-id=?]", passing.id.to_s, :count => 0
    assert_select '.ak-card[data-issue-id=?] .scrum-ci-badge.scrum-ci-failed', failing.id.to_s
    assert_select '#ci-state-filter'
  ensure
    AgileCiStatus.where(:issue_id => [failing&.id, passing&.id].compact).delete_all
    [failing, passing].compact.each(&:destroy)
  end
end
