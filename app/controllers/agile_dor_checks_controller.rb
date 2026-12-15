# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Ticking a project's Definition of Ready lines on one PBI. Ticking is an issue
# edit, so it needs edit_issues.
class AgileDorChecksController < ApplicationController
  before_action :find_issue
  before_action :authorize_edit_issue

  def update
    item_ids = Array(params[:item_ids]).map(&:to_i).uniq
    valid_ids = AgileDorItem.where(:project_id => @issue.project_id, :id => item_ids).pluck(:id)

    AgileDorCheck.transaction do
      if valid_ids.empty?
        AgileDorCheck.where(:issue_id => @issue.id).delete_all
      else
        AgileDorCheck.where(:issue_id => @issue.id)
                     .where.not(:agile_dor_item_id => valid_ids)
                     .delete_all
        existing = AgileDorCheck.where(:issue_id => @issue.id).pluck(:agile_dor_item_id)
        (valid_ids - existing).each do |item_id|
          AgileDorCheck.create!(:issue_id => @issue.id, :agile_dor_item_id => item_id,
                                :checked_by_id => User.current.id, :checked_on => Time.current)
        end
      end
    end

    respond_to do |format|
      format.html { redirect_to issue_path(@issue) }
      format.json { render :json => checklist_json }
    end
  end

  private

  def find_issue
    @issue = Issue.visible.find_by(:id => params[:issue_id])
    render_404 if @issue.nil?
  end

  def authorize_edit_issue
    return if User.current.allowed_to?(:edit_issues, @issue.project)

    render_403
  end

  def checklist_json
    items = AgileDorItem.for_project(@issue.project)
    checked = AgileDorCheck.checked_item_ids(@issue.id)
    missing = Scrum::Readiness.unmet(@issue)

    {
      :issue_id => @issue.id,
      :checked_item_ids => checked,
      :total => items.size,
      :done => items.count { |item| checked.include?(item.id) },
      :required_missing => missing.map(&:label),
      :ready => missing.empty?
    }
  end
end
