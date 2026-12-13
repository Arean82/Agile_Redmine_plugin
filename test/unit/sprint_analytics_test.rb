# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Covers the analytics that replaced the fabricated stats widgets:
# cumulative flow, burnup and lead/cycle time.
class SprintAnalyticsTest < ActiveSupport::TestCase

  def setup
    @sprint = Sprint.new(:name => 'Analytics',
                         :sprint_start_date => Date.new(2024, 1, 1),
                         :sprint_end_date => Date.new(2024, 1, 12))
  end

  def test_working_days_skips_non_working_days
    days = @sprint.send(:sprint_working_days)
    assert_equal days.sort, days
    days.each do |day|
      refute_includes Setting.non_working_week_days.collect { |d| (d == '7') ? 0 : d.to_i }, day.wday
    end
  end

  def test_cycle_time_stats_without_closed_issues
    stats = @sprint.cycle_time_stats
    assert_equal 0.0, stats[:lead_time]
    assert_equal 0.0, stats[:cycle_time]
    assert_equal 0, stats[:closed_count]
  end

  def test_status_counts_by_day_returns_one_entry_per_working_day
    result = @sprint.status_counts_by_day
    assert_equal @sprint.send(:sprint_working_days).size, result[:days].size
    assert(result[:days].all? { |day| day[:counts].is_a?(Hash) })
  end

  def test_burnup_by_day_returns_scope_and_completed_series
    series = @sprint.burnup_by_day
    assert_equal @sprint.send(:sprint_working_days).size, series.size
    series.each do |point|
      assert_equal 0.0, point[:scope]
      assert_equal 0.0, point[:completed]
    end
  end

  def test_sprint_destroy_does_not_destroy_issues
    association = Sprint.reflect_on_association(:issues)
    refute_equal :destroy, association.options[:dependent]
  end

end
