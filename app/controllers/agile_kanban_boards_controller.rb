# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Multiple Kanban boards per project. Read access follows the Kanban module
# permission; creating and editing boards or columns needs the edit permission.
class AgileKanbanBoardsController < ApplicationController
  menu_item :agile_kanban
  accept_api_auth :index, :show, :flow

  before_action :find_project_by_project_id
  before_action :authorize

  helper :scrum
  before_action :find_board, :only => [:show, :update, :destroy, :flow,
                                       :create_column, :update_column, :destroy_column]

  def index
    @boards = @project.scrum_boards.sorted.to_a
    respond_to do |format|
      format.html
      format.api { render :json => { :project_id => @project.id, :boards => @boards.map { |board| board_json(board) } } }
    end
  end

  def flow
    @from = parse_date(params[:from]) || (Date.today - 30)
    @to = parse_date(params[:to]) || Date.today
    @to = @from if @to < @from
    issues = @project.issues.visible.where(:status_id => board_status_ids(@board).presence || nil).to_a
    metrics = Scrum::BoardFlowMetrics.new(issues, @from, @to)

    respond_to do |format|
      format.html do
        @series = metrics.series
        @cycle = metrics.cycle_time
        @cfd = metrics.cumulative_flow(board_status_ids(@board))
      end
      format.api do
        render :json => {
          :board_id => @board.id,
          :from => @from, :to => @to,
          :throughput => metrics.throughput,
          :wip => metrics.wip,
          :cycle_time => metrics.cycle_time
        }
      end
    end
  end

  def show
    @columns = @board.ordered_columns
    @statuses = IssueStatus.where(:id => @columns.map(&:status_id)).index_by(&:id)
    @ci_state = AgileCiStatus::STATES.include?(params[:ci_state].to_s) ? params[:ci_state].to_s : nil
    issues = @project.issues.visible.open
                     .includes(:tracker, :assigned_to, :priority)
                     .where(:status_id => @columns.map(&:status_id))
                     .order(:id)
                     .to_a
    issues = filter_by_build_state(issues, @ci_state) if @ci_state
    @issues_by_status = issues.group_by(&:status_id)
    respond_to do |format|
      format.html
      format.api do
        render :json => {
          :project_id => @project.id,
          :board => board_json(@board).merge(
            :columns => @columns.map { |column| column_json(column) }
          )
        }
      end
    end
  end

  def create
    board = @project.scrum_boards.build(:name => params[:name], :position => next_position)
    if board.save
      render :json => { :ok => true, :board => board_json(board) }
    else
      render :json => { :ok => false, :error => board.errors.full_messages.join(', ') },
             :status => :unprocessable_entity
    end
  end

  def update
    @board.name = params[:name] if params[:name].present?
    if @board.save
      render :json => { :ok => true, :board => board_json(@board) }
    else
      render :json => { :ok => false, :error => @board.errors.full_messages.join(', ') },
             :status => :unprocessable_entity
    end
  end

  def destroy
    @board.destroy
    render :json => { :ok => true }
  end

  def create_column
    column = @board.columns.build(:status_id => params[:status_id],
                                  :position => @board.columns.count,
                                  :wip_limit => params[:wip_limit].presence,
                                  :policy => params[:policy].presence)
    if column.save
      render :json => { :ok => true, :column => column_json(column) }
    else
      render :json => { :ok => false, :error => column.errors.full_messages.join(', ') },
             :status => :unprocessable_entity
    end
  end

  def update_column
    column = @board.columns.find_by(:id => params[:column_id])
    return render(:json => { :ok => false, :error => l(:error_board_column_not_found) },
                  :status => :not_found) unless column

    column.wip_limit = params[:wip_limit].presence
    column.policy = params[:policy].presence
    column.position = params[:position].to_i if params[:position].present?
    if column.save
      render :json => { :ok => true, :column => column_json(column) }
    else
      render :json => { :ok => false, :error => column.errors.full_messages.join(', ') },
             :status => :unprocessable_entity
    end
  end

  def destroy_column
    column = @board.columns.find_by(:id => params[:column_id])
    return render(:json => { :ok => false, :error => l(:error_board_column_not_found) },
                  :status => :not_found) unless column

    column.destroy
    render :json => { :ok => true }
  end

  private

  # Keep the issues whose newest build result is the requested state. Rows are
  # already newest first, so the first row per issue is its current state.
  def filter_by_build_state(issues, state)
    return issues if issues.empty?

    latest = {}
    AgileCiStatus.where(:issue_id => issues.map(&:id)).recent.each do |status|
      latest[status.issue_id] ||= status.state
    end

    issues.select { |issue| latest[issue.id] == state }
  end

  def parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def board_status_ids(board)
    board.ordered_columns.map(&:status_id).compact.uniq
  end

  def find_board
    @board = @project.scrum_boards.find_by(:id => params[:id])
    render_404 unless @board
  end

  def next_position
    (@project.scrum_boards.maximum(:position) || 0) + 1
  end

  def board_json(board)
    { :id => board.id, :name => board.name, :position => board.position,
      :url => project_kanban_board_path(@project, board) }
  end

  def column_json(column)
    { :id => column.id, :status_id => column.status_id,
      :status_name => column.status&.name,
      :position => column.position,
      :wip_limit => column.wip_limit_or_default,
      :policy => column.policy_or_default,
      :persisted => column.persisted? }
  end
end
