# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class AddSprintsShared < ActiveRecord::Migration[4.2]
  def self.up
    add_column :sprints, :shared, :boolean, :default => false
    add_index :sprints, [:shared], :name => "sprints_shared"
  end

  def self.down
    remove_column :sprints, :shared
  end
end
