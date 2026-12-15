# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Delivered progress of a project. The method decides what is counted; a parent
  # project is the size-weighted average of its children plus its own issues, so a
  # large subproject weighs more than a small one. A project with no data answers 0.
  module ProjectProgress
    METHODS = %w(story_points issue_count estimate_hours weighted_priority).freeze
    PRIORITY_WEIGHTS = {1 => 1.0, 2 => 2.0, 3 => 3.0}.freeze

    def self.for(project, options = {})
      return empty_result if project.nil?

      method = resolve_method(options[:method])
      include_subtasks = options.key?(:include_subtasks) ? options[:include_subtasks] :
                          Scrum::Setting.project_progress_include_subtasks

      own = issues_for(project, include_subtasks)
      own_result = measure(own, method)
      children = project.children.to_a

      if children.empty?
        return own_result.merge(:breakdowns => breakdowns(own), :children => 0, :parent => false)
      end

      weighted = rollup(own_result, children, method, include_subtasks)
      weighted.merge(:breakdowns => breakdowns(own), :children => children.size, :parent => true,
                     :own_percentage => own_result[:percentage])
    end

    def self.resolve_method(value)
      method = (value || Scrum::Setting.project_progress_method).to_s
      return method if METHODS.include?(method)
      return 'issue_count' if Scrum::Setting.story_points_custom_field_id.nil?

      'story_points'
    end

    def self.issues_for(project, include_subtasks)
      issues = project.issues.visible.to_a
      unless include_subtasks
        issues = issues.select { |issue| issue.parent_id.nil? }
      end
      issues.reject { |issue| issue.sprint && issue.sprint.is_product_backlog }
    end

    def self.measure(issues, method)
      return empty_result.merge(:method => method) if issues.empty?

      total = 0.0
      closed = 0.0
      weight_total = 0.0
      weight_closed = 0.0
      issues.each do |issue|
        weight = weight_for(issue, method)
        total += 1.0
        done = issue.closed? ? 1.0 : (issue.done_ratio.to_f / 100.0)
        closed += done
        weight_total += weight
        weight_closed += weight * done
      end
      percentage = weight_total.positive? ? ((weight_closed / weight_total) * 100).round(1) : 0.0
      {:percentage => percentage, :total => issues.size,
       :closed => issues.count(&:closed?), :method => method,
       :weighting => weighting_name(method)}
    end

    def self.weight_for(issue, method)
      case method
      when 'story_points'
        points = issue.story_points.to_f
        points.positive? ? points : 1.0
      when 'estimate_hours'
        hours = issue.estimated_hours.to_f
        hours.positive? ? hours : 1.0
      when 'weighted_priority'
        PRIORITY_WEIGHTS.fetch(issue.priority_id, 1.0)
      else
        1.0
      end
    end

    def self.weighting_name(method)
      case method
      when 'story_points' then 'story_points'
      when 'estimate_hours' then 'estimated_hours'
      when 'weighted_priority' then 'priority'
      else 'issues'
      end
    end

    def self.rollup(own_result, children, method, include_subtasks)
      children = children.select { |child| child.visible? }
      size = own_result[:total].to_f
      weighted = own_result[:percentage] * size
      children.each do |child|
        child_issues = issues_for(child, include_subtasks)
        child_size = child_issues.size.to_f
        child_result = measure(child_issues, method)
        weighted += child_result[:percentage] * child_size
        size += child_size
      end
      percentage = size.positive? ? (weighted / size).round(1) : 0.0
      {:percentage => percentage, :total => size.round, :closed => own_result[:closed],
       :method => method, :weighting => weighting_name(method)}
    end

    def self.breakdowns(issues)
      {
        :by_tracker => group_by_field(issues, :tracker_id),
        :by_version => group_by_field(issues, :fixed_version_id),
        :by_priority => group_by_field(issues, :priority_id),
        :by_status => group_by_field(issues, :status_id)
      }
    end

    def self.group_by_field(issues, field)
      issues.group_by { |issue| issue.public_send(field) }.map do |key, rows|
        {:id => key, :total => rows.size, :closed => rows.count(&:closed?)}
      end
    end

    def self.empty_result
      {:percentage => 0.0, :total => 0, :closed => 0,
       :method => resolve_method(nil), :weighting => weighting_name(resolve_method(nil)),
       :breakdowns => {}, :children => 0, :parent => false}
    end
  end
end
