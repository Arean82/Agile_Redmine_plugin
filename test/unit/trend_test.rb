# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Trend helpers behind the trend lines and the cycle time band.
class TrendTest < ActiveSupport::TestCase

  def test_moving_average_smooths_with_the_window
    assert_equal [1.0, 2.0, 3.0], Scrum::Trend.moving_average([1, 2, 3], 1)
    assert_equal [1.0, 1.5, 2.5], Scrum::Trend.moving_average([1, 2, 3], 2)
  end

  def test_standard_deviation_of_a_flat_series_is_zero
    assert_equal 0.0, Scrum::Trend.standard_deviation([4, 4, 4])
    assert_in_delta 0.8165, Scrum::Trend.standard_deviation([1, 2, 3]), 0.001
  end

  def test_band_needs_five_points
    short = Scrum::Trend.band([1, 2, 3], 3)
    assert_nil short[:sigma]
    assert_equal [], short[:upper]

    full = Scrum::Trend.band([1, 2, 3, 4, 5], 3)
    assert_not_nil full[:sigma]
    assert_equal 5, full[:upper].size
    assert(full[:lower].all? { |value| value >= 0.0 })
  end

  def test_bucketed_averages_by_interval
    series = [{:date => Date.new(2026, 12, 14), :value => 1},
              {:date => Date.new(2026, 12, 15), :value => 3},
              {:date => Date.new(2026, 12, 21), :value => 5}]

    weekly = Scrum::Trend.bucketed(series, 'week')

    assert_equal([Date.new(2026, 12, 14), Date.new(2026, 12, 21)], weekly.map { |row| row[:date] })
    assert_equal([2.0, 5.0], weekly.map { |row| row[:value] })
  end
end
