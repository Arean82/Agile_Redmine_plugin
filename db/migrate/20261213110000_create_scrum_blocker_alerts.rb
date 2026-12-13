# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateScrumBlockerAlerts < ActiveRecord::Migration[6.1]
  def change
    create_table :scrum_blocker_alerts do |t|
      t.integer :issue_id, :null => false
      t.date :alerted_on, :null => false
      t.timestamps :null => false
    end

    add_index :scrum_blocker_alerts, [:issue_id, :alerted_on], :unique => true
  end
end
