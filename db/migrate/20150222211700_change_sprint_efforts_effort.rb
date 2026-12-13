# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class ChangeSprintEffortsEffort < ActiveRecord::Migration[4.2]
  def self.up
    change_column :sprint_efforts, :effort, :float
  end

  def self.down
    change_column :sprint_efforts, :effort, :integer
  end
end