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

  scope :active, -> { where(:ended_at => nil) }
  scope :recent, -> { order('started_at DESC') }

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
