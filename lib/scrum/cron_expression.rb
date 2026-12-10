# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  # Standard five-field cron: minute hour day-of-month month day-of-week.
  # Parsing uses string operations only, matching this codebase's rule against
  # pattern matching for request and configuration input.
  class CronExpression

    FIELDS = [
      {:name => 'minute', :min => 0, :max => 59},
      {:name => 'hour', :min => 0, :max => 23},
      {:name => 'day of month', :min => 1, :max => 31},
      {:name => 'month', :min => 1, :max => 12},
      {:name => 'day of week', :min => 0, :max => 7}
    ].freeze

    # A minute-by-minute search over 400 days covers every cron that recurs at
    # least yearly, which is the widest interval a report can sensibly use.
    SEARCH_MINUTES = 400 * 24 * 60

    attr_reader :source

    def initialize(source)
      @source = source.to_s.strip
      @values = parse!(@source)
    end

    def valid?
      !@values.nil?
    end

    def errors
      @errors || []
    end

    # First matching minute strictly after the given time, in that time's zone.
    def next_after(time)
      return nil unless valid?
      candidate = time.change(:sec => 0) + 60
      SEARCH_MINUTES.times do
        return candidate if matches?(candidate)
        candidate += 60
      end
      nil
    end

    def matches?(time)
      return false unless valid?
      @values[0].include?(time.min) &&
        @values[1].include?(time.hour) &&
        @values[2].include?(time.day) &&
        @values[3].include?(time.month) &&
        @values[4].include?(weekday(time))
    end

    # Human summary without a pattern match, used in the admin list.
    def describe
      return '' unless valid?
      minutes = @values[0]
      hours = @values[1]
      if minutes.size == 1 && hours.size == 1
        format('%02d:%02d', hours.first, minutes.first)
      elsif minutes.size == 1
        format('%02d minutes past every hour', minutes.first)
      else
        @source
      end
    end

    private

    def weekday(time)
      time.wday
    end

    def parse!(text)
      fields = text.split(' ')
      if fields.size != FIELDS.size
        @errors = [I18n.t(:error_cron_field_count, :count => FIELDS.size)]
        return nil
      end
      parsed = []
      fields.each_with_index do |field, index|
        values = parse_field(field, FIELDS[index])
        return nil if values.nil?
        values = normalise_weekday(values) if index == weekday_index
        parsed << values
      end
      parsed
    end

    def weekday_index
      FIELDS.size - 1
    end

    # Cron allows both 0 and 7 for Sunday, but Date#wday only returns 0..6, so 7
    # has to be folded or a "0 9 * * 7" schedule would validate and never fire.
    def normalise_weekday(values)
      values.map { |value| value == 7 ? 0 : value }.uniq.sort
    end

    def parse_field(field, spec)
      return nil if field.to_s.empty?
      collected = []
      field.split(',').each do |part|
        values = parse_part(part, spec)
        return nil if values.nil?
        collected.concat(values)
      end
      return nil if collected.empty?
      collected.uniq.sort
    end

    def parse_part(part, spec)
      step = 1
      base = part
      if part.include?('/')
        base, step_text = part.split('/', 2)
        return invalid(I18n.t(:error_cron_step, :field => spec[:name])) unless integer?(step_text)
        step = step_text.to_i
        return invalid(I18n.t(:error_cron_step, :field => spec[:name])) if step < 1
      end

      first, last = range_bounds(base, spec)
      return invalid(I18n.t(:error_cron_range, :field => spec[:name])) if first.nil?
      return invalid(I18n.t(:error_cron_range, :field => spec[:name])) if last > spec[:max]

      result = []
      value = first
      while value <= last
        result << value
        value += step
      end
      result
    end

    def range_bounds(base, spec)
      if base == '*'
        [spec[:min], spec[:max]]
      elsif base.include?('-')
        from_text, to_text = base.split('-', 2)
        return [nil, nil] unless integer?(from_text) && integer?(to_text)
        from = from_text.to_i
        to = to_text.to_i
        return [nil, nil] if from < spec[:min] || to < from
        [from, to]
      else
        return [nil, nil] unless integer?(base)
        value = base.to_i
        return [nil, nil] if value < spec[:min] || value > spec[:max]
        [value, value]
      end
    end

    def integer?(text)
      return false if text.nil? || text.empty?
      text.each_char { |char| return false unless char >= '0' && char <= '9' }
      true
    end

    def invalid(message)
      @errors ||= []
      @errors << message
      nil
    end

  end
end
