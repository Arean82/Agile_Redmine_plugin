# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require_dependency "issue_status"

module Scrum
  module IssueStatusPatch
    def self.included(base)
      base.class_eval do

        # A board with no configured status list used to render zero columns,
        # because the shipped defaults are empty. When nothing is configured the
        # open statuses are used instead, so a fresh install has a usable board
        # without touching the settings page first.
        def self.task_statuses
          configured_statuses(Scrum::Setting.task_status_ids) ||
            IssueStatus.where(:is_closed => false).order("position ASC")
        end

        def self.pbi_statuses
          configured_statuses(Scrum::Setting.pbi_status_ids) ||
            IssueStatus.where(:is_closed => false).order("position ASC")
        end

        def self.configured_statuses(ids)
          ids.any? ? IssueStatus.where(:id => ids).order("position ASC") : nil
        end

        def self.status_list_configured?
          Scrum::Setting.task_status_ids.any? and Scrum::Setting.pbi_status_ids.any?
        end

        def self.closed_status_ids
          IssueStatus.where(:is_closed => true).collect{|status| status.id}
        end

      end
    end
  end
end
