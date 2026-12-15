# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Scope burndown across a project's sprints: the remaining scope at the start of
  # each sprint, the work added to it, what it finished and what is carried on.
  # Estimated sprints left is the remaining scope over the average done.
  class ScopeBurndown
    def self.for_project(project, limit = nil)
      sprints = project.sprints.select { |sprint| sprint.sprint_start_date.present? }
                       .sort_by(&:sprint_start_date)
      sprints = sprints.last(limit) if limit

      rows = []
      carried = 0.0
      sprints.each do |sprint|
        scope = sprint.story_points.to_f
        done = sprint.closed_story_points.to_f
        added = [scope - carried, 0.0].max
        remaining = [carried + added - done, 0.0].max
        rows << {:sprint_id => sprint.id, :name => sprint.name, :scope => scope.round(2),
                 :start => carried.round(2), :added => added.round(2), :done => done.round(2),
                 :remaining => remaining.round(2)}
        carried = remaining
      end

      avg_done = rows.empty? ? 0.0 : (rows.sum { |row| row[:done] } / rows.size.to_f)
      avg_added = rows.empty? ? 0.0 : (rows.sum { |row| row[:added] } / rows.size.to_f)
      remaining = rows.empty? ? 0.0 : rows.last[:remaining]
      {
        :rows => rows,
        :remaining_scope => remaining.round(2),
        :avg_done => avg_done.round(2),
        :avg_added => avg_added.round(2),
        :estimated_sprints_left => avg_done.positive? ? (remaining / avg_done).ceil : nil
      }
    end
  end
end
