# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  module WbsActions
    extend ActiveSupport::Concern

    def wbs
      @wbs_roots = @sprint.pbis.includes(:status, :assigned_to, :tracker, :fixed_version).to_a
      root_ids = @wbs_roots.map(&:root_id).uniq
      all_issues = if root_ids.any?
                     Issue.where(:root_id => root_ids)
                          .visible
                          .includes(:status, :assigned_to, :tracker, :fixed_version)
                          .order(:lft)
                          .to_a
                   else
                     []
                   end
      @wbs_children_by_parent = all_issues.group_by(&:parent_id)
      @wbs_rollups = Scrum::WbsRollup.compute(@wbs_roots, @wbs_children_by_parent)
      @wbs_trackers = @project.trackers.sorted.to_a
      respond_to do |format|
        format.html { render :template => 'scrum/wbs' }
        format.api {
          render :json => {
            :sprint_id => @sprint.id,
            :is_product_backlog => @sprint.is_product_backlog?,
            :nodes => wbs_json_nodes(@wbs_roots)
          }
        }
      end
    end

    def wbs_reparent
      issue = wbs_editable_issue(params[:issue_id])
      return render(:json => { :ok => false, :error => l(:error_issue_not_found) }, :status => :not_found) unless issue

      new_parent_id = params[:parent_id].presence
      if new_parent_id
        parent = wbs_editable_issue(new_parent_id)
        return render(:json => { :ok => false, :error => l(:error_issue_not_found) }, :status => :not_found) unless parent
        issue.parent_issue_id = parent.id
      else
        issue.parent_issue_id = nil
      end

      if issue.save
        render :json => { :ok => true, :issue_id => issue.id, :parent_id => issue.parent_id }
      else
        render :json => { :ok => false, :error => issue.errors.full_messages.join(', ') }, :status => :unprocessable_entity
      end
    end

    def wbs_create_child
      parent = wbs_scope_issue(params[:parent_id])
      return render(:json => { :ok => false, :error => l(:error_issue_not_found) }, :status => :not_found) unless parent
      return render(:json => { :ok => false, :error => l(:notice_not_authorized) }, :status => :forbidden) unless User.current.allowed_to?(:add_issues, parent.project)

      tracker = parent.project.trackers.find_by(:id => params[:tracker_id]) ||
                parent.project.trackers.find_by(:id => Scrum::Setting.task_tracker_ids.first) ||
                parent.tracker
      return render(:json => { :ok => false, :error => l(:error_no_tracker_in_project) }, :status => :unprocessable_entity) unless tracker
      tracker_id = tracker.id
      child = Issue.new(
        :project => parent.project,
        :author => User.current,
        :tracker_id => tracker_id,
        :parent_issue_id => parent.id,
        :sprint_id => parent.sprint_id,
        :subject => params[:subject].to_s.strip
      )

      if child.save
        render :json => {
          :ok => true,
          :issue => {
            :id => child.id,
            :subject => child.subject,
            :tracker => child.tracker&.name,
            :status => child.status&.name,
            :parent_id => child.parent_id
          }
        }
      else
        render :json => { :ok => false, :error => child.errors.full_messages.join(', ') }, :status => :unprocessable_entity
      end
    end

    private

    def wbs_json_nodes(issues)
      issues.map do |issue|
        {
          :id => issue.id,
          :subject => issue.subject,
          :tracker_id => issue.tracker_id,
          :status_id => issue.status_id,
          :assigned_to_id => issue.assigned_to_id,
          :rollup => @wbs_rollups[issue.id],
          :children => wbs_json_nodes(@wbs_children_by_parent[issue.id] || [])
        }
      end
    end

    # The issue must be visible and belong to this WBS (its sprint/backlog, or
    # the project when rendered without a sprint).
    def wbs_scope_issue(issue_id)
      issue = Issue.visible.find_by(:id => issue_id)
      return nil unless issue
      in_scope = @sprint ? (issue.sprint_id == @sprint.id) : (issue.project == @project)
      in_scope ? issue : nil
    end

    # Re-parenting edits the issue, so the user needs issue edit rights in the
    # issue's own project (not merely in the project whose WBS is open).
    def wbs_editable_issue(issue_id)
      issue = wbs_scope_issue(issue_id)
      return nil unless issue
      User.current.allowed_to?(:edit_issues, issue.project) ? issue : nil
    end
  end
end
