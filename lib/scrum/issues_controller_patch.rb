# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require_dependency "issues_controller"

module Scrum
  module IssuesControllerPatch
    def self.included(base)
      base.class_eval do

        after_action :save_pending_effort, :only => [:create, :update]
        before_action :add_default_sprint, :only => [:new, :update_form]

      private

        def save_pending_effort
          if @issue.scrum? and @issue.id and params[:issue] and params[:issue][:pending_effort]
            if @issue.is_task?
              @issue.pending_effort = params[:issue][:pending_effort]
            elsif @issue.is_pbi?
              @issue.remaining_story_points = params[:issue][:pending_effort]
            end
          end
        end

        def add_default_sprint
          if @issue.id.nil?
            @issue.sprint = nil
            unless @project.nil?
              if @project.scrum?
                if @issue.is_task? and (current_sprint = @project.current_sprint)
                  @issue.sprint = current_sprint
                elsif @issue.is_pbi? and (product_backlog = @project.product_backlogs.first)
                  @issue.sprint = product_backlog
                end
              end
            end
          end
        end

      end
    end
  end
end
