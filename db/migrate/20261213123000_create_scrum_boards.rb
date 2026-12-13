# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateScrumBoards < ActiveRecord::Migration[6.1]
  def change
    create_table :scrum_boards do |t|
      t.integer :project_id, :null => false
      t.string :name, :null => false
      t.integer :position, :default => 0, :null => false
      t.timestamps :null => false
    end

    add_index :scrum_boards, [:project_id, :name], :unique => true

    create_table :scrum_board_columns do |t|
      t.integer :scrum_board_id, :null => false
      t.integer :status_id, :null => false
      t.integer :position, :default => 0, :null => false
      t.integer :wip_limit
      t.string :policy
      t.timestamps :null => false
    end

    add_index :scrum_board_columns, [:scrum_board_id, :status_id], :unique => true,
                                                                  :name => 'index_scrum_board_columns_on_board_and_status'
  end
end
