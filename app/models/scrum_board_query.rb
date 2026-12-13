# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# A named board view: the filters a user works with, plus the colour rules that
# highlight what matters to them. Stored per user, never shared, so one person's
# saved view cannot change another's board.
class ScrumBoardQuery < ActiveRecord::Base
  belongs_to :user

  validates :name, :presence => true, :length => { :maximum => 100 }
  validates :name, :uniqueness => { :scope => :user_id }

  FILTER_KEYS = %w(query project_id status_id class_of_service swimlane).freeze
  COLOR_FIELDS = %w(class_of_service priority_id tracker_id assignee).freeze

  def filters
    parsed(filters_json, {})
  end

  def filters=(value)
    hash = value.is_a?(Hash) ? value : {}
    self.filters_json = hash.slice(*FILTER_KEYS).reject { |_k, v| v.to_s.strip.empty? }.to_json
  end

  def color_rules
    list = parsed(color_rules_json, [])
    return [] unless list.is_a?(Array)

    list.filter_map { |rule| normalise_rule(rule) }
  end

  def color_rules=(value)
    list = value.is_a?(Array) ? value : Array(value)
    rules = list.filter_map { |rule| normalise_rule(rule) }
    self.color_rules_json = rules.to_json
  end

  private

  def parsed(json, fallback)
    return fallback if json.nil? || json.to_s.strip.empty?

    value = JSON.parse(json)
    value.is_a?(fallback.class) ? value : fallback
  rescue JSON::ParserError
    fallback
  end

  # A rule is {field, value, color}; anything else is dropped rather than stored
  # half-formed and applied later.
  def normalise_rule(rule)
    return nil unless rule.is_a?(Hash)

    field = rule['field'].to_s
    value = rule['value'].to_s.strip
    color = rule['color'].to_s.strip
    return nil unless COLOR_FIELDS.include?(field) && value.present?
    return nil unless color.start_with?('#') && [4, 7].include?(color.length)

    { 'field' => field, 'value' => value, 'color' => color }
  end
end
