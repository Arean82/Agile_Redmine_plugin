# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Rescheduling that respects dependencies: moving an issue moves the work that
  # waits for it, so a plan never keeps a successor starting before its
  # predecessor finishes. Successors are pushed, never pulled, and an already
  # visited issue stops the walk instead of looping forever on a cycle.
  class GanttRescheduler

    SCHEDULING_RELATIONS = %w(precedes blocks).freeze

    # `changes` is { issue_id => { :start_date => Date, :due_date => Date } } for
    # the issue the user moved; every downstream issue is pushed as needed.
    # Returns the ids that were saved, including the moved issue.
    def self.shift(issue, delta_working_days)
      return [] if delta_working_days.to_i.zero?

      shifted = []
      visited = Set.new
      queue = [[issue, delta_working_days.to_i]]
      until queue.empty?
        current, delta = queue.shift
        next if visited.include?(current.id)

        visited << current.id
        push_issue(current, delta) if delta != 0
        shifted << current.id

        # Read the dates back: Redmine normalises them on save, so the in-memory
        # values are not necessarily what the plan will actually use.
        current.reload
        finish = current.due_date || current.start_date
        next if finish.nil?

        required_start = WorkingCalendar.next_working_day(finish)
        downstream_relations(current).each do |relation|
          next unless SCHEDULING_RELATIONS.include?(relation.relation_type.to_s)

          successor = relation.issue_to
          next if successor.nil? || visited.include?(successor.id)
          next if successor.start_date.nil? || successor.start_date >= required_start

          queue << [successor, working_days_to_push(successor.start_date, required_start)]
        end
      end

      shifted
    end

    # Same walk as #shift but nothing is written: the caller can show what would
    # move before anything does.
    def self.preview(issue, delta_working_days)
      plan = []
      visited = Set.new
      queue = [[issue, delta_working_days.to_i]]
      until queue.empty?
        current, delta = queue.shift
        next if visited.include?(current.id)

        visited << current.id
        start_date = current.start_date || current.due_date
        due_date = current.due_date || start_date
        plan << { :issue_id => current.id, :subject => current.subject,
                  :old_start_date => start_date, :old_due_date => due_date,
                  :new_start_date => start_date ? WorkingCalendar.add_working_days(start_date, delta) : nil,
                  :new_due_date => due_date ? WorkingCalendar.add_working_days(due_date, delta) : nil }

        finish = due_date ? WorkingCalendar.add_working_days(due_date, delta) : nil
        next if finish.nil?

        required_start = WorkingCalendar.next_working_day(finish)
        downstream_relations(current).each do |relation|
          next unless SCHEDULING_RELATIONS.include?(relation.relation_type.to_s)

          successor = relation.issue_to
          next if successor.nil? || visited.include?(successor.id)
          next if successor.start_date.nil? || successor.start_date >= required_start

          queue << [successor, working_days_to_push(successor.start_date, required_start)]
        end
      end
      plan
    end

    # Read the scheduling relations straight from the table: an in-memory
    # association can be stale after the issue was just saved.
    def self.downstream_relations(issue)
      IssueRelation.where(:issue_from_id => issue.id,
                          :relation_type => SCHEDULING_RELATIONS)
    end

    # Push by exactly the working days needed to clear the predecessor.
    def self.working_days_to_push(from_date, required_start)
      [WorkingCalendar.working_days_between(from_date, required_start), 1].max
    end

    # Raises when Redmine refuses the change: a reschedule that silently moved
    # nothing would leave the caller believing the plan is consistent.
    def self.push_issue(issue, delta_working_days)
      start_date = issue.start_date || issue.due_date || Date.today
      due_date = issue.due_date || start_date
      issue.init_journal(User.current)
      issue.start_date = WorkingCalendar.add_working_days(start_date, delta_working_days)
      issue.due_date = WorkingCalendar.add_working_days(due_date, delta_working_days)
      issue.save!
      issue
    end
  end
end
