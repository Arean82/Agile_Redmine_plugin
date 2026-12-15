# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Delivered progress of one project, read-only, with its breakdowns.
class AgileProgressController < ApplicationController
  accept_api_auth :show

  before_action :find_project_by_project_id
  before_action :authorize

  def show
    result = Scrum::ProjectProgress.for(@project, :method => params[:method].presence)
    respond_to do |format|
      format.html { redirect_to project_path(@project) }
      format.api { render :json => result.merge(:project_id => @project.id) }
    end
  end
end
