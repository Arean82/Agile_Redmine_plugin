# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# Two administrators editing the same schedule used to overwrite each other
# silently. An optimistic lock turns the second save into a visible conflict.
class AddLockVersionToScrumReportSchedules < ActiveRecord::Migration[4.2]
  def self.up
    add_column :scrum_report_schedules, :lock_version, :integer, :null => false, :default => 0
  end

  def self.down
    remove_column :scrum_report_schedules, :lock_version
  end
end
