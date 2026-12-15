# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Release burndown of one version (fixed version) of the project: remaining story
# points or issue count per day against the ideal line to the version due date.
class AgileVersionBurndownController < ApplicationController
  helper :scrum
  accept_api_auth :show

  before_action :find_project_by_project_id
  before_action :authorize

  def show
    @version = @project.versions.find_by(:id => params[:version_id])
    if @version.nil?
      render_404
      return
    end

    @series = Scrum::VersionBurndown.series(@version, :unit => params[:unit])
    @unit = @series[:unit]

    respond_to do |format|
      format.html
      format.json { render :json => json_payload }
    end
  end

  private

  def json_payload
    { :version_id => @series[:version_id], :version_name => @series[:version_name],
      :unit => @series[:unit], :from => @series[:from], :to => @series[:to],
      :total => @series[:total], :closed => @series[:closed],
      :days => @series[:days].map { |day| day.iso8601 },
      :remaining => @series[:remaining], :ideal => @series[:ideal] }
  end
end
