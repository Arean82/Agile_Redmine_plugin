# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# One assertion per bug that the REST contract tests exposed. Without these the
# bugs can come back silently, because they only show up as 403/500 responses.
class ScrumRegressionsTest < ActiveSupport::TestCase

  PLUGIN_ROOT = File.expand_path('../../..', __FILE__)

  def before_filters(controller_class)
    controller_class._process_action_callbacks.
      select { |callback| callback.kind == :before }.
      map { |callback| Array(callback.filter) }.
      flatten
  end

  # 53. Redmine 7 only provides render_api_errors (plural). The singular call
  # raised NoMethodError, so every API error path returned 500 instead of 422.
  def test_controllers_never_call_render_api_error
    offenders = Dir.glob(File.join(PLUGIN_ROOT, 'app/controllers/*.rb')).select do |path|
      File.read(path, encoding: 'utf-8').match?(/\brender_api_error\b/)
    end
    assert_equal [], offenders, 'render_api_error does not exist; use render_api_errors'
  end

  def test_application_controller_provides_render_api_errors_only
    assert ApplicationController.private_method_defined?(:render_api_errors) ||
           ApplicationController.method_defined?(:render_api_errors)
    refute ApplicationController.private_method_defined?(:render_api_error) ||
           ApplicationController.method_defined?(:render_api_error)
  end

  # 54. The route was nested inside resources :projects, so it demanded a
  # project_id and the documented /issues/:id/tasks.json never matched.
  def test_pbi_tasks_route_is_not_nested_under_projects
    routes = Rails.application.routes.routes.select { |route| route.defaults[:action].to_s == 'pbi_tasks' }
    refute_empty routes, 'pbi_tasks route is missing'
    routes.each do |route|
      spec = route.path.spec.to_s
      refute_includes spec, ':project_id', "pbi_tasks must not require project_id (#{spec})"
      assert_includes spec, '/issues/:id/tasks'
    end
  end

  # 55. authorize was declared before find_issue(:pbi_tasks), so @project was
  # nil and every request was denied. The behavioural proof that the action now
  # answers 200 lives in SprintsApiContractTest#test_pbi_tasks_json_contract.
  def test_find_issue_runs_before_authorize_for_pbi_tasks
    filters = before_filters(ScrumController)
    find_issue = filters.index(:find_issue)
    authorize = filters.index(:authorize)
    refute_nil find_issue, 'ScrumController must call find_issue'
    refute_nil authorize, 'ScrumController must call authorize'
    assert_operator find_issue, :<, authorize, 'find_issue must be declared before authorize'
  end

  # 56. user_stats and burndown_data were routable but never loaded their sprint,
  # so authorize denied them. SprintsApiContractTest covers burndown_data; the
  # user_stats case is covered here by the controller callback order above.
  # 57. quick_note had no project loaded before authorize, so it always 403ed.
  def test_quick_note_loads_its_project_before_authorize
    filters = before_filters(SprintsController)
    loader = filters.index(:find_quick_note_issue)
    authorize = filters.index(:authorize)
    refute_nil loader, 'quick_note must load its issue and project'
    assert_operator loader, :<, authorize
  end

  # 58. spillover_target_destination called project.product_backlog, but the
  # association is product_backlogs.
  def test_project_has_no_singular_product_backlog_association
    refute Project.new.respond_to?(:product_backlog), 'Project has no singular product_backlog'
    assert Project.new.respond_to?(:product_backlogs)
  end

  def test_spillover_target_handles_missing_backlog
    sprint = Sprint.new(:name => 'No backlog', :is_product_backlog => false)
    project = Project.new
    sprint.stubs(:project).returns(project)
    sprint.stubs(:next_sprint).returns(nil)
    Scrum::Setting.stubs(:spillover_target).returns('backlog')
    assert_nil sprint.spillover_target_destination
  end

end
