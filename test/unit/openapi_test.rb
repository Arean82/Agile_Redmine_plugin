require File.expand_path('../../test_helper', __FILE__)

# The OpenAPI document is the contract for the API: pin it against the real
# router, and pin every documented operation to an action that accepts an API
# key, so the document cannot advertise an endpoint a client cannot call.
class OpenapiTest < ActiveSupport::TestCase

  METHODS = %w(get post put delete patch).freeze

  def document
    @document ||= YAML.load_file(File.join(File.dirname(__FILE__), '..', '..', 'openapi', 'scrum.yml'))
  end

  def operations
    document['paths'].flat_map do |path, item|
      item.keys.select { |verb| METHODS.include?(verb) }.map { |verb| [verb, path] }
    end
  end

  def resolve(template)
    template.gsub('{project_id}', '1').gsub('{sprint_id}', '1')
            .gsub('{pbi_id}', '1').gsub('{baseline_id}', '1')
            .gsub('{issue_id}', '1').gsub('{version_id}', '1')
            .gsub('{position}', 'top').gsub('{id}', '1')
  end

  # Operations authenticated by their own shared secret rather than by a user's
  # API key: a pipeline reports build state with the ci_token setting.
  TOKEN_AUTHENTICATED = ['POST /agile/ci_status'].freeze

  def route_for(template, verb)
    Rails.application.routes.recognize_path(resolve(template), :method => verb.upcase.to_sym)
  end

  def test_document_is_well_formed
    assert_equal '3.0.3', document['openapi']
    assert operations.any?
  end

  def test_every_documented_operation_matches_a_route
    operations.each do |verb, template|
      begin
        route = route_for(template, verb)
        assert route[:controller].present?, "#{verb.upcase} #{template} resolves to no controller"
      rescue ActionController::RoutingError
        flunk "no route for #{verb.upcase} #{template}"
      end
    end
  end

  def test_every_documented_operation_accepts_an_api_key
    rejected = []
    operations.each do |verb, template|
      next if TOKEN_AUTHENTICATED.include?("#{verb.upcase} #{template}")

      begin
        route = route_for(template, verb)
        klass = "#{route[:controller].to_s.camelize}Controller".constantize
        unless klass.accept_api_auth.include?(route[:action].to_sym)
          rejected << "#{verb.upcase} #{template} -> #{route[:controller]}##{route[:action]}"
        end
      rescue ActionController::RoutingError, NameError
        next
      end
    end
    assert_equal [], rejected.sort, 'Documented operations that would reject an API key'
  end

  # Every action registered with accept_api_auth must appear in the document, so
  # an endpoint can never exist without being advertised.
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
    'agile_program' => AgileProgramController,
    'scrum_board_queries' => ScrumBoardQueriesController,
    'agile_methodology' => AgileMethodologyController,
    'agile_pair_sessions' => AgilePairSessionsController,
    'agile_dod_items' => AgileDodItemsController,
    'agile_ci_statuses' => AgileCiStatusesController,
    'agile_lean' => AgileLeanController,
    'agile_xp' => AgileXpController
  }.freeze

  def documented_actions
    operations.filter_map do |verb, template|
      route = route_for(template, verb)
      "#{route[:controller]}##{route[:action]}"
    rescue ActionController::RoutingError
      nil
    end.uniq
  end

  def test_every_action_registered_for_api_auth_is_documented
    documented = documented_actions
    missing = CONTROLLERS.flat_map do |name, klass|
      klass.accept_api_auth.map { |action| "#{name}##{action}" }
    end.reject { |key| documented.include?(key) }

    assert_equal [], missing.sort, 'API actions missing from openapi/scrum.yml'
  end

  def test_documents_the_actions_registered_for_api_auth
    documented = operations.map { |verb, path| [verb, path].join(' ') }.join("\n")
    assert_includes documented, '/sprints/{id}'
    assert_includes documented, '/sprints/quick_note'
    assert_includes documented, '/product_backlog/{id}'
    assert_includes documented, '/issues/{id}/poker_vote'
    assert_includes documented, '/projects/{project_id}/kanban'
  end

end
