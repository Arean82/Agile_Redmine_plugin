# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class CreateScrumRunnerHeartbeats < ActiveRecord::Migration[4.2]
  def self.up
    create_table :scrum_runner_heartbeats do |t|
      t.column :ran_at, :datetime, :null => false
      t.column :due_count, :integer, :null => false, :default => 0
      t.column :enqueued_count, :integer, :null => false, :default => 0
      t.column :status, :string
    end

    add_index :scrum_runner_heartbeats, [:ran_at],
              :name => "scrum_runner_heartbeats_ran_at"
  end

  def self.down
    drop_table :scrum_runner_heartbeats
  end
end
