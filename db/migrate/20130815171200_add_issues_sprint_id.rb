# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class AddIssuesSprintId < ActiveRecord::Migration[4.2]
  def self.up
    add_column :issues, :sprint_id, :integer
    add_index :issues, [:sprint_id], :name => "issues_sprint_id"
  end

  def self.down
    remove_column :issues, :sprint_id
  end
end
