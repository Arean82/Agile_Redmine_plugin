# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Raises an alert for issues that have been blocked longer than the configured
  # threshold. One alert per issue per day, so a repeating scheduler tick cannot
  # spam the webhook or the project members.
  class BlockerEscalator

    def self.run!
      threshold = Scrum::Setting.blocker_escalation_days
      return 0 if threshold <= 0

      field_id = Scrum::Setting.blocked_custom_field_id.to_s
      return 0 if field_id.empty?

      alerted = 0
      blocked_issues(field_id).find_each do |issue|
        next unless issue.project && issue.project.module_enabled?(:scrum)
        next unless issue.blocker_escalated?(threshold)
        next unless record_alert(issue)
        notify_webhook(issue)
        notify_email(issue)
        alerted += 1
      end
      alerted
    end

    def self.blocked_issues(field_id)
      Issue.open.joins(:custom_values)
           .where(:custom_values => { :custom_field_id => field_id.to_i, :value => '1' })
           .includes(:project, :status, :assigned_to)
    end

    # The unique index is the guard: a second tick on the same day loses the
    # race and returns false instead of sending a duplicate alert.
    def self.record_alert(issue)
      ScrumBlockerAlert.create!(:issue_id => issue.id, :alerted_on => Date.today)
      true
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      false
    end

    def self.notify_webhook(issue)
      url = Scrum::Setting.webhook_url.to_s.strip
      return if url.empty?
      Scrum::WebhookNotifier.notify_later(url, payload(issue), 'blocker_aged')
    end

    def self.notify_email(issue)
      return unless Scrum::Setting.blocker_escalation_email
      # A private issue must not be mailed to members who cannot see it.
      recipients = issue.project.members.includes(:user).map(&:user).compact
                        .select { |user| user.mail.present? && issue.visible?(user) }
                        .map(&:mail).uniq
      return if recipients.empty?
      begin
        SprintMailer.blocker_aged(issue.id, recipients).deliver_later
      rescue StandardError => e
        Rails.logger.warn("Scrum blocker alert enqueue failed (#{e.class}: #{e.message}), sending inline")
        begin
          SprintMailer.blocker_aged(issue.id, recipients).deliver_now
        rescue StandardError => inner
          Rails.logger.error("Scrum blocker alert email failed: #{inner.class}: #{inner.message}")
        end
      end
    end

    def self.payload(issue)
      {
        :text => "Issue ##{issue.id} in #{issue.project.name} has been blocked for #{issue.blocked_days} day(s)",
        :event => 'blocker_aged',
        :issue => {
          :id => issue.id,
          :subject => issue.subject,
          :project => issue.project.identifier,
          :blocked_days => issue.blocked_days,
          :assigned_to => issue.assigned_to&.name
        }
      }
    end
  end
end
