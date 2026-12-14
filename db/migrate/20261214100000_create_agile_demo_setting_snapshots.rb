# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateAgileDemoSettingSnapshots < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_demo_setting_snapshots do |t|
      t.text :previous_values
      t.text :applied_values
      t.text :created_custom_field_ids
      t.timestamps
    end
  end
end
