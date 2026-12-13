# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateScrumPokerVotes < ActiveRecord::Migration[6.1]
  def change
    create_table :scrum_poker_votes do |t|
      t.integer :issue_id, :null => false
      t.integer :user_id, :null => false
      t.float :story_points, :null => false
      t.boolean :revealed, :default => false, :null => false
      t.timestamps :null => false
    end

    add_index :scrum_poker_votes, [:issue_id, :user_id], :unique => true
  end
end
