# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# One webhook attempt, successful or not, with the payload kept so an
# administrator can resend it after the receiver has been fixed.
class ScrumWebhookDelivery < ActiveRecord::Base

  KEEP_ROWS = 200
  DETAIL_LIMIT = 255

  validates_presence_of :url

  def self.record!(url, event, success, status_code, message, payload)
    detail = describe(success, status_code, message)
    delivery = create!(:url => url.to_s,
                       :event => event.to_s,
                       :success => !!success,
                       :status_code => status_code,
                       :message => detail,
                       :payload => payload.is_a?(String) ? payload : payload.to_json,
                       :created_at => Time.now)
    trim!
    delivery
  rescue StandardError => e
    # The log must never be the reason a webhook fails.
    Rails.logger.error("Scrum webhook log write failed: #{e.class}: #{e.message}")
    nil
  end

  def self.describe(success, status_code, message)
    return "HTTP #{status_code}" if success
    text = message.to_s
    text = "HTTP #{status_code}" if text.empty? and status_code
    text.length > DETAIL_LIMIT ? text[0, DETAIL_LIMIT] : text
  end

  def self.recent(limit = 20)
    order('created_at DESC').limit(limit)
  end

  def self.trim!(keep = KEEP_ROWS)
    ids = order('created_at DESC').limit(keep).pluck(:id)
    return if ids.empty?
    where.not(:id => ids).delete_all
  end

  def parsed_payload
    return nil if payload.blank?
    JSON.parse(payload)
  rescue StandardError
    nil
  end

  # Resends the stored payload through the same queued path as a live event.
  def retry!
    resendable = parsed_payload
    return false if resendable.nil?
    Scrum::WebhookDeliveryJob.perform_later(url, resendable)
    true
  end

end
