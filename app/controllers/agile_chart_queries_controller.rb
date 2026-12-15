# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Saved chart views for the current user. Personal data: a login is required and
# every record is scoped to its owner, so one user can never read or change
# another's saved chart options.
class AgileChartQueriesController < ApplicationController
  accept_api_auth :index, :create, :update, :destroy

  before_action :require_login
  before_action :find_query, :only => [:update, :destroy]

  def index
    render :json => { :queries => scoped_queries.order(:name).map { |query| serialise(query) } }
  end

  def create
    query = AgileChartQuery.new(:user_id => User.current.id, :name => params[:name],
                               :project_id => project_id_param)
    query.options = option_params
    if query.save
      render :json => { :ok => true, :query => serialise(query) }
    else
      render :json => { :ok => false, :error => query.errors.full_messages.join(', ') },
             :status => :unprocessable_entity
    end
  end

  def update
    @query.name = params[:name] if params[:name].present?
    @query.options = option_params if params.key?(:options)
    if @query.save
      render :json => { :ok => true, :query => serialise(@query) }
    else
      render :json => { :ok => false, :error => @query.errors.full_messages.join(', ') },
             :status => :unprocessable_entity
    end
  end

  def destroy
    @query.destroy
    render :json => { :ok => true }
  end

  private

  def scoped_queries
    AgileChartQuery.where(:user_id => User.current.id)
  end

  def find_query
    @query = scoped_queries.find_by(:id => params[:id])
    return if @query

    render :json => { :ok => false, :error => l(:error_chart_query_not_found) }, :status => :not_found
  end

  def project_id_param
    value = params[:project_id].to_i
    return nil if value.zero?

    return nil unless Project.visible.where(:id => value).exists?

    value
  end

  def option_params
    raw = params[:options]
    return {} unless raw.respond_to?(:permit)

    permitted = raw.permit(*AgileChartQuery::OPTION_KEYS, :cycle_status_ids => [])
    permitted[:cycle_status_ids] = Array(permitted[:cycle_status_ids]).map(&:to_s).reject(&:empty?) if permitted.key?(:cycle_status_ids)
    permitted.to_h
  end

  def serialise(query)
    { :id => query.id, :name => query.name, :project_id => query.project_id, :options => query.options }
  end
end
