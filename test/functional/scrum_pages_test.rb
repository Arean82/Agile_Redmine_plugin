# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Covers the pages and API endpoints that had no test: the global board, the
# retrospective round trip, roadmap, epics, quick notes, spillover and the
# product backlog JSON endpoints.
module ScrumPagesHelpers

  def enable_scrum_module
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
  end

  def login_as_admin
    @request.session[:user_id] = 1
  end

  def authenticate_with_api_key
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => users(:users_001), :action => 'api')
  end

  def stub_scrum_settings
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([1])
    Scrum::Setting.stubs(:pbi_status_ids).returns([1, 2, 3])
    Scrum::Setting.stubs(:task_tracker_ids).returns([2])
    Scrum::Setting.stubs(:task_status_ids).returns([1, 2])
    Scrum::Setting.stubs(:spillover_mode).returns('manual')
    Scrum::Setting.stubs(:spillover_target).returns('next_sprint')
  end

  # update_column skips callbacks: saving an Issue here would fire hooks from
  # other plugins installed in the test environment, and the core Project
  # callbacks are not needed to arrange the data.
  def put_issue_in_sprint(issue, sprint)
    issue.update_column(:sprint_id, sprint.id)
  end

  # The stubbed settings declare tracker 1 as the PBI tracker, so an issue has
  # to carry that tracker to be part of the backlog.
  def make_pbi(issue, sprint)
    issue.update_columns(:sprint_id => sprint.id, :tracker_id => 1, :status_id => 1)
  end

  # `assigns` was extracted to the rails-controller-testing gem, which this
  # plugin's CI bundle does not include. Reading the controller's instance
  # variables keeps the tests identical in meaning without adding a dependency.
  def scrum_assigns(name)
    @controller.instance_variable_get("@#{name}")
  end

end

class SprintPagesTest < Redmine::ControllerTest
  tests SprintsController
  include ScrumPagesHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers, :enumerations,
           :enabled_modules, :sprints, :sprint_efforts, :pending_efforts,
           :sprint_retrospectives

  def setup
    @project = projects(:projects_001)
    enable_scrum_module
    login_as_admin
    @sprint = sprints(:scrum_sprint_open)
    @backlog = sprints(:scrum_product_backlog)
    stub_scrum_settings
  end

  def test_retrospective_page_renders
    get :retrospective, :params => {:id => @sprint.id}
    assert_response :success
  end

  def test_save_retrospective_persists_the_three_panels
    post :save_retrospective, :params => {
      :id => @sprint.id,
      :went_well => 'Shipped the board',
      :didnt_go_well => 'Late reviews',
      :action_items => 'Review on Wednesdays'
    }
    assert_response :redirect

    saved = SprintRetrospective.for_sprint(@sprint.id)
    refute_nil saved
    assert_equal 'Shipped the board', saved.went_well
    assert_equal 'Late reviews', saved.didnt_go_well
    assert_equal 'Review on Wednesdays', saved.action_items
    assert_equal 'Redmine Admin', saved.updated_by
  end

  def test_save_retrospective_updates_the_existing_row
    SprintRetrospective.record!(@sprint.id, {:went_well => 'first'}, User.find(1))
    post :save_retrospective, :params => {:id => @sprint.id, :went_well => 'second'}
    assert_response :redirect
    assert_equal 1, SprintRetrospective.where(:sprint_id => @sprint.id).count
    assert_equal 'second', SprintRetrospective.for_sprint(@sprint.id).went_well
  end

  def test_roadmap_page_renders
    get :roadmap, :params => {:id => @sprint.id}
    assert_response :success
  end

  def test_stats_page_renders
    put_issue_in_sprint(issues(:issues_001), @sprint)
    get :stats, :params => {:id => @sprint.id}
    assert_response :success
    assert_select 'h3', :text => I18n.t(:label_velocity_cycle_time_heading)
  end

  def test_board_header_exposes_translatable_strings
    get :show, :params => {:id => @sprint.id}
    assert_response :success
    assert_select '.scrum-board-header[data-scrum-text-quick-note]'
    assert_select '.scrum-board-header[data-scrum-text-add-note]'
    assert_select '.scrum-board-header[data-scrum-text-note-added]'
  end

  def test_board_cards_offer_selection_and_the_context_menu
    make_pbi(issues(:issues_001), @sprint)

    get :show, :params => {:id => @sprint.id}

    assert_response :success
    assert_select 'form#scrum-board-form[data-cm-url]'
    assert_select 'input[name=?]', 'ids[]'
    assert_select 'input.toggle-selection'
    assert_select 'a.js-contextmenu'
    assert_select '.hascontextmenu'
  end

  def test_board_is_paginated
    @sprint.pbis.length
    get :show, :params => {:id => @sprint.id}
    assert_response :success
    assert_not_nil scrum_assigns(:board_paginator)
    assert_equal scrum_assigns(:board_pbi_count), scrum_assigns(:board_pbis).to_a.size + scrum_assigns(:board_paginator).offset
  end

  def test_board_csv_honours_the_export_limit_and_localised_headers
    Setting.issues_export_limit = 1
    put_issue_in_sprint(issues(:issues_001), @sprint)
    put_issue_in_sprint(issues(:issues_002), @sprint)

    get :show, :params => {:id => @sprint.id, :format => 'csv'}
    assert_response :success

    rows = response.body.split("\n").reject(&:empty?)
    assert_equal 2, rows.size, 'one header row plus one issue, capped by the export limit'
    assert_includes rows.first, I18n.t(:field_subject)
  ensure
    Setting.issues_export_limit = 500
  end

  def test_board_exports_csv
    put_issue_in_sprint(issues(:issues_001), @sprint)
    get :show, :params => {:id => @sprint.id, :format => 'csv'}
    assert_response :success
    assert_match 'text/csv', response.content_type
    assert_includes response.body, I18n.t(:field_subject)
  end

  def test_board_exports_pdf
    put_issue_in_sprint(issues(:issues_001), @sprint)
    get :show, :params => {:id => @sprint.id, :format => 'pdf'}
    assert_response :success
    assert_equal 'application/pdf', response.content_type
    assert response.body.start_with?('%PDF'), 'response is not a PDF document'
  end

  def test_board_rows_group_tasks_under_their_status
    pbi = issues(:issues_001)
    task = issues(:issues_002)
    pbi.update_columns(:sprint_id => @sprint.id, :tracker_id => 1, :status_id => 1)
    task.update_columns(:sprint_id => @sprint.id, :tracker_id => 2, :status_id => 1,
                        :parent_id => pbi.id)

    get :show, :params => {:id => @sprint.id, :format => 'pdf'}
    rows = @controller.send(:sprint_board_rows)
    assert rows.any?, 'the board export must contain rows'
    statuses = rows.map(&:first).uniq
    assert statuses.all? { |name| IssueStatus.task_statuses.map(&:name).include?(name) },
           'every row must sit in a board column'
    task_row = rows.detect { |row| row[2] == task.subject }
    assert_not_nil task_row, 'the task must appear'
    assert_equal pbi.subject, task_row[1], 'the task row must name its parent PBI'
  end

  def test_stats_export_csv_and_pdf
    put_issue_in_sprint(issues(:issues_001), @sprint)
    get :stats, :params => {:id => @sprint.id, :format => 'csv'}
    assert_response :success
    assert_match 'text/csv', response.content_type

    get :stats, :params => {:id => @sprint.id, :format => 'pdf'}
    assert_response :success
    assert_equal 'application/pdf', response.content_type
    assert response.body.start_with?('%PDF')
  end

  def test_retrospective_export_csv_and_pdf
    SprintRetrospective.record!(@sprint.id, {'went_well' => 'Deployed on time'}, User.find(1))
    get :retrospective, :params => {:id => @sprint.id, :format => 'csv'}
    assert_response :success
    assert_includes response.body, 'Deployed on time'

    get :retrospective, :params => {:id => @sprint.id, :format => 'pdf'}
    assert_response :success
    assert_equal 'application/pdf', response.content_type
  end

  def test_epics_is_paginated
    get :epics, :params => {:id => @sprint.id}
    assert_response :success
    assert_not_nil scrum_assigns(:epic_paginator)
  end

  def test_epics_page_renders
    put_issue_in_sprint(issues(:issues_001), @sprint)
    get :epics, :params => {:id => @sprint.id}
    assert_response :success
  end

  def test_quick_note_accepts_api_keys
    authenticate_with_api_key
    issue = issues(:issues_001)
    put_issue_in_sprint(issue, @sprint)

    post :quick_note, :params => {:format => 'json', :key => @token.value,
                                  :issue_id => issue.id, :notes => 'note from the board'}

    assert_response :success
    assert_equal 'ok', JSON.parse(response.body)['status']
    assert_includes issue.reload.journals.last.notes, 'note from the board'
  end

  def test_quick_note_is_registered_for_api_auth
    assert_includes SprintsController.accept_api_auth_actions, :quick_note
  end

  def test_spillover_moves_unfinished_pbis_to_the_target
    issue = issues(:issues_001)
    put_issue_in_sprint(issue, @sprint)

    post :spillover, :params => {:id => @sprint.id}

    assert_response :redirect
    refute_equal @sprint.id, issue.reload.sprint_id
  end

end

class ProductBacklogJsonTest < Redmine::ControllerTest
  tests ProductBacklogController
  include ScrumPagesHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers, :enumerations,
           :enabled_modules, :sprints, :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    enable_scrum_module
    authenticate_with_api_key
    @backlog = sprints(:scrum_product_backlog)
    stub_scrum_settings
  end

  def test_show_json_lists_the_backlog
    issue = issues(:issues_001)
    make_pbi(issue, @backlog)

    get :show, :params => {:id => @backlog.id, :format => 'json', :key => @token.value}

    assert_response :success
    payload = JSON.parse(response.body).fetch('product_backlog')
    assert_equal @backlog.id, payload['id']
    assert_equal @project.id, payload['project_id']
    assert payload.key?('total_story_points')
    assert_kind_of Array, payload['pbis']
  end

  def test_show_pdf_exports_the_backlog
    make_pbi(issues(:issues_001), @backlog)
    get :show, :params => {:id => @backlog.id, :format => 'pdf', :key => @token.value}
    assert_response :success
    assert_equal 'application/pdf', response.content_type
    assert response.body.start_with?('%PDF'), 'response is not a PDF document'
  end

  def test_show_csv_exports_the_backlog
    make_pbi(issues(:issues_001), @backlog)
    get :show, :params => {:id => @backlog.id, :format => 'csv', :key => @token.value}
    assert_response :success
    assert_match 'text/csv', response.content_type
    assert_includes response.body, I18n.t(:label_story_points)
  end

  def test_sort_json_reorders_the_backlog
    first = issues(:issues_001)
    second = issues(:issues_002)
    make_pbi(first, @backlog)
    make_pbi(second, @backlog)

    post :sort, :params => {:id => @backlog.id, :format => 'json', :key => @token.value,
                            :pbi => [second.id, first.id]}

    assert_response :success
    assert_equal [], JSON.parse(response.body)
    assert_equal 1, second.reload.position
    assert_equal 2, first.reload.position
  end

  def test_sort_json_without_order_param_does_not_raise
    make_pbi(issues(:issues_001), @backlog)

    post :sort, :params => {:id => @backlog.id, :format => 'json', :key => @token.value}

    assert_response :success
    assert_equal [], JSON.parse(response.body)
  end

end

class GlobalBoardTest < Redmine::ControllerTest
  tests ScrumController
  include ScrumPagesHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers, :enumerations,
           :enabled_modules, :sprints, :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    enable_scrum_module
    stub_scrum_settings
  end

  def test_global_board_shows_nothing_to_an_anonymous_visitor
    get :global_board
    assert_response :success
    assert_equal [], scrum_assigns(:sprints)
  end

  def test_global_board_lists_open_sprints_of_visible_projects
    login_as_admin
    get :global_board
    assert_response :success
    assert_not_nil scrum_assigns(:sprints)
    assert_includes scrum_assigns(:sprints).map(&:id), sprints(:scrum_sprint_open).id
  end

  def test_project_stats_page_lists_technical_work
    login_as_admin
    get :stats, :params => { :project_id => @project.identifier }

    assert_response :success
    assert_select '#technical-work'
    assert_select '#technical-work-pairing'
    technical = scrum_assigns(:technical_work)
    assert_not_nil technical
    assert technical.key?(:spike)
    assert technical.key?(:refactor)
    assert technical.key?(:pairing)
  end

end
