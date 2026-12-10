# encoding: UTF-8

# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# Load the Redmine helper
require File.expand_path(File.dirname(__FILE__) + '/../../../test/test_helper')

# Make the plugin fixtures loadable. Redmine's own test helper only registers
# test/fixtures of the core application.
plugin_fixture_path = File.expand_path('fixtures', __dir__)
if Dir.exist?(plugin_fixture_path) && !ActiveSupport::TestCase.fixture_paths.include?(plugin_fixture_path)
  ActiveSupport::TestCase.fixture_paths << plugin_fixture_path
end
