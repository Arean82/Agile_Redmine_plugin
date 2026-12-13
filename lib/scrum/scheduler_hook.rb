# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Makes the report schedules run without any OS cron entry: after a normal page
  # load, at most once a minute, one process wins the lease and runs the tick.
  # The work is enqueued, never sent inline, so a request is not held for SMTP.
  module SchedulerHook

    def self.included(base)
      base.after_action :scrum_scheduler_tick
    end

    private

    def scrum_scheduler_tick
      # One clock only: when the Sidekiq daemon is ticking, the page-load hook
      # stays out of the way.
      return if ScrumSchedulerLease.daemon_recent?
      return unless request.get?
      return unless request.format.html?
      return unless ScrumSchedulerLease.due?
      return unless ScrumSchedulerLease.claim!(ScrumSchedulerLease.default_owner)

      begin
        Scrum::SchedulerTickJob.perform_later
      ensure
        ScrumSchedulerLease.release!
      end
    rescue StandardError => e
      # Never break a page because the scheduler could not tick.
      Rails.logger.warn("Scrum scheduler tick skipped: #{e.class}: #{e.message}")
    end

  end
end
