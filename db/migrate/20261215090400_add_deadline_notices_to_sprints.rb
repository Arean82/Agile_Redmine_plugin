# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Remembers when a sprint was reminded and when it was reported overdue, so the
# background job notifies each sprint once instead of once per run.
class AddDeadlineNoticesToSprints < ActiveRecord::Migration[6.1]
  def change
    add_column :sprints, :due_reminder_sent_on, :date
    add_column :sprints, :overdue_notified_on, :date
  end
end
