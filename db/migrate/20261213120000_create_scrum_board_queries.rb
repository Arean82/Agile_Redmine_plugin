# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateScrumBoardQueries < ActiveRecord::Migration[6.1]
  def change
    create_table :scrum_board_queries do |t|
      t.integer :user_id, :null => false
      t.string :name, :null => false
      t.text :filters_json
      t.text :color_rules_json
      t.timestamps :null => false
    end

    add_index :scrum_board_queries, [:user_id, :name], :unique => true
  end
end
