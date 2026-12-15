# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# frozen_string_literal: true

class SprintMailer < ActionMailer::Base
  helper :application
  default from: Setting.mail_from
  before_action :set_host

  def sprint_completed(sprint_id, recipients)
    @sprint = Sprint.find_by(id: sprint_id)
    return unless @sprint

    @project = @sprint.project
    mail to: recipients, subject: "[#{@project.name}] #{I18n.t(:mail_subject_sprint_completed, :sprint => @sprint.name)}"
  end

  def sprint_deadline(sprint_id, kind, recipients)
    @sprint = Sprint.find_by(:id => sprint_id)
    return unless @sprint

    @project = @sprint.project
    @kind = kind
    subject_key = kind == 'overdue' ? :mail_subject_sprint_overdue : :mail_subject_sprint_due
    mail to: recipients,
         subject: "[#{@project.name}] #{I18n.t(subject_key, :sprint => @sprint.name)}"
  end

  def blocker_aged(issue_id, recipients)
    @issue = Issue.find_by(id: issue_id)
    return unless @issue

    @project = @issue.project
    mail to: recipients,
         subject: "[#{@project.name}] #{I18n.t(:mail_subject_blocker_aged, :issue => "##{@issue.id}")}"
  end

  def monthly_report(project, recipients, summary, pdf = nil)
    @project = project
    @summary = summary
    return unless @project

    if pdf.present?
      attachments["#{@project.identifier}-sprint-report.pdf"] = {
        :mime_type => 'application/pdf',
        :content => pdf
      }
    end

    mail to: recipients, subject: "[#{@project.name}] #{I18n.t(:mail_subject_monthly_sprint_report)}"
  end

  private

  def set_host
    self.default_url_options[:host] = Setting.host_name
    self.default_url_options[:protocol] = Setting.protocol
  end
end
