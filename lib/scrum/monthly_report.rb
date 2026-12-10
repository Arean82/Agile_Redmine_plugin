# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  # The monthly report mailer existed but nothing called it, so the feature was
  # dormant. This builds the entry point the rake task and any scheduler use.
  class MonthlyReport

    # Deprecated: schedules own report delivery now. Refusing here is what
    # stops a site from sending the same report twice when both paths are on.
    def self.deliver!
      return [] unless Scrum::Setting.monthly_report_enabled == '1'
      if ScrumReportSchedule.enabled.exists?
        Rails.logger.warn('Scrum monthly report skipped: report schedules are configured')
        return []
      end

      recipients = receivers
      return [] if recipients.empty?

      projects = Project.active.has_module(:scrum)
      projects.each_with_object([]) do |project, sent|
        next if project.sprints.empty?
        SprintMailer.monthly_report(project, recipients, summary_for(project)).deliver_later
        sent << project
      end
    end

    def self.receivers
      Scrum::Setting.monthly_report_receivers.to_s.split(',').map(&:strip).reject(&:empty?)
    end

    def self.summary_for(project)
      sprints = project.sprints.order(:sprint_start_date => :desc).limit(6)
      {:generated_on => Date.today,
       :sprints => sprints.map do |sprint|
         {:name => sprint.name,
          :status => sprint.status,
          :story_points => sprint.story_points.to_f,
          :closed_story_points => sprint.closed_story_points.to_f}
       end}
    end

  end
end
