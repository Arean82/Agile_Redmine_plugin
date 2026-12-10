# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  # One schedule, one project, one recipient group. Queued by ScheduleRunner on
  # whatever ActiveJob adapter the host uses (Sidekiq in this deployment), so a
  # slow mailer never blocks the runner.
  class ReportDeliveryJob < ActiveJob::Base

    queue_as :default

    # A transient SMTP or queue failure must not lose the report.
    retry_on StandardError, :wait => :polynomially_longer, :attempts => 5
    discard_on ActiveJob::DeserializationError

    def perform(schedule_id, project_id, recipients, locale = nil)
      schedule = ScrumReportSchedule.find_by(:id => schedule_id)
      return if schedule.nil?
      project = Project.find_by(:id => project_id)
      return if project.nil?
      recipients = Array(recipients).reject { |mail| mail.blank? }
      return if recipients.empty?

      I18n.with_locale(valid_locale(locale)) do
        begin
          SprintMailer.monthly_report(project, recipients, schedule_summary(project),
                                      schedule.attach_pdf? ? report_pdf(schedule, project) : nil).deliver_now
          record_status(schedule, project, recipients, 'delivered', "#{recipients.size} recipient(s)")
        rescue StandardError => e
          record_status(schedule, project, recipients, 'error', e.class.to_s)
          raise
        end
      end
    end

    private

    def valid_locale(locale)
      value = locale.to_s
      return ::Setting.default_language if value.empty?
      return value.to_sym if I18n.available_locales.map(&:to_s).include?(value)
      ::Setting.default_language
    end

    def record_status(schedule, project, recipients, code, detail)
      schedule.update_columns(:last_status => detail.to_s,
                              :last_status_code => code,
                              :last_status_at => Time.now)
      ::ScrumReportDelivery.record!(schedule.id, project && project.id,
                                    Array(recipients).size, code, detail)
    end

    # A PDF failure must never stop the mail: the report is still useful without it.
    def report_pdf(_schedule, project)
      rows = project.sprints.order(:sprint_start_date => :desc).limit(12).map do |sprint|
        [sprint.name, sprint.status, sprint.story_points.to_f, sprint.closed_story_points.to_f]
      end
      Scrum::PdfExport.table(
        "#{I18n.t(:label_sprint)} - #{project.name}",
        [I18n.t(:field_name), I18n.t(:field_status), I18n.t(:label_story_points),
         I18n.t(:label_closed_sps)],
        rows, 'P')
    rescue StandardError => e
      Rails.logger.error("Scrum report PDF failed: #{e.class}: #{e.message}")
      nil
    end

    def schedule_summary(project)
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
