# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class AddProjectsProductBacklogId < ActiveRecord::Migration[4.2]
  def self.up
    add_column :projects, :product_backlog_id, :integer
    add_index :projects, [:product_backlog_id], :name => "projects_product_backlog_id"
  end

  def self.down
    remove_column :projects, :product_backlog_id
  end
end
