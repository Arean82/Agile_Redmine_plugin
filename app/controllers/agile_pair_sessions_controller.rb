# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Pairing sessions on an issue. Starting and stopping a session is the XP
# practice; reading follows the issue's own visibility.
class AgilePairSessionsController < ApplicationController
  accept_api_auth :index, :create, :stop

  before_action :find_issue
  before_action :authorize
  before_action :require_pairing_practice

  def index
    @sessions = @issue.agile_pair_sessions.recent.to_a
    respond_to do |format|
      format.html { redirect_to issue_path(@issue) }
      format.api { render :json => { :issue_id => @issue.id, :sessions => @sessions.map { |session| session_json(session) } } }
    end
  end

  def create
    session = @issue.agile_pair_sessions.new(
      :driver_id => params[:driver_id].presence || User.current.id,
      :navigator_id => params[:navigator_id].presence,
      :started_at => parse_time(params[:started_at]) || Time.current,
      :created_by_id => User.current.id
    )

    if session.save
      respond_to do |format|
        format.html do
          flash[:notice] = l(:notice_pair_session_started)
          redirect_to issue_path(@issue)
        end
        format.api { render :json => session_json(session), :status => 201 }
      end
    else
      respond_to do |format|
        format.html do
          flash[:error] = session.errors.full_messages.join(', ')
          redirect_to issue_path(@issue)
        end
        format.api { render :json => { :errors => session.errors.full_messages }, :status => 422 }
      end
    end
  end

  def stop
    session = @issue.agile_pair_sessions.find_by(:id => params[:id])
    if session.nil?
      respond_to do |format|
        format.html { render_404 }
        format.api { render :json => { :errors => ['session not found'] }, :status => 404 }
      end
      return
    end

    session.stop!(parse_time(params[:ended_at]) || Time.current)
    respond_to do |format|
      format.html do
        flash[:notice] = l(:notice_pair_session_stopped)
        redirect_to issue_path(@issue)
      end
      format.api { render :json => session_json(session) }
    end
  end

  private

  # `authorize` needs the project: without it the permission check has no
  # context and denies every request, administrator included.
  def find_issue
    @issue = Issue.visible.find_by(:id => params[:issue_id])
    if @issue.nil?
      render_404
    else
      @project = @issue.project
    end
  end

  def parse_time(value)
    return nil if value.blank?

    Time.zone.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def session_json(session)
    {
      :id => session.id, :issue_id => session.issue_id,
      :driver_id => session.driver_id, :navigator_id => session.navigator_id,
      :started_at => session.started_at, :ended_at => session.ended_at,
      :minutes => session.minutes
    }
  end
end
