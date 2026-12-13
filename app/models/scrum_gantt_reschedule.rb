# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The dates a reschedule changed, so it can be reverted. This is undo for
# scheduling, not issue deletion: nothing is removed, only dates are restored.
class ScrumGanttReschedule < ActiveRecord::Base
  belongs_to :project
  belongs_to :user

  validates :snapshot_json, :presence => true

  def snapshot
    JSON.parse(snapshot_json)
  rescue JSON::ParserError
    []
  end

  def self.record!(project, user, plan)
    return nil if plan.empty?

    entries = plan.map do |entry|
      { 'issue_id' => entry[:issue_id],
        'old_start_date' => entry[:old_start_date]&.to_s,
        'old_due_date' => entry[:old_due_date]&.to_s }
    end
    create!(:project_id => project.id, :user_id => user.id,
            :snapshot_json => entries.to_json, :created_at => Time.now)
  end

  def revert!
    restored = []
    snapshot.each do |entry|
      issue = project.issues.find_by(:id => entry['issue_id'])
      next if issue.nil?

      issue.init_journal(User.current)
      issue.start_date = entry['old_start_date'].presence
      issue.due_date = entry['old_due_date'].presence
      issue.save
      restored << issue.id
    end
    destroy
    restored
  end
end
