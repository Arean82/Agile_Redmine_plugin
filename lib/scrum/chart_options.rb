# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Options every chart shares: the unit it measures, the interval it buckets by
  # and the non-working days the Redmine installation declares.
  class ChartOptions
    UNITS = %w(issues hours story_points).freeze
    INTERVALS = %w(day week month quarter year auto).freeze

    def self.units(value)
      candidate = value.to_s
      UNITS.include?(candidate) ? candidate : 'issues'
    end

    def self.interval(value, span_days = nil)
      candidate = value.to_s
      candidate = 'day' if candidate.empty?
      candidate = 'auto' unless INTERVALS.include?(candidate)
      return candidate unless candidate == 'auto'

      resolve_auto(span_days)
    end

    def self.resolve_auto(span_days)
      span = span_days.to_i
      return 'day' if span <= 31
      return 'week' if span <= 180
      return 'month' if span <= 1095
      return 'quarter' if span <= 3650

      'year'
    end

    def self.bucket(date, interval)
      day = date.to_date
      case interval.to_s
      when 'week'
        offset = (day.wday + 6) % 7
        day - offset
      when 'month' then Date.new(day.year, day.month, 1)
      when 'quarter'
        start_month = (((day.month - 1) / 3) * 3) + 1
        Date.new(day.year, start_month, 1)
      when 'year' then Date.new(day.year, 1, 1)
      else day
      end
    end

    def self.non_working_days
      ::Setting.non_working_week_days.map { |day| day == '7' ? 0 : day.to_i }
    end

    def self.working_day?(date)
      !non_working_days.include?(date.to_date.wday)
    end
  end
end
