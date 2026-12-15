# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Time-box enforcement: a reminder before the sprint ends and one action when the
  # sprint end date has passed. The notice dates live on the sprint, so a run that
  # repeats (or a page view) never sends a second mail for the same sprint.
  class SprintDeadline

    def self.run!(today = Date.today)
      result = { :reminders => 0, :overdue => 0, :closed => 0 }
      return result unless ActiveRecord::Base.connection.table_exists?(:sprints)

      Sprint.open.where(:is_product_backlog => false).order(:id).each do |sprint|
        next if sprint.sprint_end_date.nil?

        result[:reminders] += 1 if remind(sprint, today)
        result[:overdue] += 1 if report_overdue(sprint, today, result)
      end
      result
    end

    def self.remind(sprint, today)
      days = Scrum::Setting.sprint_due_reminder_days
      return false unless days.positive?
      return false unless sprint.sprint_end_date == today + days
      return false if sprint.due_reminder_sent_on == today

      deliver(sprint, :due)
      sprint.update_columns(:due_reminder_sent_on => today)
      true
    end

    def self.report_overdue(sprint, today, result)
      return false unless sprint.sprint_end_date < today
      return false if sprint.overdue_notified_on.present?

      # A sprint whose work could not be spilled over stays open: the members get
      # the overdue notice instead, so the sprint is not closed behind their back.
      if Scrum::Setting.sprint_overdue_action == 'close' && close_sprint(sprint)
        result[:closed] += 1
      else
        deliver(sprint, :overdue)
      end
      sprint.update_columns(:overdue_notified_on => today)
      true
    end

    # Closing goes through the same spillover a manual close runs, so unfinished
    # work is not stranded in a sprint that is over, and then through the model's
    # own close check: nothing opened after the close can slip past it.
    def self.close_sprint(sprint)
      Scrum::ScopeLock.unlocked { sprint.spillover_incomplete_issues } if sprint.open?
      sprint.status = 'closed'
      return true if sprint.save

      sprint.reload
      false
    end

    def self.recipients(sprint)
      recipients = sprint.project.members.includes(:user).map(&:user).compact
      recipients = recipients.select(&:mail).map(&:mail).uniq
      recipients
    end

    def self.deliver(sprint, kind)
      to = recipients(sprint)
      return if to.empty?

      begin
        SprintMailer.sprint_deadline(sprint.id, kind.to_s, to).deliver_later
      rescue StandardError
        SprintMailer.sprint_deadline(sprint.id, kind.to_s, to).deliver_now
      end
    end

  end
end
