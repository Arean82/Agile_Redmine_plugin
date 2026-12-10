# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class ChangePendingEffortsEffort < ActiveRecord::Migration[4.2]
  def self.up
    change_column :pending_efforts, :effort, :float
  end

  def self.down
    change_column :pending_efforts, :effort, :integer
  end
end