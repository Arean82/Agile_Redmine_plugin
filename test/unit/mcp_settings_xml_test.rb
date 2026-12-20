# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The XML hand-off of the MCP endpoint settings: a document another plugin or an
# AI client can read instead of three fields typed by hand.
class McpSettingsXmlTest < ActiveSupport::TestCase

  def render(overrides = {})
    Scrum::McpSettingsXml.render(
      :endpoint => overrides.fetch(:endpoint, 'https://redmine.example/agile_mcp'),
      :enabled => overrides.fetch(:enabled, true),
      :token => overrides.fetch(:token, 'abc123')
    )
  end

  def test_the_root_is_agile_mcp_version_1
    xml = render

    assert xml.start_with?('<?xml version="1.0" encoding="UTF-8"?>')
    assert_includes xml, '<agile-mcp version="1">'
    assert_includes xml, '</agile-mcp>'
  end

  def test_it_is_well_formed_xml
    document = Nokogiri::XML(render)

    assert_equal [], document.errors
    assert_equal 'agile-mcp', document.root.name
    assert_equal '1', document.root['version']
  end

  def test_it_carries_the_endpoint_the_switch_and_the_token
    xml = render(:enabled => false)

    assert_includes xml, '<enabled>0</enabled>'
    assert_includes xml, '<endpoint>https://redmine.example/agile_mcp</endpoint>'
    assert_includes xml, '<token>abc123</token>'
  end

  def test_it_lists_every_tool_of_the_endpoint
    xml = render

    Scrum::McpTools::TOOLS.each_key { |name| assert_includes xml, name }
  end

  def test_values_are_escaped
    xml = render(:token => 'a<b>&"c')

    assert_includes xml, '<token>a&lt;b&gt;&amp;&quot;c</token>'
    refute_includes xml, '<token>a<b>'
  end

end
