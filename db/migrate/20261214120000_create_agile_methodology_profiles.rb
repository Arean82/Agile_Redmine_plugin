# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateAgileMethodologyProfiles < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_methodology_profiles do |t|
      t.integer :project_id, :null => false
      t.string :methodology, :null => false
      t.timestamps
    end
    add_index :agile_methodology_profiles, :project_id, :unique => true
  end
end
