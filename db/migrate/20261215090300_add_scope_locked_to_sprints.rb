# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# A sprint that has started and is locked refuses scope changes from users without
# manage_sprints, so the commitment cannot move under the team mid-sprint.
class AddScopeLockedToSprints < ActiveRecord::Migration[6.1]
  def change
    add_column :sprints, :scope_locked, :boolean, :null => false, :default => false
  end
end
