# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Snapshot of the plugin settings that demo:configure overwrote, so demo:unconfigure
# can put them back instead of leaving the installation configured for a demo.
class AgileDemoSettingSnapshot < ActiveRecord::Base
  SETTING_KEYS = %w[story_points_custom_field_id class_of_service_custom_field_id
                    blocked_custom_field_id pbi_tracker_ids task_tracker_ids
                    task_status_ids pbi_status_ids
                    spike_tracker_ids refactor_tracker_ids].freeze

  class << self
    def current
      order(:id).last
    end

    def record!(previous_values, applied_values, created_custom_field_ids = [])
      create!(:previous_values => JSON.generate(previous_values),
              :applied_values => JSON.generate(applied_values),
              :created_custom_field_ids => JSON.generate(created_custom_field_ids))
    end

    # Returns the settings hash to write back plus the keys left untouched because
    # somebody changed them after the demo configured them.
    def plan_restore(current_values, previous_values, applied_values)
      restored = current_values.dup
      kept = []
      SETTING_KEYS.each do |key|
        next unless current_values.key?(key)

        unless normalise(current_values[key]) == normalise(applied_values[key])
          kept << key
          next
        end

        if previous_values.key?(key)
          restored[key] = previous_values[key]
        else
          restored.delete(key)
        end
      end
      [restored, kept]
    end

    def normalise(value)
      value.is_a?(Array) ? value.map(&:to_s) : value.to_s
    end
  end

  def previous
    decode(read_attribute(:previous_values), {})
  end

  def applied
    decode(read_attribute(:applied_values), {})
  end

  def created_field_ids
    decode(read_attribute(:created_custom_field_ids), []).map(&:to_i)
  end

  private

  def decode(raw, fallback)
    return fallback if raw.blank?

    parsed = JSON.parse(raw)
    parsed.is_a?(fallback.class) ? parsed : fallback
  rescue JSON::ParserError
    fallback
  end
end
