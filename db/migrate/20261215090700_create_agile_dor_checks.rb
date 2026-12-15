# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# A ticked Definition of Ready line on one PBI, with who ticked it and when.
class CreateAgileDorChecks < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_dor_checks do |t|
      t.integer :issue_id, :null => false
      t.integer :agile_dor_item_id, :null => false
      t.integer :checked_by_id
      t.datetime :checked_on
      t.timestamps
    end
    add_index :agile_dor_checks, :issue_id
    add_index :agile_dor_checks, [:issue_id, :agile_dor_item_id], :unique => true,
              :name => 'index_agile_dor_checks_on_issue_and_item'
  end
end
