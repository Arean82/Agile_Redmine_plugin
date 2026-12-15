# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# One issue's agile history: the journaled changes of status, assignee, sprint,
# done ratio, estimate and story points, plus the periods spent in each status.
# The issue is loaded through Issue.visible and the page needs the plugin's
# view_sprint_board permission on its project.
class AgileIssueHistoryController < ApplicationController
  def show
    @issue = Issue.visible.find_by(:id => params[:issue_id])
    if @issue.nil?
      render_404
      return
    end

    @project = @issue.project
    return unless authorize

    @history = Scrum::IssueHistory.new(@issue)

    respond_to do |format|
      format.html
      format.csv do
        send_data history_csv, :type => 'text/csv; header=present',
                               :filename => "issue_#{@issue.id}_history.csv"
      end
    end
  end

  private

  def history_csv
    CSV.generate do |csv|
      csv << Scrum::CsvSanitizer.row([I18n.t(:label_date), I18n.t(:label_author),
                                      I18n.t(:label_history_field), I18n.t(:label_history_from),
                                      I18n.t(:label_history_to)])
      @history.changes.each do |row|
        row[:changes].each do |change|
          csv << Scrum::CsvSanitizer.row([row[:at].iso8601, row[:by] && row[:by].name,
                                          change[:label], change[:from], change[:to]])
        end
      end
    end
  end
end
