# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Guards the bug where routed actions had no permission mapping and were
# therefore denied to every non-admin user while still being linked in the UI.
class ScrumPermissionsTest < ActiveSupport::TestCase

  # Actions that deliberately rely on a core Redmine permission check
  # (add_issues, edit_issues, log_time) instead of a plugin permission.
  EXEMPT = {
    'scrum' => %w(new_pbi create_pbi new_task create_task move_to_last_sprint
                  move_not_closed_pbis_to_last_sprint move_to_product_backlog
                  new_time_entry create_time_entry global_board),
    # Global pages: login-only, and they filter their output per permission.
    'agile_overview' => %w(index),
    'agile_portfolio' => %w(index update_status),
    # Personal saved views: login only, every record scoped to its owner.
    'scrum_board_queries' => %w(index create update destroy),
    # Saved chart views are personal data, like the saved board views.
    'agile_chart_queries' => %w(index create update destroy),
    'agile_program' => %w(index),
    # Ticking a Definition of Done line is an issue edit (edit_issues).
    'agile_dod_checks' => %w(update),
    # Inbound build results authenticate with the shared ci_token setting, not a
    # user account.
    'agile_ci_statuses' => %w(create),
    # Ticking a Definition of Ready line is an issue edit (edit_issues).
    'agile_dor_checks' => %w(update),
    # The timeline API checks the login and filters every issue through Issue.visible.
    'agile_timeline' => %w(index),
    # The manual window is login only.
    'agile_manual' => %w(show),
    # The MCP endpoint authenticates with the generated mcp_token setting, not a
    # user account, and answers read-only tools only.
    'agile_mcp' => %w(handle show)
  }.freeze

  CONTROLLERS = {
    'sprints' => SprintsController,
    'scrum' => ScrumController,
    'product_backlog' => ProductBacklogController,
    'agile_wbs' => AgileWbsController,
    'agile_gantt' => AgileGanttController,
    'agile_kanban' => AgileKanbanController,
    'agile_kanban_boards' => AgileKanbanBoardsController,
    'agile_overview' => AgileOverviewController,
    'agile_portfolio' => AgilePortfolioController,
    'scrum_board_queries' => ScrumBoardQueriesController,
    'agile_program' => AgileProgramController,
    'agile_methodology' => AgileMethodologyController,
    'agile_dod_items' => AgileDodItemsController,
    'agile_pair_sessions' => AgilePairSessionsController,
    'agile_dod_checks' => AgileDodChecksController,
    'agile_ci_statuses' => AgileCiStatusesController,
    'agile_lean' => AgileLeanController,
    'agile_xp' => AgileXpController,
    'agile_sprints' => AgileSprintsController,
    'agile_data' => AgileDataController,
    'agile_timeline' => AgileTimelineController,
    'agile_progress' => AgileProgressController,
    'agile_retro_actions' => AgileRetroActionsController,
    'agile_dor_items' => AgileDorItemsController,
    'agile_dor_checks' => AgileDorChecksController,
    'agile_version_burndown' => AgileVersionBurndownController,
    'agile_issue_history' => AgileIssueHistoryController,
    'agile_manual' => AgileManualController,
    'agile_mcp' => AgileMcpController,
    'agile_chart_queries' => AgileChartQueriesController
  }.freeze

  # The project settings tabs are filtered with allowed_to?(tab[:action]), and an
  # action that is not a registered permission denies the tab to every non-admin.
  def test_project_settings_tabs_use_a_registered_permission
    source = File.read(File.expand_path('../../../lib/scrum/projects_helper_patch.rb', __FILE__))
    actions = source.scan(/:action => :([a-z_0-9]+)/).flatten.uniq

    assert_not_empty actions
    actions.each do |action|
      assert_not_nil Redmine::AccessControl.permission(action.to_sym),
                     "the project settings tabs use :#{action}, which is not a registered permission, " \
                     'so only administrators can see them'
    end
  end

  def test_every_public_action_is_mapped_to_a_permission
    mapped = Redmine::AccessControl.permissions.each_with_object([]) do |permission, list|
      list.concat(permission.actions.map { |action| action.to_s })
    end

    unmapped = []
    CONTROLLERS.each do |controller, klass|
      exempt = EXEMPT.fetch(controller, [])
      plugin_actions(klass).each do |action|
        next if exempt.include?(action)
        unmapped << "#{controller}##{action}" unless mapped.include?("#{controller}/#{action}")
      end
    end

    assert_equal [], unmapped.sort, "These actions have no permission mapping and will 403 for non-admins"
  end

  # Public methods defined by the controller itself or by one of its Scrum
  # concerns; excludes every inherited Redmine action.
  def plugin_actions(klass)
    concerns = klass.ancestors.select { |ancestor| ancestor.to_s.start_with?('Scrum::') }
    (klass.public_instance_methods(false) + concerns.flat_map { |concern| concern.public_instance_methods(false) }).
      map(&:to_s).uniq.sort
  end

  def test_documented_feature_actions_map_to_the_expected_permissions
    expectations = {
      :view_sprint_board => %w(sprints/retrospective sprints/roadmap sprints/epics scrum/pbi_tasks),
      :edit_sprint_board => %w(sprints/save_retrospective sprints/quick_note),
      :view_sprint_burndown => %w(sprints/burndown_data),
      :view_sprint_stats => %w(sprints/user_stats)
    }
    expectations.each do |permission_name, actions|
      permission = Redmine::AccessControl.permission(permission_name)
      refute_nil permission, "Missing permission #{permission_name}"
      mapped = permission.actions.map { |action| action.to_s }
      actions.each do |action|
        assert_includes mapped, action, "#{action} is not mapped to #{permission_name}"
      end
    end
  end

  def test_quick_note_is_a_public_action
    assert_includes plugin_actions(SprintsController), 'quick_note',
                    'quick_note must not be declared after private'
  end

  def test_no_burndown_graph_action_is_routed
    actions = Rails.application.routes.routes.map { |route| route.defaults[:action].to_s }.uniq
    refute_includes actions, 'burndown_graph',
                    'burndown_graph has no controller action and must not be routed'
  end

end
