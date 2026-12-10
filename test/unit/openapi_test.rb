# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# The OpenAPI document is the contract for the API; pin it against the real
# router so it cannot describe an endpoint that no longer exists.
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

  def test_document_is_well_formed
    assert_equal '3.0.3', document['openapi']
    assert operations.any?
  end

  def test_every_documented_operation_matches_a_route
    operations.each do |verb, template|
      path = template.gsub('{project_id}', '1').gsub('{sprint_id}', '1')
                     .gsub('{pbi_id}', '1').gsub('{id}', '1')
      begin
        route = Rails.application.routes.recognize_path(path, :method => verb.upcase.to_sym)
        assert route[:controller].present?, "#{verb.upcase} #{template} resolves to no controller"
      rescue ActionController::RoutingError
        flunk "no route for #{verb.upcase} #{template}"
      end
    end
  end

  def test_documents_the_actions_registered_for_api_auth
    documented = operations.map { |verb, path| [verb, path].join(' ') }.join("\n")
    assert_includes documented, '/sprints/{id}'
    assert_includes documented, '/sprints/quick_note'
    assert_includes documented, '/product_backlog/{id}'
  end

end
