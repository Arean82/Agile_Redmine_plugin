# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateAgileDodTables < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_dod_items do |t|
      t.integer :project_id, :null => false
      t.integer :position, :null => false, :default => 1
      t.string :label, :null => false
      t.boolean :required, :null => false, :default => true
      t.timestamps
    end
    add_index :agile_dod_items, :project_id

    create_table :agile_dod_checks do |t|
      t.integer :issue_id, :null => false
      t.integer :agile_dod_item_id, :null => false
      t.integer :checked_by_id
      t.datetime :checked_on
    end
    add_index :agile_dod_checks, [:issue_id, :agile_dod_item_id], :unique => true, :name => 'index_agile_dod_checks_on_issue_and_item'
  end
end
