# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

# A user who opted out of scheduled reports. The audience filter removes their
# address from every delivery, so an administrator cannot override it.
class ScrumReportOptout < ActiveRecord::Base

  MAX_REASON_LENGTH = 255

  belongs_to :user

  validates_presence_of :user_id
  validates_uniqueness_of :user_id
  validates_length_of :reason, :maximum => MAX_REASON_LENGTH, :allow_nil => true

  before_create :stamp_created_on

  def self.opted_out_user_ids
    pluck(:user_id)
  end

  # Downcased addresses of opted-out users, so a typed address can be matched.
  def self.opted_out_emails
    User.where(:id => opted_out_user_ids).map { |user| user.mail.to_s.downcase }.reject(&:empty?)
  end

  def self.opted_out?(user)
    return false if user.nil?
    exists?(:user_id => user.id)
  end

  def self.opt_out!(user, reason = nil)
    return nil if user.nil?
    record = find_by(:user_id => user.id) || new(:user_id => user.id)
    record.reason = reason.to_s[0, MAX_REASON_LENGTH] if reason.present?
    record.save!
    record
  end

  def self.opt_in!(user)
    return 0 if user.nil?
    where(:user_id => user.id).delete_all
  end

  private

  def stamp_created_on
    self.created_on ||= Time.now
  end

end
