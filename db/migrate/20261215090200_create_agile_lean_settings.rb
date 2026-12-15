# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Per-project Lean settings: the flow-efficiency target and the optional waste
# reason custom field. A project without a row uses the defaults.
class CreateAgileLeanSettings < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_lean_settings do |t|
      t.integer :project_id, :null => false
      t.integer :flow_efficiency_target, :null => false, :default => 40
      t.integer :waste_custom_field_id
      t.timestamps
    end
    add_index :agile_lean_settings, :project_id, :unique => true
  end
end
