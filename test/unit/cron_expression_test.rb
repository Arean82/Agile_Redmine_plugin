# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class CronExpressionTest < ActiveSupport::TestCase

  def expression(text)
    Scrum::CronExpression.new(text)
  end

  def test_accepts_standard_expressions
    ['0 9 1 * *', '*/5 * * * *', '0 0 * * 1-5', '30 8,12,18 * * *',
     '15 3 1,15 * *', '0 0 1 1 *', '0-30/10 * * * *'].each do |text|
      assert expression(text).valid?, "#{text} should be valid: #{expression(text).errors.inspect}"
    end
  end

  def test_rejects_malformed_expressions
    ['', '* * * *', '* * * * * *', '99 * * * *', '* 25 * * *',
     '* * 32 * *', '* * * 13 *', '* * * * 9', 'a * * * *', '*/0 * * * *',
     '5-1 * * * *'].each do |text|
      refute expression(text).valid?, "#{text.inspect} should be invalid"
    end
  end

  def test_reports_field_count_error
    assert expression('* * *').errors.any?
  end

  def test_next_after_advances_to_the_next_hour
    next_time = expression('0 * * * *').next_after(Time.utc(2026, 1, 1, 10, 42))
    assert_equal Time.utc(2026, 1, 1, 11, 0), next_time
  end

  def test_next_after_skips_to_the_requested_minute
    next_time = expression('*/15 * * * *').next_after(Time.utc(2026, 1, 1, 10, 31))
    assert_equal Time.utc(2026, 1, 1, 10, 45), next_time
  end

  def test_next_after_crosses_a_month_boundary
    next_time = expression('0 9 1 * *').next_after(Time.utc(2026, 1, 15, 12, 0))
    assert_equal Time.utc(2026, 2, 1, 9, 0), next_time
  end

  def test_next_after_respects_day_of_week
    next_time = expression('0 8 * * 1').next_after(Time.utc(2026, 1, 1, 12, 0))
    assert_equal 1, next_time.wday
    assert_equal 8, next_time.hour
  end

  def test_describe_summarises_a_fixed_time
    assert_equal '09:00', expression('0 9 * * *').describe
    assert_equal '09:00', expression('0 9 1 * *').describe
    assert_equal '*/5 * * * *', expression('*/5 * * * *').describe
  end

  # Cron allows both 0 and 7 for Sunday. Date#wday only returns 0..6, so 7 must be
  # folded to 0 or the schedule would validate and never fire.
  def test_seven_means_sunday
    next_time = expression('0 8 * * 7').next_after(Time.utc(2026, 1, 1, 12, 0))
    assert_not_nil next_time, '7 must resolve to a real weekday'
    assert_equal 0, next_time.wday
    assert_equal 8, next_time.hour
  end

  def test_seven_and_zero_select_the_same_day
    assert_equal expression('0 8 * * 0').next_after(Time.utc(2026, 1, 1, 12, 0)),
                 expression('0 8 * * 7').next_after(Time.utc(2026, 1, 1, 12, 0))
  end

  def test_a_full_week_range_still_covers_every_day
    values = expression('0 8 * * *').send(:parse!, '0 8 * * *')
    assert_equal [0, 1, 2, 3, 4, 5, 6], values[4]
  end

  def test_zero_to_seven_does_not_duplicate_sunday
    values = expression('0 8 * * 0-7').send(:parse!, '0 8 * * 0-7')
    assert_equal [0, 1, 2, 3, 4, 5, 6], values[4]
  end

end
