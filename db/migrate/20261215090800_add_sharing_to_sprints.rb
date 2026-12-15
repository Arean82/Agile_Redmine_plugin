# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Sprint sharing vocabulary used by the agile_sprints API: the boolean `shared`
# stays and is derived from this value so existing queries keep working.
class AddSharingToSprints < ActiveRecord::Migration[6.1]
  def change
    add_column :sprints, :sharing, :string, :null => false, :default => 'none'
  end
end
