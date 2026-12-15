# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Definition of Ready lines: checked before a PBI is allowed into a sprint, the
# mirror image of the Definition of Done lines.
class CreateAgileDorItems < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_dor_items do |t|
      t.integer :project_id, :null => false
      t.string :label, :null => false
      t.integer :position
      t.boolean :required, :null => false, :default => false
      t.timestamps
    end
    add_index :agile_dor_items, :project_id
  end
end
