# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# Webhook failures used to exist only in the Rails log. Every attempt is stored
# so an administrator can see it and resend the payload.
class CreateScrumWebhookDeliveries < ActiveRecord::Migration[4.2]
  def self.up
    create_table :scrum_webhook_deliveries do |t|
      t.column :url, :string
      t.column :event, :string
      t.column :success, :boolean, :null => false, :default => false
      t.column :status_code, :integer
      t.column :message, :string
      t.column :payload, :text
      t.column :created_at, :datetime
    end

    add_index :scrum_webhook_deliveries, [:created_at],
              :name => "scrum_webhook_deliveries_created_at"
  end

  def self.down
    drop_table :scrum_webhook_deliveries
  end
end
