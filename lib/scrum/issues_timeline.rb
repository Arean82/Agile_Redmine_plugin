# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Issue history over a window, read from the journals only: the initial state, every
  # change with its time and author, the final state, and a durations mode that
  # answers seconds per status, per assignee and per status and assignee together.
  class IssuesTimeline
    FIELD_KEYS = {
      'status_id' => %w(attr status_id),
      'assigned_to_id' => %w(attr assigned_to_id),
      'agile_sprint_id' => %w(attr sprint_id),
      'estimated_hours' => %w(attr estimated_hours),
      'done_ratio' => %w(attr done_ratio),
      'fixed_version_id' => %w(attr fixed_version_id),
      'tracker_id' => %w(attr tracker_id),
      'priority_id' => %w(attr priority_id),
      'category_id' => %w(attr category_id),
      'parent_id' => %w(attr parent_id),
      'start_date' => %w(attr start_date),
      'due_date' => %w(attr due_date)
    }.freeze

    DEFAULT_FIELDS = %w(status_id assigned_to_id).freeze
    EVENTS_SECTIONS = %w(initial events final refs).freeze
    DURATION_SECTIONS = %w(initial span in_status by_assignee in_status_by_assignee
                           transitions sprint_enters final refs).freeze
    # Durations always need these three, whatever the caller asked to track.
    DURATION_TRACKING = %w(status_id assigned_to_id agile_sprint_id).freeze
    MAX_EVENTS = 5000

    def initialize(issues, fields:, from:, to:, mode: 'events', include: nil, count_only: false,
                   sprint_member: false)
      @issues = issues
      @fields = fields
      @from = from
      @to = to
      @mode = mode
      @include = Array(include).map(&:to_s).reject(&:empty?)
      @count_only = count_only
      @sprint_member = sprint_member
      @journals = {}
      @user_types = {}
    end

    def events_mode?
      @mode != 'durations'
    end

    def count_only?
      @count_only
    end

    def window
      {:from => @from && @from.utc.iso8601, :to => @to && @to.utc.iso8601}
    end

    def all_sections
      events_mode? ? EVENTS_SECTIONS : DURATION_SECTIONS
    end

    def unknown_sections
      @include - all_sections
    end

    def section?(name)
      @include.empty? || @include.include?(name)
    end

    def fields
      @fields.empty? ? DEFAULT_FIELDS : @fields
    end

    def story_points_key
      Scrum::Setting.story_points_custom_field_id.to_i.to_s
    end

    def field_for(prop_key, property)
      return 'story_points' if property == 'cf' && prop_key.to_s == story_points_key
      return nil unless property == 'attr'

      pair = FIELD_KEYS.find { |_name, keys| keys[1] == prop_key.to_s }
      pair && pair[0]
    end

    def output_key(name)
      case name
      when 'assigned_to_id' then 'assigned_to'
      when 'agile_sprint_id' then @sprint_member ? 'sprint_member' : 'sprint_id'
      else name
      end
    end

    def cast(name, value)
      return nil if value.nil? || value.to_s.empty?

      case name
      when 'status_id', 'assigned_to_id', 'agile_sprint_id', 'fixed_version_id', 'tracker_id',
           'priority_id', 'category_id', 'parent_id'
        value.to_i
      when 'estimated_hours', 'done_ratio', 'story_points'
        value.to_f
      else
        value.to_s
      end
    end

    # The value as the API prints it: the assignee is an {id, type} object, the
    # other fields are scalars.
    def present(name, value)
      return assignee_object(value) if name == 'assigned_to_id'

      cast(name, value)
    end

    def assignee_object(user_id)
      id = user_id.to_i
      return nil if id.zero?

      {:id => id, :type => user_type(id)}
    end

    def user_type(id)
      @user_types[id] ||= User.where(:id => id).pluck(:type).first || 'User'
    end

    def current_value(issue, name)
      case name
      when 'status_id' then issue.status_id
      when 'assigned_to_id' then issue.assigned_to_id
      when 'agile_sprint_id' then issue.sprint_id
      when 'story_points' then issue.story_points
      when 'estimated_hours' then issue.estimated_hours
      when 'done_ratio' then issue.done_ratio
      when 'fixed_version_id' then issue.fixed_version_id
      when 'tracker_id' then issue.tracker_id
      when 'priority_id' then issue.priority_id
      when 'category_id' then issue.category_id
      when 'parent_id' then issue.parent_id
      when 'start_date' then issue.start_date
      when 'due_date' then issue.due_date
      end
    end

    def final_state(issue)
      fields.each_with_object({}) do |name, state|
        state[output_key(name)] = present(name, current_value(issue, name))
      end
    end

    def event_value(name, old_value, new_value)
      if name == 'assigned_to_id'
        {:from => assignee_object(old_value), :to => assignee_object(new_value)}
      elsif name == 'agile_sprint_id' && @sprint_member
        {:left => cast(name, old_value), :entered => cast(name, new_value)}
      else
        {:from => cast(name, old_value), :to => cast(name, new_value)}
      end
    end

    def event_from(name, event)
      change = event[output_key(name).to_sym]
      name == 'agile_sprint_id' && @sprint_member ? change[:left] : change[:from]
    end

    def journals_for(issue)
      @journals[issue.id] ||= Journal.where(:journalized_type => 'Issue', :journalized_id => issue.id)
                                     .includes(:details).order(:created_on, :id).to_a
    end

    def journals_in_window(issue)
      journals = journals_for(issue)
      journals = journals.select { |journal| journal.created_on >= @from } if @from
      journals = journals.select { |journal| journal.created_on <= @to } if @to
      journals
    end

    def events_for(issue, tracked = fields)
      rows = []
      journals_in_window(issue).each do |journal|
        changed = {}
        journal.details.each do |detail|
          name = field_for(detail.prop_key, detail.property)
          next if name.nil? || !tracked.include?(name)

          changed[output_key(name).to_sym] = event_value(name, detail.old_value, detail.value)
        end
        next if changed.empty?

        rows << {:at => journal.created_on.utc.iso8601, :journal_id => journal.id,
                 :by => journal.user_id}.merge(changed)
      end
      rows
    end

    def events_count(issue)
      events_for(issue).size
    end

    # Walk the events backwards from the current value: the state at the start of
    # the window needs no history table.
    def initial_state(issue, events)
      state = final_state(issue)
      events.reverse_each do |event|
        fields.each do |name|
          key = output_key(name).to_sym
          next unless event.key?(key)

          state[output_key(name)] = event_from(name, event)
        end
      end
      state
    end

    def events_entry(issue)
      events = events_for(issue)
      entry = {:id => issue.id, :created_on => issue.created_on && issue.created_on.utc.iso8601}
      entry[:initial] = initial_state(issue, events) if section?('initial')
      entry[:events] = events if section?('events')
      entry[:final] = final_state(issue) if section?('final')
      entry
    end

    def count_entry(issue)
      {:id => issue.id, :events => events_count(issue)}
    end

    def durations_entry(issue)
      events = events_for(issue, DURATION_TRACKING)
      from = @from || issue.created_on.to_time
      to = @to || Time.current
      span = [(to - from), 0].max.round

      status = initial_status(issue, events)
      assignee = initial_assignee(issue, events)
      cursor = from
      in_status = Hash.new(0.0)
      by_assignee = Hash.new(0.0)
      in_status_by_assignee = Hash.new(0.0)
      transitions = Hash.new(0)
      sprint_enters = 0

      events.each do |event|
        at = Time.zone.parse(event[:at].to_s)
        accumulate(in_status, by_assignee, in_status_by_assignee, status, assignee, at - cursor)
        if (change = event[:status_id])
          transitions[change[:to]] += 1 if change[:to] != status
          status = change[:to]
        end
        if event[:assigned_to]
          to_assignee = event[:assigned_to][:to]
          assignee = to_assignee && to_assignee[:id]
        end
        sprint_enters += 1 if event[:sprint_id] && event[:sprint_id][:to].present?
        cursor = at
      end
      accumulate(in_status, by_assignee, in_status_by_assignee, status, assignee, to - cursor)

      entry = {:id => issue.id, :created_on => issue.created_on && issue.created_on.utc.iso8601}
      entry[:initial] = initial_state(issue, events) if section?('initial')
      entry[:span] = {:from => from.utc.iso8601, :to => to.utc.iso8601, :seconds => span} if section?('span')
      if section?('in_status')
        entry[:in_status] = in_status.map { |status_id, seconds|
          {:status_id => status_id, :seconds => seconds.round}
        }.sort_by { |row| row[:status_id].to_i }
      end
      if section?('by_assignee')
        entry[:by_assignee] = by_assignee.map { |assignee_id, seconds|
          assignee_id.nil? ? {:seconds => seconds.round} :
            {:id => assignee_id, :type => user_type(assignee_id), :seconds => seconds.round}
        }.sort_by { |row| row[:id].to_i }
      end
      if section?('in_status_by_assignee')
        entry[:in_status_by_assignee] = in_status_by_assignee.map { |key, seconds|
          status_id, assignee_id = key
          row = {:status_id => status_id}
          row[:assignee] = {:id => assignee_id, :type => user_type(assignee_id)} if assignee_id
          row[:seconds] = seconds.round
          row
        }.sort_by { |row| [row[:status_id].to_i, row[:assignee] ? row[:assignee][:id].to_i : 0] }
      end
      if section?('transitions')
        statuses = in_status.keys.compact
        entry[:transitions] = statuses.map { |status_id|
          {:status_id => status_id, :count => transitions[status_id].to_i}
        }
      end
      entry[:sprint_enters] = sprint_enters if section?('sprint_enters')
      entry[:final] = final_state(issue) if section?('final')
      entry
    end

    def accumulate(in_status, by_assignee, in_status_by_assignee, status, assignee, seconds)
      return unless seconds.to_f.positive?

      in_status[status] += seconds
      by_assignee[assignee] += seconds
      in_status_by_assignee[[status, assignee]] += seconds
    end

    def initial_status(issue, events)
      value = issue.status_id
      events.reverse_each { |event| value = event[:status_id][:from] if event[:status_id] }
      value
    end

    def initial_assignee(issue, events)
      value = issue.assigned_to_id
      events.reverse_each do |event|
        next unless event[:assigned_to]

        from = event[:assigned_to][:from]
        value = from && from[:id]
      end
      value
    end

    def refs(issues)
      status_ids = []
      user_ids = []
      sprint_ids = []
      tracked = events_mode? ? fields : DURATION_TRACKING
      issues.each do |issue|
        journals_in_window(issue).each do |journal|
          user_ids << journal.user_id
          journal.details.each do |detail|
            name = field_for(detail.prop_key, detail.property)
            next if name.nil? || !tracked.include?(name)

            status_ids << detail.old_value.to_i << detail.value.to_i if name == 'status_id'
            sprint_ids << detail.old_value.to_i << detail.value.to_i if name == 'agile_sprint_id'
            user_ids << detail.old_value.to_i << detail.value.to_i if name == 'assigned_to_id'
          end
        end
        status_ids << issue.status_id
        sprint_ids << issue.sprint_id if issue.sprint_id
        user_ids << issue.assigned_to_id if issue.assigned_to_id
      end
      {
        :statuses => IssueStatus.where(:id => status_ids.reject(&:zero?).uniq)
                                .map { |row| {:id => row.id, :name => row.name} },
        :users => User.where(:id => user_ids.compact.uniq).map { |row| {:id => row.id, :name => row.name} },
        :sprints => Sprint.where(:id => sprint_ids.reject(&:zero?).uniq)
                          .map { |row| {:id => row.id, :name => row.name} }
      }
    end
  end
end
