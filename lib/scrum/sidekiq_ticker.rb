# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  # Runs the schedule tick as a daemon, inside the Sidekiq server process that the
  # deployment already supervises. Sidekiq is a long-running service, so the
  # schedules no longer depend on anybody loading a page, and no OS cron entry is
  # needed.
  #
  # Only the Sidekiq *server* registers these hooks, so web workers never start the
  # thread. The database lease still guards against two Sidekiq processes.
  class SidekiqTicker

    DEFAULT_INTERVAL = 60
    MIN_INTERVAL = 15

    class << self

      def install!
        return false unless sidekiq_available?
        sidekiq_module.configure_server do |config|
          config.on(:startup) { start! }
          config.on(:shutdown) { stop! }
        end
        true
      rescue StandardError => e
        Rails.logger.warn("Scrum scheduler daemon not installed: #{e.class}: #{e.message}")
        false
      end

      # Seam so the hook registration can be tested without the gem installed.
      def sidekiq_module
        Sidekiq
      end

      def sidekiq_available?
        require 'sidekiq'
        defined?(Sidekiq) && Sidekiq.respond_to?(:configure_server)
      rescue LoadError
        false
      end

      def running?
        @thread && @thread.alive?
      end

      def start!
        return false if running?
        @stopping = false
        @thread = Thread.new do
          Thread.current.abort_on_exception = false
          until @stopping
            begin
              tick_once
            rescue StandardError => e
              Rails.logger.error("Scrum scheduler daemon tick failed: #{e.class}: #{e.message}")
            end
            sleep interval
          end
        end
        true
      end

      def stop!
        @stopping = true
        thread = @thread
        @thread = nil
        thread.join(5) if thread
        true
      end

      # Waits for the next interval without sleeping, for tests and for the
      # "Run scheduler now" button.
      def tick_once
        return nil unless ScrumSchedulerLease.due?
        return nil unless ScrumSchedulerLease.claim!(owner)
        begin
          Scrum::ScheduleRunner.run!
        ensure
          ScrumSchedulerLease.release!
        end
      end

      def interval
        value = Scrum::Setting.respond_to?(:scheduler_interval_seconds) ? Scrum::Setting.scheduler_interval_seconds.to_i : 0
        value >= MIN_INTERVAL ? value : DEFAULT_INTERVAL
      end

      def owner
        "#{Socket.gethostname}:sidekiq:#{Process.pid}"
      rescue StandardError
        "sidekiq:#{Process.pid}"
      end

    end
  end
end
