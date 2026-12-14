# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateAgileCiStatuses < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_ci_statuses do |t|
      t.integer :issue_id, :null => false
      t.string :ref
      t.string :state, :null => false
      t.string :url
      t.datetime :reported_at
      t.text :payload_json
    end
    add_index :agile_ci_statuses, [:issue_id, :reported_at]
  end
end
