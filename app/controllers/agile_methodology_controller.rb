# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Reads and writes the methodology a project runs. The profile only decides which
# artefacts the plugin shows; it never hides data or changes permissions.
class AgileMethodologyController < ApplicationController
  accept_api_auth :show, :update

  before_action :find_project_by_project_id
  before_action :authorize
  before_action :find_profile, :only => [:show, :update]

  def show
    respond_to do |format|
      format.html { redirect_to :controller => 'projects', :action => 'settings', :tab => 'methodology', :id => @project }
      format.api { render :json => profile_json }
    end
  end

  def update
    if params[:agile_methodology_profile] && params[:agile_methodology_profile][:methodology].blank?
      @profile.destroy if @profile && @profile.persisted?
      @profile = nil
    else
      values = params[:agile_methodology_profile] || {}
      methodology = values[:methodology].to_s
      @profile = AgileMethodologyProfile.for_project(@project) || AgileMethodologyProfile.new(:project => @project)
      @profile.methodology = methodology
      # PUT replaces the profile: an omitted or empty list clears the extras.
      @profile.extra_practices = values[:extra_practices]
      unless @profile.save
        flash[:error] = @profile.errors.full_messages.join(', ')
      end
    end

    respond_to do |format|
      format.html do
        flash[:notice] = l(:notice_successful_update) if flash[:error].nil?
        redirect_to :controller => 'projects', :action => 'settings', :tab => 'methodology', :id => @project
      end
      format.api do
        if @profile.nil? || @profile.persisted?
          render :json => profile_json
        else
          render :json => { :errors => @profile.errors.full_messages }, :status => 422
        end
      end
    end
  end

  private

  def find_profile
    @profile = AgileMethodologyProfile.for_project(@project)
  end

  def profile_json
    {
      :project_id => @project.id,
      :methodology => AgileMethodologyProfile.methodology_for(@project),
      :extra_practices => (AgileMethodologyProfile.for_project(@project)&.extra_practices || []),
      :practices => AgileMethodologyProfile.practices_for(@project),
      :available_methodologies => AgileMethodologyProfile::METHODOLOGIES
    }
  end
end
