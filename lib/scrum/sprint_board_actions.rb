# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  module SprintBoardActions
    # Board interactions: status changes, ordering and quick notes.

    def change_issue_status
      result = params[:task].to_s.match(/^(task|pbi)_(\d+)$/)
      issue_id = result ? result[2].to_i : (params[:issue_id] || params[:task_id]).to_i
      @issue = Issue.find(issue_id)
      @old_status = @issue.status

      # Do not change issue status if not necessary
      new_status = IssueStatus.find(params[:status].to_i)

      # Manage case where new status is allowed
      if new_status && @issue.new_statuses_allowed_to.include?(new_status)
        if new_status.is_closed? && Scrum::Setting.dod_enforce && @issue.children.any? { |c| !c.closed? }
          @error_message = 'Definition of Done: All child tasks must be closed first.'
        else
          @issue.init_journal(User.current)
          @issue.status = new_status
          @issue.save!
          if Scrum::Setting.pbi_is_closed_if_tasks_are_closed && @issue.parent && @issue.parent.is_pbi? && new_status.is_closed?
            pbi = @issue.parent
            if pbi.children.all?(&:closed?) && (closed_id = Scrum::Setting.closed_pbi_status_id).present?
              closed_status = IssueStatus.find_by(id: closed_id)
              if closed_status && pbi.new_statuses_allowed_to.include?(closed_status)
                pbi.init_journal(User.current)
                pbi.status = closed_status
                pbi.save
              end
            end
          end
        end
      else
        # Exception replaced by an instance variable
        # Create error message if new status not allowed
        @error_message = l(:error_new_status_no_allowed,
                           :status_from => @old_status,
                           :status_to => new_status)
      end

      respond_to do |format|
        format.js { render 'scrum/update_issue' }
        format.api {
          if @error_message.blank?
            render :json => {
              :issue => {
                :id => @issue.id,
                :status_id => @issue.status_id,
                :status_name => @issue.status.name
              }
            }, :status => :ok
          else
            render_api_errors(@error_message)
          end
        }
      end
    end

    def sort
      # Params arrive in the dragged order, so their keys define the new order.
      # Parsed with string operations rather than a pattern match.
      new_pbis_order = params.keys.each_with_object([]) do |key, ids|
        next unless key.start_with?('pbi_')
        suffix = key[4..]
        next unless suffix.present? && suffix.each_char.all? { |char| char.between?('0', '9') }
        ids << suffix.to_i
      end
      @pbis.each do |pbi|
        if (index = new_pbis_order.index(pbi.id))
          pbi.position = index + 1
          pbi.save!
        end
      end
      render :body => nil
    end

    def quick_note
      unless @issue.editable?(User.current)
        render(:json => { :status => 'error', :message => l(:notice_not_authorized) }, :status => :forbidden)
        return
      end

      @issue.init_journal(User.current, params[:notes].to_s)
      if @issue.save
        render :json => { :status => 'ok', :issue_id => @issue.id }
      else
        render :json => { :status => 'error', :message => @issue.errors.full_messages.join(', ') },
               :status => :unprocessable_entity
      end
    end
    private

    def find_pbis
      @pbis = @sprint.pbis
    rescue => _exception
      render_404
    end

    def find_quick_note_issue
      @issue = Issue.find(params[:issue_id])
      @project = @issue.project
    rescue ActiveRecord::RecordNotFound
      render_404
    end

    MAX_SERIES = 10

    private

  end
end
