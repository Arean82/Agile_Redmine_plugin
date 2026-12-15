# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Retrospective action items used to be free text only. Tracking them as rows with
# an owner and a done date is what closes the improvement loop.
class CreateAgileRetroActions < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_retro_actions do |t|
      t.integer :sprint_id, :null => false
      t.integer :project_id, :null => false
      t.text :description, :null => false
      t.integer :owner_id
      t.date :due_date
      t.date :done_on
      t.integer :created_by_id
      t.timestamps
    end
    add_index :agile_retro_actions, :sprint_id
    add_index :agile_retro_actions, :project_id
  end
end
