# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateSprintRetrospectives < ActiveRecord::Migration[4.2]
  def self.up
    create_table :sprint_retrospectives do |t|
      t.column :sprint_id, :integer, :null => false
      t.column :went_well, :text
      t.column :didnt_go_well, :text
      t.column :action_items, :text
      t.column :updated_by, :string
      t.column :updated_on, :datetime
    end

    add_index :sprint_retrospectives, [:sprint_id],
              :name => "sprint_retrospectives_sprint", :unique => true
  end

  def self.down
    drop_table :sprint_retrospectives
  end
end
