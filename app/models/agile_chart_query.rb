# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# A named chart configuration: the chart options a user last worked with, stored
# per user (and per project when given), so applying them again is one click.
class AgileChartQuery < ActiveRecord::Base
  belongs_to :user

  OPTION_KEYS = %w(unit interval cycle_status_ids from to).freeze

  validates :name, :presence => true, :length => { :maximum => 100 }
  validates :name, :uniqueness => { :scope => [:user_id, :project_id] }

  def options
    parsed = JSON.parse(options_json.to_s)
    parsed.is_a?(Hash) ? parsed : {}
  rescue JSON::ParserError
    {}
  end

  def options=(value)
    hash = value.is_a?(Hash) ? value : {}
    self.options_json = hash.slice(*OPTION_KEYS).reject { |_k, v| v.nil? || v.to_s.strip.empty? }.to_json
  end

  def self.for_user(user, project = nil)
    scope = where(:user_id => user.id)
    project.nil? ? scope : scope.where(:project_id => project.id)
  end
end
