# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The dependency graph layout must never draw an edge backwards: a successor is
# always in a later layer than its predecessor, and a cycle must not hang.
class DependencyGraphTest < ActiveSupport::TestCase

  IssueStub = Struct.new(:id, :subject)
  RelationStub = Struct.new(:issue_from_id, :issue_to_id, :relation_type)

  def layer_of(graph, issue_id)
    graph[:nodes].detect { |node| node[:issue_id] == issue_id }[:layer]
  end

  def test_chain_is_laid_out_left_to_right
    graph = Scrum::DependencyGraph.layout(
      [IssueStub.new(1, 'A'), IssueStub.new(2, 'B'), IssueStub.new(3, 'C')],
      [RelationStub.new(1, 2, 'precedes'), RelationStub.new(2, 3, 'blocks')]
    )

    assert_equal 0, layer_of(graph, 1)
    assert_equal 1, layer_of(graph, 2)
    assert_equal 2, layer_of(graph, 3)
  end

  def test_edges_always_point_to_a_later_layer
    graph = Scrum::DependencyGraph.layout(
      [IssueStub.new(1, 'A'), IssueStub.new(2, 'B'), IssueStub.new(3, 'C')],
      [RelationStub.new(1, 2, 'precedes'), RelationStub.new(1, 3, 'precedes'),
       RelationStub.new(2, 3, 'precedes')]
    )

    graph[:edges].each do |edge|
      assert layer_of(graph, edge[:to]) > layer_of(graph, edge[:from])
    end
  end

  def test_rows_do_not_overlap_inside_a_layer
    graph = Scrum::DependencyGraph.layout(
      [IssueStub.new(1, 'A'), IssueStub.new(2, 'B'), IssueStub.new(3, 'C')],
      [RelationStub.new(1, 2, 'precedes'), RelationStub.new(1, 3, 'precedes')]
    )

    rows = graph[:nodes].select { |node| node[:layer] == 1 }.map { |node| node[:row] }
    assert_equal rows.uniq, rows
  end

  def test_relations_that_do_not_schedule_are_not_edges
    graph = Scrum::DependencyGraph.layout(
      [IssueStub.new(1, 'A'), IssueStub.new(2, 'B')],
      [RelationStub.new(1, 2, 'relates')]
    )

    assert_equal [], graph[:edges]
  end

  def test_a_cycle_does_not_hang_and_keeps_every_node
    graph = Scrum::DependencyGraph.layout(
      [IssueStub.new(1, 'A'), IssueStub.new(2, 'B')],
      [RelationStub.new(1, 2, 'precedes'), RelationStub.new(2, 1, 'precedes')]
    )

    assert_equal [1, 2], graph[:nodes].map { |node| node[:issue_id] }.sort
  end
end
