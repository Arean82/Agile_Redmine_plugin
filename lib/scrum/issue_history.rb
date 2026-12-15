# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # One issue's change history for the issue page: every journaled change of the
  # agile-tracked fields with its date and author, plus the periods the issue spent
  # in each status. Read-only: the journals are Redmine's record, not ours to rewrite.
  class IssueHistory
    TRACKED = {
      'status_id' => 'status_id',
      'assigned_to_id' => 'assigned_to_id',
      'sprint_id' => 'agile_sprint_id',
      'done_ratio' => 'done_ratio',
      'estimated_hours' => 'estimated_hours'
    }.freeze

    def initialize(issue)
      @issue = issue
    end

    def journals
      @journals ||= Journal.where(:journalized_type => 'Issue', :journalized_id => @issue.id)
                           .includes(:details).order(:created_on, :id).to_a
    end

    def changes
      rows = []
      journals.each do |journal|
        entries = journal.details.filter_map do |detail|
          name = tracked(detail)
          next if name.nil?

          {:field => name, :label => I18n.t(label_key(name)),
           :from => display(name, detail.old_value), :to => display(name, detail.value)}
        end
        next if entries.empty?

        rows << {:at => journal.created_on, :by => journal.user, :changes => entries}
      end
      rows
    end

    def status_periods
      events = status_events
      cursor = @issue.created_on || Time.current
      current = status_id_before(events)
      periods = []
      events.each do |event|
        periods << period(current, cursor, event[:at])
        current = event[:to]
        cursor = event[:at]
      end
      periods << period(current, cursor, Time.current)
      periods.select { |row| row[:seconds].positive? || row.equal?(periods.last) }
    end

    def tracked(detail)
      return 'status_id' if detail.property == 'attr' && detail.prop_key == 'status_id'
      return 'assigned_to_id' if detail.property == 'attr' && detail.prop_key == 'assigned_to_id'
      return 'agile_sprint_id' if detail.property == 'attr' && detail.prop_key == 'sprint_id'
      return 'done_ratio' if detail.property == 'attr' && detail.prop_key == 'done_ratio'
      return 'estimated_hours' if detail.property == 'attr' && detail.prop_key == 'estimated_hours'
      return 'story_points' if detail.property == 'cf' &&
                              detail.prop_key.to_s == Scrum::Setting.story_points_custom_field_id.to_i.to_s

      nil
    end

    def label_key(name)
      case name
      when 'status_id' then :field_status
      when 'assigned_to_id' then :field_assigned_to
      when 'agile_sprint_id' then :field_sprint
      when 'story_points' then :label_story_points
      when 'estimated_hours' then :field_estimated_hours
      else :field_done_ratio
      end
    end

    def display(name, value)
      return nil if value.nil? || value.to_s.empty?

      case name
      when 'status_id' then IssueStatus.where(:id => value.to_i).pluck(:name).first || value.to_s
      when 'assigned_to_id' then User.where(:id => value.to_i).pluck(:firstname, :lastname)
                                    .map { |row| row.compact.join(' ') }.first || value.to_s
      when 'agile_sprint_id' then Sprint.where(:id => value.to_i).pluck(:name).first || value.to_s
      when 'done_ratio' then "#{value} %"
      else value.to_s
      end
    end

    def status_events
      journals.filter_map do |journal|
        detail = journal.details.detect { |d| d.property == 'attr' && d.prop_key == 'status_id' }
        next if detail.nil?

        {:at => journal.created_on, :from => detail.old_value.to_i, :to => detail.value.to_i}
      end
    end

    def status_id_before(events)
      events.empty? ? @issue.status_id : events.first[:from]
    end

    def period(status_id, from, to)
      {:status_id => status_id,
       :status => IssueStatus.where(:id => status_id).pluck(:name).first,
       :from => from, :to => to, :seconds => [(to - from), 0].max.round}
    end
  end
end
