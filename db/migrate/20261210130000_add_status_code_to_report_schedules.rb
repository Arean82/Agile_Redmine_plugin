# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# last_status stays as the human readable detail; the new column carries a stable
# code so monitoring can act on it without parsing English.
class AddStatusCodeToReportSchedules < ActiveRecord::Migration[4.2]
  def self.up
    add_column :scrum_report_schedules, :last_status_code, :string
    add_column :scrum_report_schedules, :last_status_at, :datetime
  end

  def self.down
    remove_column :scrum_report_schedules, :last_status_at
    remove_column :scrum_report_schedules, :last_status_code
  end
end
