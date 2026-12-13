# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class WbsRollupTest < ActiveSupport::TestCase
  Node = Struct.new(:id, :story_points, :estimated_hours, :pending_effort, :spent_hours, :done_ratio)

  def test_rolls_child_values_into_the_parent
    parent = Node.new(1, 0.0, 2.0, 1.0, 0.5, 0)
    child_a = Node.new(2, 3.0, 4.0, 2.0, 1.0, 100)
    child_b = Node.new(3, 5.0, 6.0, 3.0, 2.0, 50)
    rollups = Scrum::WbsRollup.compute([parent], {1 => [child_a, child_b], 2 => [], 3 => []})

    assert_equal 8.0, rollups[1][:story_points]
    assert_equal 12.0, rollups[1][:estimated_hours]
    assert_equal 6.0, rollups[1][:pending_effort]
    assert_equal 3.5, rollups[1][:spent_hours]
    assert_equal 70, rollups[1][:done_ratio]
  end

  def test_leaf_keeps_its_own_values
    leaf = Node.new(4, 2.0, 3.0, 1.5, 0.5, 40)
    rollups = Scrum::WbsRollup.compute([leaf], {4 => []})
    assert_equal 2.0, rollups[4][:story_points]
    assert_equal 40, rollups[4][:done_ratio]
  end
end
