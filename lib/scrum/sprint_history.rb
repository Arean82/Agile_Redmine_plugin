# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # What changed in a sprint, day by day: issues added or removed, estimated hours
  # and story points raised or lowered. Built from the journals, so a day shows the
  # real movement instead of only the resulting line.
  class SprintHistory
    def initialize(sprint)
      @sprint = sprint
    end

    def events_by_day
      days = {}
      journals.each do |journal|
        day = journal.created_on.to_date
        entry = {:date => day, :added => 0, :removed => 0,
                 :estimate_delta => 0.0, :points_delta => 0.0, :changes => 0}
        journal.details.each { |detail| apply(detail, entry) }
        next unless entry[:changes].positive?

        target = days[day]
        if target.nil?
          days[day] = entry
        else
          target[:added] += entry[:added]
          target[:removed] += entry[:removed]
          target[:estimate_delta] += entry[:estimate_delta]
          target[:points_delta] += entry[:points_delta]
          target[:changes] += entry[:changes]
        end
      end
      days.values.sort_by { |entry| entry[:date] }
    end

    def totals
      rows = events_by_day
      {:added => rows.sum { |row| row[:added] },
       :removed => rows.sum { |row| row[:removed] },
       :estimate_delta => rows.sum { |row| row[:estimate_delta] }.round(2),
       :points_delta => rows.sum { |row| row[:points_delta] }.round(2)}
    end

    private

    def apply(detail, entry)
      if detail.property == 'attr' && detail.prop_key == 'sprint_id'
        entry[:added] += 1 if detail.value.to_i == @sprint.id
        entry[:removed] += 1 if detail.old_value.to_i == @sprint.id
      elsif detail.property == 'attr' && detail.prop_key == 'estimated_hours'
        entry[:estimate_delta] += detail.value.to_f - detail.old_value.to_f
      elsif detail.property == 'cf' && detail.prop_key.to_i == story_points_field_id
        entry[:points_delta] += detail.value.to_f - detail.old_value.to_f
      else
        return
      end
      entry[:changes] += 1
    end

    def story_points_field_id
      Scrum::Setting.story_points_custom_field_id.to_i
    end

    def journals
      issue_ids = @sprint.issues.pluck(:id)
      return [] if issue_ids.empty?

      Journal.where(:journalized_type => 'Issue', :journalized_id => issue_ids)
             .includes(:details).order(:created_on, :id).to_a
    end
  end
end
