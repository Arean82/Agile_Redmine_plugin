# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The sprint goal: what this sprint is meant to achieve, shown on the board, the
# review and in the agile_sprints API. `description` stays the free-text field
# the API already carries.
class AddSprintGoalToSprints < ActiveRecord::Migration[6.1]
  def change
    add_column :sprints, :sprint_goal, :text
  end
end
