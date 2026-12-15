# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Lean classifies a stage, not a status: the same status can be a queue on one
# board and active work on another, so the classification sits on the column.
class AddStageTypeToScrumBoardColumns < ActiveRecord::Migration[6.1]
  def change
    add_column :scrum_board_columns, :stage_type, :string, :null => false, :default => 'working'
  end
end
