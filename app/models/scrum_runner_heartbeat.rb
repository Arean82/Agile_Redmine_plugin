# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# One row per runner tick. The admin page reads the latest row to prove the OS
# cron entry is actually installed; without it a schedule list would claim runs
# that never happen.
class ScrumRunnerHeartbeat < ActiveRecord::Base

  KEEP_ROWS = 200

  def self.record!(due_count, enqueued_count, status = nil)
    beat = create!(:ran_at => Time.now, :due_count => due_count,
                   :enqueued_count => enqueued_count, :status => status)
    trim!
    beat
  end

  def self.latest
    order('ran_at DESC').first
  end

  def self.last_seen_at
    latest && latest.ran_at
  end

  def self.trim!
    ids = order('ran_at DESC').limit(KEEP_ROWS).pluck(:id)
    where.not(:id => ids).delete_all if ids.any?
  end

end
