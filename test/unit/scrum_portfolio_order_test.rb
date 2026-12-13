# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Portfolio ordering lives in a plugin table so Redmine's projects table is never
# touched: ordered projects come first in their stored order, the rest by name.
class ScrumPortfolioOrderTest < ActiveSupport::TestCase

  fixtures :projects

  def setup
    @first = Project.find(1)
    @second = Project.find(2)
  end

  def test_recording_a_position_upserts
    ScrumPortfolioOrder.record!(@first, 2)
    ScrumPortfolioOrder.record!(@first, 5)

    assert_equal 5, ScrumPortfolioOrder.find_by(:project_id => @first.id).position
    assert_equal 1, ScrumPortfolioOrder.where(:project_id => @first.id).count
  end

  def test_a_project_cannot_have_two_rows
    ScrumPortfolioOrder.create!(:project_id => @first.id, :position => 1)

    assert_not ScrumPortfolioOrder.new(:project_id => @first.id, :position => 2).valid?
  end

  def test_sorting_puts_ordered_projects_first_then_names
    ScrumPortfolioOrder.create!(:project_id => @second.id, :position => 1)

    sorted = ScrumPortfolioOrder.sort_projects([@first, @second])

    assert_equal @second.id, sorted.first.id
    assert_equal @first.id, sorted.last.id
  end

  def test_sorting_without_any_order_is_alphabetical
    sorted = ScrumPortfolioOrder.sort_projects([@second, @first])

    assert_equal sorted.map(&:name).sort_by(&:downcase), sorted.map(&:name)
  end

  def test_unknown_project_in_the_ordering_table_is_ignored
    sorted = ScrumPortfolioOrder.sort_projects([@first])

    assert_equal [@first], sorted
  end
end
