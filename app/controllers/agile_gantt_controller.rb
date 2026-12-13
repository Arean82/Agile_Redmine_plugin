# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class AgileGanttController < ApplicationController
  menu_item :agile_gantt
  accept_api_auth :index, :data, :reschedule, :create_baseline, :destroy_baseline
  before_action :find_project_by_project_id
  before_action :authorize

  def index
    @issues = @project.issues.visible
                      .includes(:status, :assigned_to, :tracker)
                      .order(:start_date, :id)
                      .to_a
    @sprints = if @project.module_enabled?(:scrum)
                 @project.sprints.where(:is_product_backlog => false).order(:sprint_start_date).to_a
               else
                 []
               end
    @baselines = AgileGanttBaseline.where(:project_id => @project.id).order(:created_at => :desc).to_a
    @baseline_payload = @baselines.map do |baseline|
      { :id => baseline.id, :name => baseline.name, :issues => baseline.snapshot }
    end
    @evm = compute_evm(@issues)
    respond_to do |format|
      format.html
      format.api {
        render :json => {
          :project_id => @project.id,
          :evm => @evm,
          :issues => @issues.map do |issue|
            {
              :id => issue.id,
              :subject => issue.subject,
              :start_date => issue.start_date,
              :due_date => issue.due_date,
              :done_ratio => issue.done_ratio,
              :parent_id => issue.parent_id,
              :status_id => issue.status_id,
              :assigned_to_id => issue.assigned_to_id
            }
          end,
          :sprints => @sprints.map do |sprint|
            { :id => sprint.id, :name => sprint.name,
              :start_date => sprint.sprint_start_date, :end_date => sprint.sprint_end_date }
          end,
          :baselines => @baseline_payload.map { |baseline| { :id => baseline[:id], :name => baseline[:name] } }
        }
      }
    end
  end

  def data
    issues = @project.issues.visible.order(:start_date, :id).map do |i|
      {
        :id => i.id,
        :subject => i.subject,
        :start_date => i.start_date,
        :due_date => i.due_date,
        :done_ratio => i.done_ratio,
        :parent_id => i.parent_id
      }
    end
    sprints = if @project.module_enabled?(:scrum)
                @project.sprints.where(:is_product_backlog => false).order(:sprint_start_date).map do |s|
                  { :id => s.id, :name => s.name, :start_date => s.sprint_start_date, :end_date => s.sprint_end_date }
                end
              else
                []
              end
    render :json => { :issues => issues, :sprints => sprints, :evm => compute_evm(@project.issues.visible.to_a) }
  end

  def reschedule
    issue = @project.issues.visible.find_by(:id => params[:issue_id])
    return render(:json => { :ok => false, :error => l(:error_issue_not_found) }, :status => :not_found) unless issue

    shift_days = params[:shift_days].to_i
    issue.init_journal(User.current)
    issue.start_date = (issue.start_date || Date.today) + shift_days if params[:shift_days].present?
    issue.due_date = (issue.due_date || issue.start_date || Date.today) + shift_days if params[:shift_days].present?
    issue.start_date = params[:start_date] if params[:start_date].present?
    issue.due_date = params[:due_date] if params[:due_date].present?

    if issue.save
      render :json => { :ok => true, :start_date => issue.start_date, :due_date => issue.due_date }
    else
      render :json => { :ok => false, :error => issue.errors.full_messages.join(', ') }, :status => :unprocessable_entity
    end
  end

  def create_baseline
    issues = @project.issues.visible.to_a
    snapshot = {}
    issues.each do |i|
      snapshot[i.id.to_s] = { 'start_date' => i.start_date&.to_s, 'due_date' => i.due_date&.to_s, 'done_ratio' => i.done_ratio }
    end
    name = params[:name].presence || "Baseline #{Date.today}"
    baseline = AgileGanttBaseline.new(
      :project_id => @project.id,
      :name => name,
      :snapshot_json => snapshot.to_json,
      :created_by_id => User.current.id
    )
    if baseline.save
      render :json => { :ok => true, :id => baseline.id, :name => baseline.name }
    else
      render :json => { :ok => false, :error => baseline.errors.full_messages.join(', ') },
             :status => :unprocessable_entity
    end
  end

  def destroy_baseline
    baseline = AgileGanttBaseline.where(:project_id => @project.id).find_by(:id => params[:baseline_id])
    return render(:json => { :ok => false, :error => l(:error_baseline_not_found) }, :status => :not_found) unless baseline
    baseline.destroy
    render :json => { :ok => true }
  end

  private

  def compute_evm(issues)
    today = Date.today
    pv = 0.0
    ev = 0.0
    ac = 0.0
    issues.each do |i|
      est = i.estimated_hours.to_f
      ac += i.spent_hours.to_f
      ev += est * (i.done_ratio.to_f / 100.0)
      if i.start_date && i.due_date && i.due_date >= i.start_date
        if today >= i.due_date
          pv += est
        elsif today > i.start_date
          total_days = (i.due_date - i.start_date).to_f + 1.0
          elapsed = (today - i.start_date).to_f + 1.0
          pv += est * [elapsed / total_days, 1.0].min
        end
      elsif i.due_date && today >= i.due_date
        pv += est
      end
    end
    cpi = ac > 0 ? (ev / ac).round(2) : 1.0
    spi = pv > 0 ? (ev / pv).round(2) : 1.0
    { :pv => pv.round(2), :ev => ev.round(2), :ac => ac.round(2), :cpi => cpi, :spi => spi }
  end
end
