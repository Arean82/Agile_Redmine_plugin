# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class AddSprintsStatus < ActiveRecord::Migration[4.2]
  def self.up
    add_column :sprints, :status, :string, :limit => 10, :default => "open"
    add_index :sprints, [:status], :name => "sprints_status"
  end

  def self.down
    remove_column :sprints, :status
  end
end
