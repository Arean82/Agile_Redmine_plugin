# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require_dependency "projects_helper"

module Scrum
  module ProjectsHelperPatch
    def self.included(base)
      base.class_eval do

        alias_method :project_settings_tabs_without_scrum, :project_settings_tabs
        def project_settings_tabs
          tabs = project_settings_tabs_without_scrum
          if User.current.allowed_to?(:manage_sprints, @project)
            options = {:name => 'versions', :action => :manage_versions,
                       :partial => 'projects/settings/versions',
                       :label => :label_version_plural}
            index = tabs.index(options)
            if index
              tabs.insert(index,
                          {:name => 'product_backlogs', :action => :edit_sprints,
                           :partial => 'projects/settings/product_backlogs',
                           :label => :label_product_backlog_plural})
              tabs.insert(index,
                          {:name => 'sprints', :action => :edit_sprints,
                           :partial => 'projects/settings/sprints',
                           :label => :label_sprint_plural})
              tabs = tabs.select {|tab| User.current.allowed_to?(tab[:action], @project)}
            end
          end
          return(tabs)
        end

      end
    end
  end
end
