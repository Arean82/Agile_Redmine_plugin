# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# One pairing session on an issue: who drove, who navigated, and for how long.
# The XP practice that Redmine has no record of out of the box.
class AgilePairSession < ActiveRecord::Base
  belongs_to :issue
  belongs_to :driver, :class_name => 'User', :foreign_key => :driver_id
  belongs_to :navigator, :class_name => 'User', :foreign_key => :navigator_id
  belongs_to :created_by, :class_name => 'User', :foreign_key => :created_by_id

  validates :issue_id, :presence => true
  validates :started_at, :presence => true
  validates :driver_id, :presence => true
  validates :navigator_id, :presence => true
  validate :driver_and_navigator_are_different
  validate :ended_after_started
  validate :one_active_session_per_issue

  scope :active, -> { where(:ended_at => nil) }
  scope :recent, -> { order('started_at DESC') }

  # A pair is two people: the same user cannot drive and navigate at once.
  def driver_and_navigator_are_different
    return if driver_id.nil? || navigator_id.nil?
    return if driver_id != navigator_id

    errors.add(:navigator_id, :invalid)
  end

  def ended_after_started
    return if started_at.nil? || ended_at.nil?
    return if ended_at > started_at

    errors.add(:ended_at, :invalid)
  end

  # Only one session may be running on an issue: a second start would double
  # count the pairing minutes.
  def one_active_session_per_issue
    return if issue_id.nil? || ended_at.present?

    scope = AgilePairSession.where(:issue_id => issue_id, :ended_at => nil)
    scope = scope.where.not(:id => id) if persisted?
    errors.add(:base, :taken) if scope.exists?
  end

  # Minutes the pair spent together, rounded to one decimal. Nil while the
  # session is still open, because a running session has no duration yet.
  def minutes(finished_at = nil)
    return nil if ended_at.nil? && finished_at.nil?

    stop = ended_at || finished_at
    ((stop - started_at) / 60.0).round(1)
  end

  def stop!(at = Time.current)
    update!(:ended_at => at) if ended_at.nil?
    self
  end
end
