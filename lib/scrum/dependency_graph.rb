# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Layered layout for the dependency graph: nodes are issues, edges are the
  # relations that constrain a schedule. Layers are assigned by longest path, so
  # an edge always points at a later layer and the drawing cannot contradict the
  # dependencies.
  class DependencyGraph

    LAYER_WIDTH = 210
    ROW_HEIGHT = 42
    NODE_WIDTH = 170

    RELATION_TYPES = %w(precedes blocks).freeze

    def self.layout(issues, relations)
      nodes = issues.each_with_object({}) { |issue, memo| memo[issue.id] = issue }
      edges = relations.filter_map do |relation|
        next unless RELATION_TYPES.include?(relation.relation_type.to_s)

        from = relation.issue_from_id
        to = relation.issue_to_id
        next unless nodes.key?(from) && nodes.key?(to) && from != to

        { :from => from, :to => to }
      end

      layers = assign_layers(nodes.keys, edges)
      rows = Hash.new(0)
      positioned = nodes.keys.sort_by { |id| [layers[id] || 0, id] }.map do |id|
        layer = layers[id] || 0
        row = rows[layer]
        rows[layer] += 1
        { :issue_id => id, :subject => nodes[id].subject,
          :layer => layer, :row => row,
          :x => layer * LAYER_WIDTH, :y => row * ROW_HEIGHT,
          :width => NODE_WIDTH, :height => ROW_HEIGHT - 10 }
      end

      { :nodes => positioned, :edges => edges,
        :width => [positioned.map { |node| node[:x] }.max.to_i + NODE_WIDTH + 20, 300].max,
        :height => [(rows.values.max.to_i * ROW_HEIGHT) + 20, 90].max }
    end

    # Longest-path layering; a cycle leaves the remaining nodes in layer 0 rather
    # than looping, and the caller can flag it from the edge count.
    def self.assign_layers(ids, edges)
      predecessors = Hash.new { |hash, key| hash[key] = [] }
      edges.each { |edge| predecessors[edge[:to]] << edge[:from] }

      layers = {}
      resolving = Set.new
      resolve = lambda do |id|
        return layers[id] if layers.key?(id)
        return 0 if resolving.include?(id)

        resolving << id
        layer = predecessors[id].map { |pred| resolve.call(pred) + 1 }.max || 0
        resolving.delete(id)
        layers[id] = layer
      end
      ids.each { |id| resolve.call(id) }
      layers
    end
  end
end
