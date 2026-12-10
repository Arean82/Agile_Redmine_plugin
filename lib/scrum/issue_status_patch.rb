# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require_dependency "issue_status"

module Scrum
  module IssueStatusPatch
    def self.included(base)
      base.class_eval do

        def self.task_statuses
          IssueStatus.where(:id => Scrum::Setting.task_status_ids).order("position ASC")
        end

        def self.pbi_statuses
          IssueStatus.where(:id => Scrum::Setting.pbi_status_ids).order("position ASC")
        end

        def self.closed_status_ids
          IssueStatus.where(:is_closed => true).collect{|status| status.id}
        end

      end
    end
  end
end
