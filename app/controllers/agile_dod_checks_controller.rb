# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Ticking a project's Definition of Done lines on one issue. Ticking is an issue
# edit, so it needs edit_issues; the lines themselves are managed elsewhere.
class AgileDodChecksController < ApplicationController
  before_action :find_issue
  before_action :authorize_edit_issue

  def update
    item_ids = Array(params[:item_ids]).map(&:to_i).uniq
    valid_ids = AgileDodItem.where(:project_id => @issue.project_id, :id => item_ids).pluck(:id)

    AgileDodCheck.transaction do
      if valid_ids.empty?
        AgileDodCheck.where(:issue_id => @issue.id).delete_all
      else
        AgileDodCheck.where(:issue_id => @issue.id)
                     .where.not(:agile_dod_item_id => valid_ids)
                     .delete_all
        existing = AgileDodCheck.where(:issue_id => @issue.id).pluck(:agile_dod_item_id)
        (valid_ids - existing).each do |item_id|
          AgileDodCheck.create!(:issue_id => @issue.id, :agile_dod_item_id => item_id,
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

  # A tick is an edit of the issue, so the permission that guards editing an
  # issue guards the tick as well. Nothing is granted for a closed issue.
  def authorize_edit_issue
    return if User.current.allowed_to?(:edit_issues, @issue.project)

    render_403
  end

  def checklist_json
    items = AgileDodItem.for_project(@issue.project)
    checked = AgileDodCheck.checked_item_ids(@issue.id)
    required = items.select(&:required)
    missing = required.reject { |item| checked.include?(item.id) }

    {
      :issue_id => @issue.id,
      :checked_item_ids => checked,
      :total => items.size,
      :done => items.count { |item| checked.include?(item.id) },
      :required_missing => missing.map(&:label),
      :complete => missing.empty?
    }
  end
end
