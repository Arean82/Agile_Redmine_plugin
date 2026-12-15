# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Moving average, standard deviation band and period trend lines for the charts.
  class Trend
    def self.moving_average(values, window)
      width = window.to_i
      width = 1 if width < 1
      values.each_with_index.map do |_value, index|
        slice = values[[index - width + 1, 0].max..index] || []
        (slice.sum / slice.size.to_f)
      end
    end

    def self.standard_deviation(values)
      return 0.0 if values.empty?

      mean = values.sum / values.size.to_f
      Math.sqrt(values.sum { |value| (value - mean)**2 } / values.size.to_f)
    end

    # Rolling average with a one-sigma band around it. Appears from five points,
    # the same threshold the cycle time chart uses.
    def self.band(values, window)
      if values.size < 5
        return {:average => moving_average(values, window), :sigma => nil, :upper => [], :lower => []}
      end

      sigma = standard_deviation(values)
      averages = moving_average(values, window)
      {:average => averages, :sigma => sigma.round(2),
       :upper => averages.map { |value| (value + sigma).round(2) },
       :lower => averages.map { |value| [value - sigma, 0.0].max.round(2) }}
    end

    # Average of a [{:date, :value}] series per interval bucket.
    def self.bucketed(series, interval)
      groups = Hash.new { |hash, key| hash[key] = [] }
      series.each do |row|
        groups[ChartOptions.bucket(row[:date], interval)] << row[:value].to_f
      end
      groups.keys.sort.map do |key|
        {:date => key, :value => (groups[key].sum / groups[key].size).round(2)}
      end
    end
  end
end
