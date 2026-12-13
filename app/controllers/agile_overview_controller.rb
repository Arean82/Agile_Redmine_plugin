# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Single entry point for the Agile menu: every global and project-level Agile
# board is reached from here instead of from separate top-menu items.
class AgileOverviewController < ApplicationController
  before_action :require_login
  accept_api_auth :index

  def index
    @global_agile = Scrum::Setting.enable_global_agile
    @global_board = @global_agile && Scrum::Setting.enable_global_board
    @projects = Project.visible.sorted.select do |project|
      [:scrum, :wbs, :agile_gantt, :kanban].any? { |name| project.module_enabled?(name) }
    end
    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :global_agile => @global_agile,
          :global_board => @global_board,
          :projects => @projects.map do |project|
            enabled = [:scrum, :wbs, :agile_gantt, :kanban].select { |name| project.module_enabled?(name) }
            { :id => project.id, :identifier => project.identifier, :name => project.name, :modules => enabled }
          end
        }
      }
    end
  end
end
