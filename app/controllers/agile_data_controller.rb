# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The agile fields of one issue: position, story points and sprint.
class AgileDataController < ApplicationController
  accept_api_auth :show

  before_action :find_issue
  before_action :authorize

  def show
    payload = {
      :id => @issue.id,
      :issue_id => @issue.id,
      :position => @issue.position,
      :story_points => @issue.story_points,
      :agile_sprint_id => @issue.sprint_id
    }
    respond_to do |format|
      format.json { render :json => payload }
      format.xml { render :xml => payload.to_xml(:root => 'agile_data') }
    end
  end

  private

  def find_issue
    @issue = Issue.visible.find_by(:id => params[:issue_id])
    render_404 and return if @issue.nil?

    @project = @issue.project
  end

end
