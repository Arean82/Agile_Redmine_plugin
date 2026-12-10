# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require_dependency 'issue_query'

module Scrum
  module IssueQueryPatch
    def self.included(base)
      base.prepend(InstanceMethods)
      base.class_eval do
        self.available_columns << QueryColumn.new(:sprint,
                                                  :sortable => lambda {Sprint.fields_for_order_statement},
                                                  :groupable => true)
        self.available_columns << QueryColumn.new(:position,
                                                  :sortable => "#{Issue.table_name}.position")
      end
    end

    module InstanceMethods
      def initialize_available_filters
        filters = super
        if project
          sprints = project.sprints_and_product_backlogs
          if sprints.any?
            add_available_filter 'sprint_id',
                                 :type => :list_optional,
                                 :values => sprints.sort.collect{|s| [s.name, s.id.to_s]}
            add_available_filter 'position',
                                 :type => :integer
            add_associations_custom_fields_filters :sprint
          end
        end
        filters
      end
    end

  end
end

