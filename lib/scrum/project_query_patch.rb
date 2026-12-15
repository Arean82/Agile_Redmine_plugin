# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require_dependency 'project_query'

module Scrum
  # Adds the delivered-progress column to the project list, so the number the
  # portfolio card and the sidebar box show can also be a column there (and in the
  # CSV export, which renders the same query columns).
  module ProjectQueryPatch
    def self.included(base)
      base.class_eval do
        self.available_columns << QueryColumn.new(:agile_progress,
                                                  :caption => :label_project_progress)
      end
    end
  end
end
