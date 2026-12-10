# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# A single lease row lets the plugin schedule itself without an OS cron job and
# without sending the same report from every web worker.
class CreateScrumSchedulerLeases < ActiveRecord::Migration[4.2]
  def self.up
    create_table :scrum_scheduler_leases do |t|
      t.column :owner, :string
      t.column :locked_until, :datetime
      t.column :last_tick_at, :datetime
      t.column :last_tick_by, :string
      t.column :tick_count, :integer, :null => false, :default => 0
    end

    ScrumSchedulerLease.reset_column_information
    ScrumSchedulerLease.create!(:id => 1, :tick_count => 0)
  end

  def self.down
    drop_table :scrum_scheduler_leases
  end
end
