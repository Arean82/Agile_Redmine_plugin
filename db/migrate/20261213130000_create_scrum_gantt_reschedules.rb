# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateScrumGanttReschedules < ActiveRecord::Migration[6.1]
  def change
    create_table :scrum_gantt_reschedules do |t|
      t.integer :project_id, :null => false
      t.integer :user_id, :null => false
      t.text :snapshot_json, :null => false
      t.datetime :created_at, :null => false
    end

    add_index :scrum_gantt_reschedules, [:project_id, :created_at]
  end
end
