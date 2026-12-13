# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class CreateScrumPortfolioOrders < ActiveRecord::Migration[6.1]
  def change
    create_table :scrum_portfolio_orders do |t|
      t.integer :project_id, :null => false
      t.integer :position, :default => 0, :null => false
      t.timestamps :null => false
    end

    add_index :scrum_portfolio_orders, :project_id, :unique => true
  end
end
