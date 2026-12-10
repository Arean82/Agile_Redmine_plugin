# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class CreateScrumReportOptouts < ActiveRecord::Migration[4.2]
  def self.up
    create_table :scrum_report_optouts do |t|
      t.column :user_id, :integer, :null => false
      t.column :reason, :string
      t.column :created_on, :datetime
    end

    add_index :scrum_report_optouts, [:user_id],
              :name => "scrum_report_optouts_user", :unique => true
  end

  def self.down
    drop_table :scrum_report_optouts
  end
end
