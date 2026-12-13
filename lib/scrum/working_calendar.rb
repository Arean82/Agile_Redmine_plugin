# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Working-day arithmetic for the Gantt: Redmine's non-working weekdays plus the
  # holidays an administrator lists in the plugin settings. Nothing is assumed
  # about a country's calendar; the installation supplies it.
  class WorkingCalendar

    def self.non_working_weekdays
      Array(::Setting.non_working_week_days).map do |day|
        day.to_s == '7' ? 0 : day.to_i
      end.uniq
    end

    # Dates from the `gantt_holiday_dates` setting. Accepts an array of ISO
    # strings (what the settings form sends) and ignores anything unparsable.
    def self.holidays
      raw = Scrum::Setting.gantt_holiday_dates
      list = raw.is_a?(Array) ? raw : raw.to_s.split(',')
      list.filter_map do |entry|
        text = entry.to_s.strip
        next if text.empty?

        begin
          Date.parse(text)
        rescue ArgumentError, TypeError
          nil
        end
      end.to_set
    end

    def self.working_day?(date)
      return false if date.nil?

      !non_working_weekdays.include?(date.wday) && !holidays.include?(date)
    end

    def self.next_working_day(date)
      candidate = date
      candidate += 1 until working_day?(candidate)
      candidate
    end

    # Move by `count` working days; negative counts move backwards.
    def self.add_working_days(date, count)
      candidate = date
      step = count.negative? ? -1 : 1
      remaining = count.abs
      while remaining.positive?
        candidate += step
        remaining -= 1 if working_day?(candidate)
      end
      candidate
    end

    # Inclusive count of working days between two dates; 0 when `to` precedes
    # `from`.
    def self.working_days_between(from, to)
      return 0 if from.nil? || to.nil? || to < from

      (from..to).count { |date| working_day?(date) }
    end

    # Duration of an issue in working days, never less than one so a same-day
    # task still occupies a slot on the timeline.
    def self.duration_in_working_days(start_date, due_date)
      from = start_date || due_date
      to = due_date || start_date
      return 1 if from.nil?

      [working_days_between(from, to), 1].max
    end
  end
end
