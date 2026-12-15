# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Chart options are shared by every chart: an unknown unit falls back to issues
# and Auto picks an interval from the span of the data.
class ChartOptionsTest < ActiveSupport::TestCase

  def test_units_fall_back_to_issues
    assert_equal 'issues', Scrum::ChartOptions.units(nil)
    assert_equal 'story_points', Scrum::ChartOptions.units('story_points')
    assert_equal 'issues', Scrum::ChartOptions.units('bananas')
  end

  def test_unknown_interval_falls_back_to_day
    assert_equal 'day', Scrum::ChartOptions.interval(nil, 10)
    assert_equal 'week', Scrum::ChartOptions.interval('week', 10)
    assert_equal 'day', Scrum::ChartOptions.interval('fortnight', 10)
  end

  def test_auto_interval_follows_the_span
    assert_equal 'day', Scrum::ChartOptions.interval('auto', 10)
    assert_equal 'week', Scrum::ChartOptions.interval('auto', 60)
    assert_equal 'month', Scrum::ChartOptions.interval('auto', 400)
    assert_equal 'quarter', Scrum::ChartOptions.interval('auto', 2000)
    assert_equal 'year', Scrum::ChartOptions.interval('auto', 5000)
  end

  def test_buckets_start_on_the_period_boundary
    wednesday = Date.new(2026, 12, 16)
    assert_equal Date.new(2026, 12, 14), Scrum::ChartOptions.bucket(wednesday, 'week')
    assert_equal Date.new(2026, 12, 1), Scrum::ChartOptions.bucket(wednesday, 'month')
    assert_equal Date.new(2026, 10, 1), Scrum::ChartOptions.bucket(wednesday, 'quarter')
    assert_equal Date.new(2026, 1, 1), Scrum::ChartOptions.bucket(wednesday, 'year')
    assert_equal wednesday, Scrum::ChartOptions.bucket(wednesday, 'day')
  end

  def test_non_working_days_come_from_the_redmine_setting
    with_settings :non_working_week_days => ['6', '7'] do
      assert_equal [6, 0], Scrum::ChartOptions.non_working_days
      refute Scrum::ChartOptions.working_day?(Date.new(2026, 12, 19))
      assert Scrum::ChartOptions.working_day?(Date.new(2026, 12, 16))
    end
  end
end
