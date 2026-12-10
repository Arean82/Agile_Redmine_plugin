# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# One row per delivery attempt. The schedule keeps only the latest status, so
# without this table a later success erases the record of an earlier failure.
class CreateScrumReportDeliveries < ActiveRecord::Migration[4.2]
  def self.up
    create_table :scrum_report_deliveries do |t|
      t.column :schedule_id, :integer, :null => false
      t.column :project_id, :integer
      t.column :recipient_count, :integer, :null => false, :default => 0
      t.column :status_code, :string
      t.column :detail, :string
      t.column :created_at, :datetime
    end

    add_index :scrum_report_deliveries, [:schedule_id, :created_at],
              :name => "scrum_report_deliveries_schedule"
  end

  def self.down
    drop_table :scrum_report_deliveries
  end
end
