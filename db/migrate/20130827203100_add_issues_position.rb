# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class AddIssuesPosition < ActiveRecord::Migration[4.2]
  def self.up
    add_column :issues, :position, :integer
    add_index :issues, [:position], :name => "issues_position"
  end

  def self.down
    remove_column :issues, :position
  end
end
