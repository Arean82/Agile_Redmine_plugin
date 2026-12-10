# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class CreateSprintEfforts < ActiveRecord::Migration[4.2]
  def self.up
    create_table :sprint_efforts, :force => true do |t|
      t.column :sprint_id,        :integer,                           :null => false
      t.column :user_id,          :integer,                           :null => false
      t.column :date,             :date,                              :null => false
      t.column :effort,           :integer
    end

    add_index :sprint_efforts, [:sprint_id], :name => "sprint_efforts_sprint"
    add_index :sprint_efforts, [:user_id], :name => "sprint_efforts_user"
    add_index :sprint_efforts, [:date], :name => "sprint_efforts_date"
  end

  def self.down
    drop_table :sprint_efforts
  end
end
