# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# Lets the plugin run its own schedule tick without an OS cron entry, while
# keeping the work to one process at a time: a web worker only proceeds after it
# wins a conditional UPDATE on the lease row.
class ScrumSchedulerLease < ActiveRecord::Base

  SINGLETON_ID = 1
  LEASE_SECONDS = 120
  MIN_INTERVAL_SECONDS = 15

  def self.lease
    find_by(:id => SINGLETON_ID)
  end

  # The row is created by the migration, but a restored or rebuilt database can
  # lose it, so recreate it rather than never scheduling again.
  def self.ensure_lease!
    lease || begin
      unscoped.create!(:id => SINGLETON_ID, :tick_count => 0)
      lease
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      lease
    end
  end

  def self.last_tick_at
    lease && lease.last_tick_at
  end

  def self.claim!(owner, seconds = LEASE_SECONDS)
    ensure_lease!
    now = Time.now
    updated = unscoped.where(:id => SINGLETON_ID)
                      .where('locked_until IS NULL OR locked_until < ?', now)
                      .update_all(:owner => owner, :last_tick_by => owner,
                                  :locked_until => now + seconds, :last_tick_at => now)
    updated == 1
  end

  # Runs the due schedules when this process wins the lease. Returns the runner
  # result, or nil when another process holds it.
  def self.tick!(owner = nil)
    return nil unless claim!(owner || default_owner)
    begin
      Scrum::ScheduleRunner.run!
    ensure
      release!
    end
  end

  def self.release!
    unscoped.where(:id => SINGLETON_ID)
            .update_all('locked_until = NULL, tick_count = tick_count + 1')
  end

  def self.default_owner
    "#{Socket.gethostname}:#{Process.pid}"
  rescue StandardError
    "pid:#{Process.pid}"
  end

  DAEMON_FRESH_SECONDS = 300

  # True when the Sidekiq daemon has ticked recently, which is what lets the
  # page-load hook stand down instead of being a second clock.
  def self.daemon_recent?
    current = lease
    return false if current.nil?
    return false unless current.last_tick_by.to_s.include?('sidekiq')
    return false if current.last_tick_at.nil?
    current.last_tick_at > DAEMON_FRESH_SECONDS.seconds.ago
  end

  def self.last_tick_by
    lease && lease.last_tick_by
  end

  # True when a tick is worth attempting: nothing has run within the configured
  # interval, so a busy site does not hammer the lease on every request. The
  # interval is the same one the daemon sleeps for, floored at the minimum.
  def self.due?
    last = last_tick_at
    last.nil? || last < interval_seconds.seconds.ago
  end

  def self.interval_seconds
    value = Scrum::Setting.respond_to?(:scheduler_interval_seconds) ? Scrum::Setting.scheduler_interval_seconds.to_i : 0
    value >= MIN_INTERVAL_SECONDS ? value : MIN_INTERVAL_SECONDS
  end

end
