# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  # Entry point for the OS cron line. Runs in its own process, so a multi-worker
  # web server cannot deliver the same report twice.
  class ScheduleRunner

    DEFAULT_MAX_DELIVERIES = 200

    def self.run!(options = {})
      limit = (options[:max_deliveries] || max_deliveries).to_i
      due = ScrumReportSchedule.due.order(:next_run_at).to_a
      enqueued = 0
      claimed = 0

      due.each do |schedule|
        break if enqueued >= limit
        next unless schedule.claim_run!('running')
        claimed += 1

        schedule.target_projects.each do |project|
          schedule.recipient_groups.each do |recipients|
            break if enqueued >= limit
            Scrum::ReportDeliveryJob.perform_later(schedule.id, project.id, recipients,
                                                   locale_for(schedule, recipients))
            enqueued += 1
          end
        end
        schedule.update_column(:last_status, 'queued')
      end

      status = if limit.positive? && enqueued >= limit
                 'capped'
               else
                 'ok'
               end
      ScrumRunnerHeartbeat.record!(due.size, enqueued, status)

      {:due => due.size, :claimed => claimed, :enqueued => enqueued, :status => status}
    end

    # A single-recipient group carries that user's language; a shared group gets
    # the installation default so the report is not sent in a random admin locale.
    def self.locale_for(schedule, recipients)
      mails = Array(recipients)
      return ::Setting.default_language unless schedule.audience == 'users' && mails.size == 1
      user = User.find_by(:mail => mails.first)
      user && user.language.present? ? user.language : ::Setting.default_language
    end

    def self.max_deliveries
      value = Scrum::Setting.respond_to?(:max_report_deliveries) ? Scrum::Setting.max_report_deliveries : nil
      value.to_i.positive? ? value.to_i : DEFAULT_MAX_DELIVERIES
    end

  end
end
