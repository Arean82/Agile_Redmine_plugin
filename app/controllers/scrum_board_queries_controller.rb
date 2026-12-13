# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Saved board views for the current user. Personal data: a login is required and
# every record is scoped to its owner, so one user can never read or change
# another's view.
class ScrumBoardQueriesController < ApplicationController
  accept_api_auth :index, :create, :update, :destroy

  before_action :require_login
  before_action :find_query, :only => [:update, :destroy]

  def index
    render :json => { :queries => scoped_queries.map { |query| serialise(query) } }
  end

  def create
    query = ScrumBoardQuery.new(:user_id => User.current.id, :name => params[:name])
    query.filters = filter_params
    query.color_rules = rule_params
    if query.save
      render :json => { :ok => true, :query => serialise(query) }
    else
      render :json => { :ok => false, :error => query.errors.full_messages.join(', ') },
             :status => :unprocessable_entity
    end
  end

  def update
    @query.name = params[:name] if params[:name].present?
    @query.filters = filter_params if params.key?(:filters)
    @query.color_rules = rule_params if params.key?(:color_rules)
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
    ScrumBoardQuery.where(:user_id => User.current.id).order(:name)
  end

  def find_query
    @query = scoped_queries.find_by(:id => params[:id])
    render :json => { :ok => false, :error => l(:error_board_query_not_found) }, :status => :not_found unless @query
  end

  def filter_params
    raw = params[:filters]
    return {} unless raw.respond_to?(:permit)

    raw.permit(*ScrumBoardQuery::FILTER_KEYS).to_h
  end

  def rule_params
    raw = params[:color_rules]
    return [] unless raw.is_a?(Array) || raw.respond_to?(:to_unsafe_h)

    list = raw.is_a?(Array) ? raw : raw.to_unsafe_h.values
    list.filter_map do |rule|
      next unless rule.respond_to?(:permit)

      rule.permit(:field, :value, :color).to_h
    end
  end

  def serialise(query)
    { :id => query.id, :name => query.name,
      :filters => query.filters, :color_rules => query.color_rules }
  end
end
