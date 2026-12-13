# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Critical path over the issue dependency graph, using working-day durations.
  #
  # Only real scheduling dependencies are edges: `precedes` and `blocks` point
  # forward in time, `relates` and `duplicates` do not constrain a schedule and
  # are ignored. A cycle in the graph makes a critical path meaningless, so it is
  # detected and reported instead of producing arbitrary results.
  class GanttCriticalPath

    FORWARD_RELATIONS = %w(precedes blocks).freeze

    # Returns { :critical => [issue ids], :slack => { id => days }, :cycle => bool }
    def self.compute(issues, relations)
      by_id = issues.each_with_object({}) { |issue, memo| memo[issue.id] = issue }
      successors = Hash.new { |hash, key| hash[key] = [] }
      predecessors = Hash.new { |hash, key| hash[key] = [] }

      relations.each do |relation|
        next unless FORWARD_RELATIONS.include?(relation.relation_type.to_s)

        from = relation.issue_from_id
        to = relation.issue_to_id
        next unless by_id.key?(from) && by_id.key?(to)
        next if from == to

        successors[from] << to
        predecessors[to] << from
      end

      order, cycle = topological_order(by_id.keys, successors)
      return { :critical => [], :slack => {}, :cycle => true } if cycle

      durations = by_id.transform_values do |issue|
        WorkingCalendar.duration_in_working_days(issue.start_date, issue.due_date)
      end

      earliest_start = {}
      earliest_finish = {}
      order.each do |id|
        start = predecessors[id].map { |pred| earliest_finish[pred] || 0 }.max || 0
        earliest_start[id] = start
        earliest_finish[id] = start + durations[id]
      end

      project_end = earliest_finish.values.max || 0
      latest_finish = {}
      latest_start = {}
      order.reverse_each do |id|
        finish = successors[id].map { |succ| latest_start[succ] || project_end }.min
        finish = project_end if finish.nil?
        latest_finish[id] = finish
        latest_start[id] = finish - durations[id]
      end

      slack = by_id.keys.each_with_object({}) do |id, memo|
        memo[id] = latest_start[id].to_i - earliest_start[id].to_i
      end

      { :critical => slack.select { |_id, value| value.zero? }.keys.sort,
        :slack => slack,
        :cycle => false }
    end

    # Kahn's algorithm. Returns [order, cycle?]; nodes left unvisited mean a cycle.
    def self.topological_order(ids, successors)
      indegree = Hash.new(0)
      ids.each { |id| indegree[id] = 0 }
      ids.each do |id|
        successors[id].each { |succ| indegree[succ] += 1 }
      end

      queue = ids.select { |id| indegree[id].zero? }
      order = []
      until queue.empty?
        current = queue.shift
        order << current
        successors[current].each do |succ|
          indegree[succ] -= 1
          queue << succ if indegree[succ].zero?
        end
      end
      [order, order.size != ids.size]
    end
  end
end
