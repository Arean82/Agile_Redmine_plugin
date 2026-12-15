# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Read-only tools of the plugin's MCP endpoint. Each tool answers data that the
  # plugin computes for its own pages; nothing here writes, and every project is
  # looked up through Project.visible so a token can only read what a visible
  # project would show.
  class McpTools
    TOOLS = {
      'agile_project_progress' => {
        'description' => 'Delivered progress of a project: percentage, closed and total issues, method.',
        'parameters' => {
          'type' => 'object',
          'properties' => {'project' => {'type' => 'string', 'description' => 'Project identifier or id'}},
          'required' => ['project']
        }
      },
      'agile_sprint_list' => {
        'description' => 'Sprints of a project with status, dates and sprint goal.',
        'parameters' => {
          'type' => 'object',
          'properties' => {'project' => {'type' => 'string', 'description' => 'Project identifier or id'},
                           'status' => {'type' => 'string', 'enum' => %w(open closed active)}},
          'required' => ['project']
        }
      },
      'agile_sprint_velocity' => {
        'description' => 'Story points scope and done per sprint for the last completed sprints.',
        'parameters' => {
          'type' => 'object',
          'properties' => {'project' => {'type' => 'string', 'description' => 'Project identifier or id'},
                           'limit' => {'type' => 'integer', 'description' => 'Sprints to include, default 6'}},
          'required' => ['project']
        }
      },
      'agile_release_burndown' => {
        'description' => 'Release burndown of one project version: committed points, closed and remaining.',
        'parameters' => {
          'type' => 'object',
          'properties' => {'project' => {'type' => 'string', 'description' => 'Project identifier or id'},
                           'version_id' => {'type' => 'integer', 'description' => 'Version id'}},
          'required' => ['project', 'version_id']
        }
      },
      'agile_issue_history' => {
        'description' => 'Journaled changes of status, assignee, sprint, done ratio, estimate and story points of one issue, with the time spent in each status.',
        'parameters' => {
          'type' => 'object',
          'properties' => {'issue_id' => {'type' => 'integer'}},
          'required' => ['issue_id']
        }
      },
      'agile_issue_timeline' => {
        'description' => 'History of up to 100 issues over a window: events (initial, changes, final) or durations in seconds per status.',
        'parameters' => {
          'type' => 'object',
          'properties' => {'issue_ids' => {'type' => 'array', 'items' => {'type' => 'integer'}},
                           'mode' => {'type' => 'string', 'enum' => %w(events durations)},
                           'from' => {'type' => 'string', 'description' => 'ISO 8601 timestamp'},
                           'to' => {'type' => 'string', 'description' => 'ISO 8601 timestamp'}},
          'required' => ['issue_ids']
        }
      }
    }.freeze

    def self.definitions
      TOOLS.map { |name, spec| {'name' => name, 'description' => spec['description'],
                                'inputSchema' => spec['parameters']} }
    end

    def self.call(name, arguments)
      args = arguments.is_a?(Hash) ? arguments : {}
      case name.to_s
      when 'agile_project_progress' then project_progress(args)
      when 'agile_sprint_list' then sprint_list(args)
      when 'agile_sprint_velocity' then sprint_velocity(args)
      when 'agile_release_burndown' then release_burndown(args)
      when 'agile_issue_history' then issue_history(args)
      when 'agile_issue_timeline' then issue_timeline(args)
      else raise ArgumentError, "unknown tool #{name.inspect}"
      end
    end

    def self.project_progress(args)
      project = visible_project(args['project'])
      return {:error => "project #{args['project']} was not found or is not visible"} if project.nil?

      result = Scrum::ProjectProgress.for(project)
      {:project => project.identifier, :percentage => result[:percentage],
       :closed => result[:closed], :total => result[:total], :method => result[:method]}
    end

    def self.sprint_list(args)
      project = visible_project(args['project'])
      return {:error => "project #{args['project']} was not found or is not visible"} if project.nil?

      sprints = project.sprints
      sprints = sprints.where(:status => args['status']) if %w(open closed).include?(args['status'].to_s)
      if args['status'].to_s == 'active'
        today = Date.today
        sprints = sprints.where(:status => 'open')
                         .where('sprint_start_date <= ? AND sprint_end_date >= ?', today, today)
      end

      {:project => project.identifier,
       :sprints => sprints.map { |sprint|
         {:id => sprint.id, :name => sprint.name, :status => sprint.agile_status,
          :start_date => sprint.sprint_start_date, :end_date => sprint.sprint_end_date,
          :goal => sprint.sprint_goal}
       }}
    end

    def self.sprint_velocity(args)
      project = visible_project(args['project'])
      return {:error => "project #{args['project']} was not found or is not visible"} if project.nil?

      limit = args['limit'].to_i
      limit = 6 if limit <= 0
      {:project => project.identifier,
       :sprints => Sprint.velocity_rows(project, [limit, 20].min).map { |row|
         {:sprint => row[:sprint].name, :status => row[:sprint].agile_status,
          :scope => row[:scope], :done => row[:done]}
       }}
    end

    def self.release_burndown(args)
      project = visible_project(args['project'])
      return {:error => "project #{args['project']} was not found or is not visible"} if project.nil?

      version = project.versions.find_by(:id => args['version_id'].to_i)
      return {:error => "version #{args['version_id']} was not found in #{project.identifier}"} if version.nil?

      series = Scrum::VersionBurndown.series(version)
      {:project => project.identifier, :version => version.name, :total => series[:total],
       :closed_issues => series[:closed], :remaining => series[:remaining].last,
       :from => series[:from], :to => series[:to]}
    end

    def self.issue_history(args)
      issue = Issue.visible.find_by(:id => args['issue_id'].to_i)
      return {:error => "issue #{args['issue_id']} was not found or is not visible"} if issue.nil?

      history = Scrum::IssueHistory.new(issue)
      {:issue_id => issue.id,
       :changes => history.changes.map { |row|
         {:at => row[:at].iso8601, :by => row[:by] && row[:by].name,
          :fields => row[:changes].map { |change|
            {:field => change[:label], :from => change[:from], :to => change[:to]}
          }}
       },
       :status_periods => history.status_periods.map { |period|
         {:status => period[:status], :seconds => period[:seconds]}
       }}
    end

    def self.issue_timeline(args)
      ids = Array(args['issue_ids']).map(&:to_i).reject(&:zero?).uniq.first(100)
      return {:error => 'issue_ids must contain at least one issue id'} if ids.empty?

      issues = Issue.visible.where(:id => ids).order(:id).to_a
      return {:error => 'none of the requested issues are visible'} if issues.empty?

      from = parse_time(args['from'])
      to = parse_time(args['to']) || Time.current
      mode = args['mode'].to_s == 'durations' ? 'durations' : 'events'
      builder = Scrum::IssuesTimeline.new(issues, :fields => %w(status_id assigned_to_id agile_sprint_id),
                                                  :from => from, :to => to, :mode => mode)
      {:mode => mode, :total => issues.size,
       :issues => issues.map { |issue|
         mode == 'durations' ? builder.durations_entry(issue) : builder.events_entry(issue)
       }}
    end

    def self.visible_project(value)
      text = value.to_s.strip
      return nil if text.empty?

      if text.to_i.to_s == text
        Project.visible.find_by(:id => text.to_i)
      else
        Project.visible.find_by(:identifier => text)
      end
    end

    def self.parse_time(value)
      return nil if value.to_s.strip.empty?

      Time.zone.parse(value.to_s)
    rescue ArgumentError
      nil
    end
  end
end
