# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Rolls story points, hours, pending effort, spent time and completion up a
  # WBS tree. Shared by the project-level and sprint/backlog WBS screens so the
  # two cannot drift apart.
  module WbsRollup
    module_function

    def compute(roots, children_by_parent)
      rollups = {}
      roots.each { |root| compute_node(root, children_by_parent, rollups) }
      rollups
    end

    def compute_node(issue, children_by_parent, rollups)
      children = children_by_parent[issue.id] || []
      child_rollups = children.map { |child| compute_node(child, children_by_parent, rollups) }

      own_sp = issue.respond_to?(:story_points) ? issue.story_points.to_f : 0.0
      own_est = issue.estimated_hours.to_f
      own_pend = issue.respond_to?(:pending_effort) ? issue.pending_effort.to_f : 0.0
      own_spent = issue.spent_hours.to_f

      if child_rollups.any?
        child_sp = child_rollups.sum { |rollup| rollup[:story_points] }
        story_points = child_sp > 0 ? child_sp : own_sp
        estimated = own_est + child_rollups.sum { |rollup| rollup[:estimated_hours] }
        pending = own_pend + child_rollups.sum { |rollup| rollup[:pending_effort] }
        spent = own_spent + child_rollups.sum { |rollup| rollup[:spent_hours] }
        done = weighted_done(child_rollups)
      else
        story_points = own_sp
        estimated = own_est
        pending = own_pend
        spent = own_spent
        done = issue.done_ratio.to_i
      end

      rollups[issue.id] = {
        :story_points => story_points.round(2),
        :estimated_hours => estimated.round(2),
        :pending_effort => pending.round(2),
        :spent_hours => spent.round(2),
        :done_ratio => done
      }
    end

    # Weight each child's completion by its estimate; fall back to a plain
    # average when no child has an estimate.
    def weighted_done(child_rollups)
      total_weight = child_rollups.sum { |rollup| rollup[:estimated_hours] }
      if total_weight > 0
        weighted = child_rollups.sum { |rollup| rollup[:done_ratio] * rollup[:estimated_hours] }
        (weighted / total_weight).round
      else
        (child_rollups.sum { |rollup| rollup[:done_ratio] } / child_rollups.size.to_f).round
      end
    end
  end
end
