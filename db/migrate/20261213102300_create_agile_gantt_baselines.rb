# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateAgileGanttBaselines < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_gantt_baselines do |t|
      t.integer :project_id, :null => false
      t.string :name, :null => false
      t.text :snapshot_json, :null => false
      t.integer :created_by_id, :null => false
      t.timestamps :null => false
    end

    add_index :agile_gantt_baselines, :project_id
  end
end
