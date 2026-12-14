# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# The last build state reported for an issue by whatever runs the pipeline. Only
# the newest rows are kept, like the webhook and delivery logs.
class AgileCiStatus < ActiveRecord::Base
  KEEP_PER_ISSUE = 50

  STATES = %w[passed failed running canceled].freeze

  belongs_to :issue

  validates :issue_id, :presence => true
  validates :state, :presence => true, :inclusion => { :in => STATES }
  validate :url_is_a_web_address

  def url_is_a_web_address
    return if url.blank?

    errors.add(:url, :invalid) unless url.start_with?('http://', 'https://')
  end

  scope :recent, -> { order('reported_at DESC, id DESC') }

  def self.latest_for(issue_id)
    where(:issue_id => issue_id).recent.first
  end

  def self.record!(issue_id, state, ref = nil, url = nil, reported_at = nil, payload = nil)
    status = create!(:issue_id => issue_id, :state => state, :ref => ref, :url => url,
                     :reported_at => reported_at || Time.current,
                     :payload_json => payload.is_a?(String) ? payload : payload.to_json)
    prune!(issue_id)
    status
  rescue ActiveRecord::RecordInvalid
    nil
  end

  # Keep the newest KEEP_PER_ISSUE rows for one issue.
  def self.prune!(issue_id)
    ids = where(:issue_id => issue_id).recent.limit(KEEP_PER_ISSUE).pluck(:id)
    return if ids.empty?

    where(:issue_id => issue_id).where.not(:id => ids).delete_all
  end
end
