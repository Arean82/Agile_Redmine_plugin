# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# One attempt to deliver one schedule to one project. Kept so a failure stays
# visible after a later success overwrites the schedule's last_status.
class ScrumReportDelivery < ActiveRecord::Base

  KEEP_PER_SCHEDULE = 50

  belongs_to :project

  validates_presence_of :schedule_id

  def self.record!(schedule_id, project_id, recipient_count, status_code, detail)
    delivery = create!(:schedule_id => schedule_id,
                       :project_id => project_id,
                       :recipient_count => recipient_count.to_i,
                       :status_code => status_code.to_s,
                       :detail => detail.to_s,
                       :created_at => Time.now)
    trim!(schedule_id)
    delivery
  rescue StandardError => e
    # Recording history must never turn a failed delivery into a different
    # failure, so the original error is the one that propagates.
    Rails.logger.error("Scrum delivery history write failed: #{e.class}: #{e.message}")
    nil
  end

  def self.recent_for(schedule_ids, per_schedule = 3)
    where(:schedule_id => Array(schedule_ids)).order('created_at DESC, id DESC')
                                             .group_by(&:schedule_id)
                                             .each_with_object({}) do |(id, rows), grouped|
      grouped[id] = rows.first(per_schedule)
    end
  end

  def self.trim!(schedule_id, keep = KEEP_PER_SCHEDULE)
    ids = where(:schedule_id => schedule_id).order('created_at DESC, id DESC').limit(keep).pluck(:id)
    return if ids.empty?
    where(:schedule_id => schedule_id).where.not(:id => ids).delete_all
  end

end
