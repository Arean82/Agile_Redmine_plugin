# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Entry point for the OS cron line. Runs in its own process, so a multi-worker
  # web server cannot deliver the same report twice.
  class ScheduleRunner

    DEFAULT_MAX_DELIVERIES = 200

    def self.run!(options = {})
      limit = (options[:max_deliveries] || max_deliveries).to_i
      result = ScrumReportSchedule.with_cached_target_projects do
        run_due(limit)
      end
      run_blocker_escalation
      result
    end

    # The alert table already deduplicates per issue per day; this cache only
    # avoids rescanning the issue table on every scheduler tick.
    def self.run_blocker_escalation
      Rails.cache.fetch('scrum:blocker_escalation', :expires_in => 10.minutes) do
        Scrum::BlockerEscalator.run!
        true
      end
    rescue StandardError => e
      Rails.logger.error("Scrum blocker escalation failed: #{e.class}: #{e.message}")
      false
    end

    def self.run_due(limit)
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
        # claim_run! updated the row through update_all, which also bumps
        # lock_version, so the in-memory object is stale and a plain
        # update_column would match no rows. update_all on the scope is
        # unconditional.
        ScrumReportSchedule.where(:id => schedule.id).update_all(:last_status => 'queued')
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
      # Redmine 7 keeps addresses in email_addresses, so the case-insensitive
      # lookup has to go through find_by_mail rather than the users table.
      user = User.find_by_mail(mails.first)
      user && user.language.present? ? user.language : ::Setting.default_language
    end

    def self.max_deliveries
      value = Scrum::Setting.respond_to?(:max_report_deliveries) ? Scrum::Setting.max_report_deliveries : nil
      value.to_i.positive? ? value.to_i : DEFAULT_MAX_DELIVERIES
    end

  end
end
