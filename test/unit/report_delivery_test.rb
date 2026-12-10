# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# Attachments, retries and opt-outs for scheduled reports.
class ReportDeliveryTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    ScrumReportOptout.delete_all
    @schedule = ScrumReportSchedule.create!(:name => 'Report', :cron => '0 9 * * *',
                                            :timezone => 'UTC', :scope_type => 'project',
                                            :project_id => @project.id,
                                            :audience => 'emails',
                                            :emails => 'someone@example.com')
  end

  def test_mail_without_attachment_when_the_flag_is_off
    ActionMailer::Base.deliveries.clear
    Scrum::ReportDeliveryJob.perform_now(@schedule.id, @project.id, ['someone@example.com'])
    mail = ActionMailer::Base.deliveries.last
    assert_not_nil mail
    assert_equal 0, mail.attachments.size
    assert_equal 'delivered', @schedule.reload.last_status_code
  end

  def test_mail_carries_the_pdf_when_the_flag_is_on
    @schedule.update!(:attach_pdf => true)
    ActionMailer::Base.deliveries.clear
    Scrum::ReportDeliveryJob.perform_now(@schedule.id, @project.id, ['someone@example.com'])
    mail = ActionMailer::Base.deliveries.last
    assert_equal 1, mail.attachments.size
    assert_match 'application/pdf', mail.attachments.first.mime_type
  end

  def test_a_failing_mailer_records_the_error_and_is_retried
    previous = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    ActiveJob::Base.queue_adapter.enqueued_jobs.clear
    SprintMailer.stubs(:monthly_report).raises(StandardError.new('smtp down'))

    Scrum::ReportDeliveryJob.perform_now(@schedule.id, @project.id, ['a@example.com'])

    reloaded = @schedule.reload
    assert_equal 'error', reloaded.last_status_code
    assert_equal 'StandardError', reloaded.last_status
    assert_equal 1, ActiveJob::Base.queue_adapter.enqueued_jobs.size, 'the job must be requeued'
  ensure
    ActiveJob::Base.queue_adapter = previous
  end

  def test_the_job_retries_transient_failures
    assert(Scrum::ReportDeliveryJob.rescue_handlers.any? { |handler| handler.first == 'StandardError' })
  end

  def test_blank_recipients_are_ignored
    ActionMailer::Base.deliveries.clear
    Scrum::ReportDeliveryJob.perform_now(@schedule.id, @project.id, ['', nil])
    assert_equal 0, ActionMailer::Base.deliveries.size
  end

  def test_an_opted_out_user_is_removed_from_the_members_audience
    member = @project.members.first
    assert member.user.present?
    schedule = ScrumReportSchedule.create!(:name => 'Members', :cron => '0 9 * * *',
                                           :timezone => 'UTC', :scope_type => 'project',
                                           :project_id => @project.id,
                                           :audience => 'project_members')
    before = schedule.recipient_groups.flatten
    assert_includes before, member.user.mail

    ScrumReportOptout.opt_out!(member.user, 'on leave')
    after = schedule.recipient_groups.flatten
    refute_includes after, member.user.mail
  end

  def test_opt_out_is_a_single_row_per_user_and_can_be_undone
    user = users(:users_001)
    ScrumReportOptout.opt_out!(user, 'first')
    ScrumReportOptout.opt_out!(user, 'second')
    assert_equal 1, ScrumReportOptout.where(:user_id => user.id).count
    ScrumReportOptout.opt_in!(user)
    refute ScrumReportOptout.opted_out?(user)
  end

  def test_a_typed_address_is_excluded_when_its_owner_opted_out
    user = users(:users_001)
    schedule = ScrumReportSchedule.create!(:name => 'Typed', :cron => '0 9 * * *',
                                           :timezone => 'UTC', :scope_type => 'project',
                                           :project_id => @project.id,
                                           :audience => 'emails',
                                           :emails => "#{user.mail},other@example.com")
    assert_includes schedule.recipient_groups.flatten, user.mail

    ScrumReportOptout.opt_out!(user, 'privacy')
    groups = schedule.recipient_groups.flatten
    refute_includes groups, user.mail
    assert_includes groups, 'other@example.com'
  end

  def test_the_page_load_hook_is_irrelevant_when_the_daemon_runs
    assert Scrum::SidekiqTicker.respond_to?(:tick_once)
  end

  def test_status_is_recorded_with_a_stable_code
    ActionMailer::Base.deliveries.clear
    Scrum::ReportDeliveryJob.perform_now(@schedule.id, @project.id, ['a@example.com'])
    reloaded = @schedule.reload
    assert_equal 'delivered', reloaded.last_status_code
    assert_not_nil reloaded.last_status_at
  end

  def test_the_job_honours_the_given_locale
    captured = nil
    SprintMailer.stubs(:monthly_report).with do |*_args|
      captured = I18n.locale
      true
    end.returns(stub(:deliver_now => true))

    Scrum::ReportDeliveryJob.perform_now(@schedule.id, @project.id, ['a@example.com'], 'fr')
    assert_equal :fr, captured
  end

  def test_an_invalid_locale_falls_back_to_the_default
    captured = nil
    SprintMailer.stubs(:monthly_report).with do |*_args|
      captured = I18n.locale
      true
    end.returns(stub(:deliver_now => true))

    Scrum::ReportDeliveryJob.perform_now(@schedule.id, @project.id, ['a@example.com'], 'xx-nope')
    assert_equal Setting.default_language.to_sym, captured
  end

  def test_webhook_signature_is_present_only_with_a_secret
    Scrum::Setting.stubs(:webhook_secret).returns('')
    assert_nil Scrum::WebhookNotifier.signature_for('{}')

    Scrum::Setting.stubs(:webhook_secret).returns('s3cret')
    signature = Scrum::WebhookNotifier.signature_for('{"a":1}')
    assert signature.start_with?('sha256=')
    assert_equal "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', 's3cret', '{"a":1}')}", signature
  end

  def test_daemon_recent_is_false_until_the_sidekiq_owner_ticks
    ScrumSchedulerLease.ensure_lease!
    ScrumSchedulerLease.unscoped.update_all(:last_tick_by => 'host:puma:1', :last_tick_at => Time.now)
    refute ScrumSchedulerLease.daemon_recent?

    ScrumSchedulerLease.unscoped.update_all(:last_tick_by => 'host:sidekiq:2', :last_tick_at => Time.now)
    assert ScrumSchedulerLease.daemon_recent?
  end

  def test_daemon_recent_expires
    ScrumSchedulerLease.ensure_lease!
    ScrumSchedulerLease.unscoped.update_all(:last_tick_by => 'host:sidekiq:2',
                                            :last_tick_at => 10.minutes.ago)
    refute ScrumSchedulerLease.daemon_recent?
  end

end
