# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class CreateScrumReportSchedules < ActiveRecord::Migration[4.2]
  def self.up
    create_table :scrum_report_schedules do |t|
      t.column :name, :string, :null => false
      t.column :cron, :string, :null => false
      t.column :timezone, :string
      t.column :scope_type, :string, :null => false, :default => 'all_projects'
      t.column :project_id, :integer
      t.column :audience, :string, :null => false, :default => 'project_members'
      t.column :audience_ids, :string
      t.column :emails, :text
      t.column :attach_pdf, :boolean, :null => false, :default => false
      t.column :enabled, :boolean, :null => false, :default => true
      t.column :last_run_at, :datetime
      t.column :last_status, :string
      t.column :next_run_at, :datetime
      t.column :author_id, :integer
      t.column :created_on, :datetime
      t.column :updated_on, :datetime
    end

    add_index :scrum_report_schedules, [:enabled, :next_run_at],
              :name => "scrum_report_schedules_due"
    add_index :scrum_report_schedules, [:project_id],
              :name => "scrum_report_schedules_project"
  end

  def self.down
    drop_table :scrum_report_schedules
  end
end
