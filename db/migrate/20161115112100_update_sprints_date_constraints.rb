# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class UpdateSprintsDateConstraints < ActiveRecord::Migration[4.2]
  def self.up
    change_column :sprints, :sprint_start_date, :date, :null => true
    change_column :sprints, :sprint_end_date, :date, :null => true
    Sprint.where(:is_product_backlog => true).update_all(:sprint_start_date => nil, :sprint_end_date => nil)
  end

  def self.down
    Sprint.where(:sprint_start_date => nil).update_all(:sprint_start_date => Time.now)
    Sprint.where(:sprint_end_date => nil).update_all(:sprint_end_date => Time.now)
    change_column :sprints, :sprint_start_date, :date, :null => false
    change_column :sprints, :sprint_end_date, :date, :null => false
  end
end
