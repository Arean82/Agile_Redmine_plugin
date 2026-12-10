# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# The next sprint name used to be derived with a pattern match. It is now built
# from string operations and must keep the previous prefix/suffix behaviour.
class SprintNameTest < ActiveSupport::TestCase

  def test_increments_a_trailing_number
    assert_equal 'Sprint 2', Sprint.next_name_from('Sprint 1')
    assert_equal 'Sprint 10', Sprint.next_name_from('Sprint 9')
  end

  def test_keeps_a_suffix_after_the_number
    assert_equal 'Sprint 3 beta', Sprint.next_name_from('Sprint 2 beta')
  end

  def test_increments_the_last_number_only
    assert_equal 'Sprint 12 beta 4', Sprint.next_name_from('Sprint 12 beta 3')
  end

  def test_a_name_without_a_number_has_no_successor
    assert_nil Sprint.next_name_from('Sprint')
    assert_nil Sprint.next_name_from('')
    assert_nil Sprint.next_name_from(nil)
  end

  def test_a_leading_number_is_incremented
    assert_equal '2 Sprint', Sprint.next_name_from('1 Sprint')
  end

end
