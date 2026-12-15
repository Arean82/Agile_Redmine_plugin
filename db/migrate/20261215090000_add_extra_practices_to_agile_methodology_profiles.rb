# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Methodology preset + optional extra practices. A project can run Scrum and
# still turn on the Lean metrics, or Lean plus XP pairing, without a per-practice
# toggle for all of them.
class AddExtraPracticesToAgileMethodologyProfiles < ActiveRecord::Migration[6.1]
  def change
    add_column :agile_methodology_profiles, :extra_practices, :text
  end
end
