# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class AddSprintsShared < ActiveRecord::Migration[4.2]
  def self.up
    add_column :sprints, :shared, :boolean, :default => false
    add_index :sprints, [:shared], :name => "sprints_shared"
  end

  def self.down
    remove_column :sprints, :shared
  end
end
