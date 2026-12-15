# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The Lean pages: flow efficiency, wait time, WIP age, rework and the value
# stream of a project's board. Reading follows the Kanban module (view_kanban);
# the per-project Lean settings need manage_agile_methodology.
class AgileLeanController < ApplicationController
  menu_item :agile_lean
  accept_api_auth :index, :value_stream, :update

  helper :scrum

  before_action :find_project_by_project_id
  before_action :authorize
  before_action :require_flow_efficiency_practice, :only => [:index, :update]
  before_action :require_value_stream_practice, :only => [:value_stream]

  def index
    load_metrics

    respond_to do |format|
      format.html
      format.api { render :json => lean_json }
    end
  end

  def value_stream
    load_metrics

    respond_to do |format|
      format.html
      format.api { render :json => { :board_id => @board&.id, :from => @from, :to => @to,
                                     :value_stream => @lean.value_stream } }
    end
  end

  def update
    setting = AgileLeanSetting.for_project(@project) || AgileLeanSetting.new(:project => @project)
    setting.flow_efficiency_target = params[:flow_efficiency_target] if params[:flow_efficiency_target].present?
    if params.key?(:waste_custom_field_id)
      setting.waste_custom_field_id = params[:waste_custom_field_id].presence
    end

    saved = setting.save
    respond_to do |format|
      format.html do
        if saved
          flash[:notice] = l(:notice_successful_update)
        else
          flash[:error] = setting.errors.full_messages.join(', ')
        end
        redirect_to settings_project_path(@project, :tab => 'lean')
      end
      format.api do
        if saved
          render :json => settings_json
        else
          render :json => { :errors => setting.errors.full_messages }, :status => 422
        end
      end
    end
  end

  private

  def require_flow_efficiency_practice
    require_practice(:flow_efficiency)
  end

  def require_value_stream_practice
    require_practice(:value_stream)
  end

  def load_metrics
    @from = parse_date(params[:from]) || (Date.today - 30)
    @to = parse_date(params[:to]) || Date.today
    @to = @from if @to < @from
    @board = find_board
    @target = AgileLeanSetting.target_for(@project)
    columns = @board ? @board.ordered_columns : []
    # Every visible issue counts: closed items are what throughput, cycle time
    # and the value stream measure, and they rarely sit in a board column.
    issues = @project.issues.visible.to_a
    @lean = Scrum::LeanMetrics.new(issues, @from, @to,
                                   :order => columns.map(&:status_id),
                                   :waiting_status_ids => columns.select(&:waiting?).map(&:status_id))
    @flow_efficiency = @lean.flow_efficiency
    @wait_time = @lean.wait_time
    @wip_age = @lean.wip_age
    @rework = @lean.rework
    @forecast = @lean.forecast
    @value_stream = @lean.value_stream
    status_ids = @wait_time[:by_status].map { |row| row[:status_id] } +
                 @wip_age[:oldest].map { |row| row[:status_id] } +
                 @value_stream[:stages].map { |stage| stage[:status_id] }
    @statuses = IssueStatus.where(:id => status_ids.uniq).index_by(&:id)
  end

  def find_board
    boards = @project.scrum_boards.sorted.to_a
    return nil if boards.empty?

    board = params[:board_id].present? ? boards.find { |candidate| candidate.id == params[:board_id].to_i } : nil
    board || boards.first
  end

  def parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def lean_json
    {
      :project_id => @project.id,
      :board_id => @board&.id,
      :from => @from, :to => @to,
      :flow_efficiency_target => @target,
      :flow_efficiency => @flow_efficiency,
      :wait_time => @wait_time,
      :wip_age => @wip_age,
      :rework => @rework,
      :forecast => @forecast,
      :value_stream => @value_stream
    }
  end

  def settings_json
    {
      :project_id => @project.id,
      :flow_efficiency_target => AgileLeanSetting.target_for(@project),
      :waste_custom_field_id => AgileLeanSetting.waste_custom_field_id_for(@project)
    }
  end
end
