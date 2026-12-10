# frozen_string_literal: true

# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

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

  def monthly_report(project, recipients, summary)
    @project = project
    @summary = summary
    return unless @project

    mail to: recipients, subject: "[#{@project.name}] #{I18n.t(:mail_subject_monthly_sprint_report)}"
  end

  private

  def set_host
    self.default_url_options[:host] = Setting.host_name
    self.default_url_options[:protocol] = Setting.protocol
  end
end
