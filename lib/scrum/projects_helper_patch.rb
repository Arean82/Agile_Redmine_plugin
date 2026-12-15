# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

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
              if ::AgileMethodologyProfile.practice?(@project, :backlog)
                tabs.insert(index,
                            {:name => 'product_backlogs', :action => :manage_sprints,
                             :partial => 'projects/settings/product_backlogs',
                             :label => :label_product_backlog_plural})
              end
              if ::AgileMethodologyProfile.practice?(@project, :sprints)
                tabs.insert(index,
                            {:name => 'sprints', :action => :manage_sprints,
                             :partial => 'projects/settings/sprints',
                             :label => :label_sprint_plural})
              end
              tabs = tabs.select {|tab| User.current.allowed_to?(tab[:action], @project)}
            end
          end
          if User.current.allowed_to?(:manage_dod_items, @project)
            tabs << {:name => 'dor', :action => :manage_dod_items,
                     :partial => 'projects/settings/dor',
                     :label => :label_dor}
          end
          if User.current.allowed_to?(:manage_dod_items, @project)
            index = tabs.index {|tab| tab[:name] == 'versions'} || tabs.size
            tabs.insert(index,
                        {:name => 'dod', :action => :manage_dod_items,
                         :partial => 'projects/settings/dod',
                         :label => :label_dod})
          end
          if User.current.allowed_to?(:manage_agile_methodology, @project)
            index = tabs.index {|tab| tab[:name] == 'versions'} || tabs.size
            tabs.insert(index,
                        {:name => 'methodology', :action => :manage_agile_methodology,
                         :partial => 'projects/settings/methodology',
                         :label => :label_agile_methodology})
            if ::AgileMethodologyProfile.practice?(@project, :flow_efficiency)
              index = tabs.index {|tab| tab[:name] == 'versions'} || tabs.size
              tabs.insert(index,
                          {:name => 'lean', :action => :manage_agile_methodology,
                           :partial => 'projects/settings/lean',
                           :label => :label_agile_lean})
            end
          end
          return(tabs)
        end

      end
    end
  end
end
