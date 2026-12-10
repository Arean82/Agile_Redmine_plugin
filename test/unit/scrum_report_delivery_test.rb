# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class ScrumReportDeliveryTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    @schedule = ScrumReportSchedule.create!(:name => 'History',
                                            :cron => '0 9 * * *',
                                            :timezone => 'UTC',
                                            :scope_type => 'project',
                                            :project_id => @project.id,
                                            :audience => 'emails',
                                            :emails => 'a@example.com')
  end

  def test_record_stores_every_column
    delivery = ScrumReportDelivery.record!(@schedule.id, @project.id, 2, 'delivered', '2 recipient(s)')
    assert_equal 2, delivery.recipient_count
    assert_equal 'delivered', delivery.status_code
    assert_equal '2 recipient(s)', delivery.detail
    assert_not_nil delivery.created_at
  end

  def test_a_later_success_does_not_erase_an_earlier_failure
    ScrumReportDelivery.record!(@schedule.id, @project.id, 1, 'error', 'Net::SMTPFatalError')
    ScrumReportDelivery.record!(@schedule.id, @project.id, 1, 'delivered', '1 recipient(s)')
    codes = ScrumReportDelivery.where(:schedule_id => @schedule.id).order('created_at ASC').pluck(:status_code)
    assert_equal %w(error delivered), codes
  end

  def test_recent_for_groups_by_schedule_and_keeps_the_newest
    3.times { |index| ScrumReportDelivery.record!(@schedule.id, @project.id, 1, "s#{index}", 'd') }
    grouped = ScrumReportDelivery.recent_for([@schedule.id], 2)
    assert_equal 2, grouped[@schedule.id].size
    assert_equal 's2', grouped[@schedule.id].first.status_code
  end

  def test_trim_keeps_only_the_newest_rows
    (ScrumReportDelivery::KEEP_PER_SCHEDULE + 5).times do
      ScrumReportDelivery.create!(:schedule_id => @schedule.id, :created_at => Time.now,
                                  :status_code => 'x', :detail => 'd')
    end
    ScrumReportDelivery.trim!(@schedule.id, 10)
    assert_equal 10, ScrumReportDelivery.where(:schedule_id => @schedule.id).count
  end

  def test_destroying_the_schedule_removes_its_history
    ScrumReportDelivery.record!(@schedule.id, @project.id, 1, 'delivered', 'ok')
    assert_difference 'ScrumReportDelivery.count', -1 do
      @schedule.destroy
    end
  end

end
