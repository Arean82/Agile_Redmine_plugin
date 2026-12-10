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

# The redmine_full_text_search plugin is installed on some developer machines
# and absent in CI. Its mapper enqueues a job on every Issue and Project save,
# and that job creates a partition table which an ordinary test database never
# has, so every save raised `relation "fts_targets_default" does not exist`.
# The Scrum plugin has no dependency on full-text search, so the hook is
# neutralised when that table is missing. CI never defines the module and is
# unaffected.
if defined?(FullTextSearch::Mapper) &&
   !ActiveRecord::Base.connection.table_exists?(:fts_targets_default)
  FullTextSearch::Mapper.singleton_class.send(:define_method, :after_commit) { |_record| true }
end
