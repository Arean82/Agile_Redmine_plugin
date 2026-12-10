# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class ChangeSprintsDates < ActiveRecord::Migration[4.2]
  def self.up
    rename_column :sprints, :start_date, :sprint_start_date
    rename_column :sprints, :end_date, :sprint_end_date
  end

  def self.down
    rename_column :sprints, :sprint_start_date, :start_date
    rename_column :sprints, :sprint_end_date, :end_date
  end
end