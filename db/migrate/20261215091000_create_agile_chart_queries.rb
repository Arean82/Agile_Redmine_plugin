# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Saved chart views: a user's named chart options (unit, interval, cycle statuses)
# so the same combination can be re-applied instead of set again by hand.
class CreateAgileChartQueries < ActiveRecord::Migration[6.1]
  def change
    create_table :agile_chart_queries do |t|
      t.column :user_id, :integer, :null => false
      t.column :project_id, :integer
      t.column :name, :string, :null => false
      t.column :options_json, :text
      t.column :created_on, :datetime
      t.column :updated_on, :datetime
    end
    add_index :agile_chart_queries, :user_id
    add_index :agile_chart_queries, :project_id
  end
end
