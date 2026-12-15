# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Release burndown for a version: the story points (or issue count) still open
  # day by day, against the ideal line from the total at the start to zero on the
  # version due date. Calendar days, because a release usually spans several
  # sprints and their different calendars.
  class VersionBurndown

    MAX_DAYS = 366

    def self.series(version, options = {})
      unit = options[:unit].to_s == 'issues' ? 'issues' : 'story_points'
      issues = version.fixed_issues.visible.to_a
      from = options[:from] || earliest_date(issues)
      to = options[:to] || endpoint(version, from)
      from = to - MAX_DAYS if (to - from).to_i > MAX_DAYS

      days = (from..to).to_a
      total = issues.sum { |issue| weight(issue, unit) }
      remaining = days.map do |day|
        done = issues.sum do |issue|
          closed_on = closure_date(issue)
          closed_on && closed_on <= day ? weight(issue, unit) : 0.0
        end
        (total - done).round(2)
      end
      steps = [days.size - 1, 1].max
      ideal = days.each_with_index.map { |_day, index| (total * (1 - (index.to_f / steps))).round(2) }

      { :version_id => version.id, :version_name => version.name, :unit => unit,
        :from => from, :to => to, :days => days, :total => total.round(2),
        :remaining => remaining, :ideal => ideal,
        :closed => issues.count { |issue| closure_date(issue) } }
    end

    def self.earliest_date(issues)
      created = issues.filter_map { |issue| issue.created_on && issue.created_on.to_date }.min
      created || Date.today
    end

    # The version due date while it is ahead of us, today once it has passed or
    # when the version has none.
    def self.endpoint(version, from)
      due = version.effective_date
      to = [due, Date.today].compact.max
      to < from ? from : to
    end

    def self.weight(issue, unit)
      return 1.0 if unit == 'issues'

      points = issue.story_points.to_f
      points.positive? ? points : 1.0
    end

    def self.closure_date(issue)
      issue.closed_on && issue.closed_on.to_date
    end

  end
end
