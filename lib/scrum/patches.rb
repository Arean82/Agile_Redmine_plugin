# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  # Applies the plugin's core patches.
  #
  # Redmine loads plugins after the initial Rails prepare pass, so registering
  # the patch list only in config.to_prepare would leave the first request (and
  # the whole test environment) unpatched. apply! is therefore called once at
  # load time and again from to_prepare for every class reload; each include is
  # guarded so repeated application is a no-op on the same class.
  module Patches

    PATCHES = {
      :ApplicationController => 'Scrum::SchedulerHook',
      :ApplicationHelper => 'Scrum::ApplicationHelperPatch',
      :CalendarsController => 'Scrum::CalendarsControllerPatch',
      :Issue => 'Scrum::IssuePatch',
      :IssueQuery => 'Scrum::IssueQueryPatch',
      :IssuesController => 'Scrum::IssuesControllerPatch',
      :IssueStatus => 'Scrum::IssueStatusPatch',
      :Journal => 'Scrum::JournalPatch',
      :Project => 'Scrum::ProjectPatch',
      :ProjectsHelper => 'Scrum::ProjectsHelperPatch',
      :Query => 'Scrum::QueryPatch',
      :Tracker => 'Scrum::TrackerPatch',
      :User => 'Scrum::UserPatch'
    }.freeze

    def self.apply!
      PATCHES.each do |constant_name, patch_name|
        target = constant_name.to_s.constantize
        patch = patch_name.constantize
        next if target.ancestors.include?(patch)
        target.send(:include, patch)
      end
      true
    end

  end
end
