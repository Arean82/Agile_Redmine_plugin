# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class CsvSanitizerTest < ActiveSupport::TestCase

  def test_plain_text_is_untouched
    assert_equal 'Login page is broken', Scrum::CsvSanitizer.cell('Login page is broken')
  end

  def test_every_dangerous_prefix_is_guarded
    ['=cmd|calc', '+1+1', '-1+1', '@SUM(A1)', "\tx", "\rx"].each do |value|
      assert_equal "'#{value}", Scrum::CsvSanitizer.cell(value), "#{value.inspect} must be guarded"
    end
  end

  def test_numbers_are_untouched_so_story_points_survive
    assert_equal(-5, Scrum::CsvSanitizer.cell(-5))
    assert_equal 3.5, Scrum::CsvSanitizer.cell(3.5)
    assert_nil Scrum::CsvSanitizer.cell(nil)
  end

  def test_an_empty_string_is_untouched
    assert_equal '', Scrum::CsvSanitizer.cell('')
  end

  def test_a_dangerous_character_inside_the_text_is_not_guarded
    assert_equal 'a = b', Scrum::CsvSanitizer.cell('a = b')
  end

  def test_row_maps_every_cell
    assert_equal [1, "'=x", 'plain'], Scrum::CsvSanitizer.row([1, '=x', 'plain'])
  end

end
