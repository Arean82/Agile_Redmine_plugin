# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateAgilePairSessions < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_pair_sessions do |t|
      t.integer :issue_id, :null => false
      t.integer :driver_id
      t.integer :navigator_id
      t.datetime :started_at, :null => false
      t.datetime :ended_at
      t.integer :created_by_id
    end
    add_index :agile_pair_sessions, [:issue_id, :started_at]
  end
end
