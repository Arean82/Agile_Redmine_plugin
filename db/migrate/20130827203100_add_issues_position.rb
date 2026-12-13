# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class AddIssuesPosition < ActiveRecord::Migration[4.2]
  def self.up
    add_column :issues, :position, :integer
    add_index :issues, [:position], :name => "issues_position"
  end

  def self.down
    remove_column :issues, :position
  end
end
