# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

class ReportScheduleTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
  end

  def build(attributes = {})
    ScrumReportSchedule.new({:name => 'Monthly', :cron => '0 9 1 * *',
                             :scope_type => 'project', :project_id => @project.id,
                             :audience => 'project_members',
                             :timezone => 'UTC'}.merge(attributes))
  end

  def test_valid_schedule_saves_and_computes_next_run
    schedule = build
    assert schedule.save, schedule.errors.full_messages.inspect
    assert_not_nil schedule.next_run_at
    assert schedule.next_run_at > Time.now
  end

  def test_rejects_an_invalid_cron_with_the_parser_error
    schedule = build(:cron => '99 * * * *')
    refute schedule.valid?
    assert schedule.errors[:cron].any?
  end

  def test_requires_a_project_when_scoped_to_one
    schedule = build(:project_id => nil)
    refute schedule.valid?
    assert schedule.errors[:project_id].any?
  end

  def test_accepts_no_project_for_all_projects
    schedule = build(:scope_type => 'all_projects', :project_id => nil)
    assert schedule.valid?, schedule.errors.full_messages.inspect
  end

  def test_rejects_an_unknown_timezone
    schedule = build(:timezone => 'Mars/Olympus')
    refute schedule.valid?
    assert schedule.errors[:timezone].any?
  end

  def test_emails_audience_needs_addresses
    schedule = build(:audience => 'emails', :emails => '  ')
    refute schedule.valid?
    assert schedule.errors[:emails].any?
    schedule.emails = ' a@example.com, b@example.com '
    assert schedule.valid?, schedule.errors.full_messages.inspect
  end

  def test_users_audience_needs_ids
    schedule = build(:audience => 'users', :audience_ids => '')
    refute schedule.valid?
    schedule.audience_ids = users(:users_001).id.to_s
    assert schedule.valid?, schedule.errors.full_messages.inspect
  end

  def test_recipient_groups_sends_one_mail_per_user
    schedule = build(:audience => 'users',
                     :audience_ids => [users(:users_001).id, users(:users_002).id].join(','))
    groups = schedule.recipient_groups
    assert_equal 2, groups.size
    groups.each { |group| assert_equal 1, group.size }
  end

  def test_recipient_groups_combines_emails_into_one_group
    schedule = build(:audience => 'emails', :emails => 'a@example.com,b@example.com')
    assert_equal [['a@example.com', 'b@example.com']], schedule.recipient_groups
  end

  def test_recipient_groups_for_project_members
    schedule = build(:audience => 'project_members')
    groups = schedule.recipient_groups
    assert_equal 1, groups.size
    assert groups.first.size >= 1
  end

  def test_estimated_delivery_count_uses_one_project_for_a_project_scope
    schedule = build(:audience => 'users',
                     :audience_ids => [users(:users_001).id, users(:users_002).id].join(','))
    assert_equal 2, schedule.estimated_delivery_count([])
    assert_equal 2, schedule.estimated_delivery_count([], [], 25),
                 'a project-scoped schedule must not be multiplied by every project'
  end

  def test_estimated_delivery_count_multiplies_by_projects_for_all_projects
    schedule = build(:scope_type => 'all_projects', :project_id => nil, :audience => 'emails',
                     :emails => 'a@example.com')
    assert_equal 3, schedule.estimated_delivery_count([], [], 3)
  end

  def test_estimated_delivery_count_excludes_opted_out_users
    user = users(:users_001)
    schedule = build(:audience => 'users',
                     :audience_ids => [user.id, users(:users_002).id].join(','))
    assert_equal 1, schedule.estimated_delivery_count([user.id])
  end

  def test_estimated_delivery_count_excludes_opted_out_addresses
    schedule = build(:audience => 'emails', :emails => 'gone@example.com,kept@example.com')
    assert_equal 1, schedule.estimated_delivery_count([], ['gone@example.com'])
    assert_equal 0, schedule.estimated_delivery_count([], ['gone@example.com', 'kept@example.com'])
  end

  def test_claim_run_is_exclusive
    schedule = build
    schedule.save!
    stale = ScrumReportSchedule.find(schedule.id)
    assert schedule.claim_run!('running'), 'first claim should win'
    refute stale.claim_run!('running'), 'second claim on the stale copy must lose'
  end

  def test_disabling_clears_next_run
    schedule = build
    schedule.save!
    assert_not_nil schedule.next_run_at
    schedule.update!(:enabled => false)
    assert_nil schedule.next_run_at
  end

  def test_due_scope_only_returns_enabled_due_rows
    due = build(:name => 'Due now')
    due.save!
    due.update_column(:next_run_at, 5.minutes.ago)

    later = build(:name => 'Later')
    later.save!
    later.update_column(:next_run_at, 2.days.from_now)

    off = build(:name => 'Disabled', :enabled => false)
    off.save!

    names = ScrumReportSchedule.due.map(&:name)
    assert_includes names, 'Due now'
    refute_includes names, 'Later'
    refute_includes names, 'Disabled'
  end

  # The admin page preloads members per project so the estimate does not run a
  # query per schedule; the preloaded path must give the same answer.
  def test_the_delivery_estimate_accepts_a_preloaded_member_index
    schedule = build(:audience => 'project_members')
    index = {@project.id => @project.members.includes(:user, :roles).to_a}
    assert_equal schedule.estimated_delivery_count([]),
                 schedule.estimated_delivery_count([], nil, nil, index)
  end

  def test_the_role_delivery_estimate_matches_the_preloaded_path
    schedule = build(:audience => 'roles', :audience_ids => roles(:roles_001).id.to_s)
    index = {@project.id => @project.members.includes(:user, :roles).to_a}
    assert_equal schedule.estimated_delivery_count([]),
                 schedule.estimated_delivery_count([], nil, nil, index)
  end

  # A report scoped to a project that does not use the plugin would deliver an
  # empty report on every run.
  def test_rejects_a_project_that_does_not_use_the_plugin
    plain = Project.create!(:name => 'Plain', :identifier => 'plain-project')
    schedule = build(:project_id => plain.id)
    refute schedule.valid?
    assert schedule.errors[:project_id].any?, 'project_id must carry the error'
  end

  def test_accepts_a_project_that_uses_the_plugin
    schedule = build
    assert schedule.valid?, schedule.errors.full_messages.inspect
  end

  # A chosen user who is not a member receives no report, and the page says so.
  def test_counts_selected_users_outside_the_project
    outsider = users(:users_004)
    schedule = build(:audience => 'users', :audience_ids => outsider.id.to_s)
    assert_equal 1, schedule.out_of_scope_user_count
  end

  def test_a_member_counts_as_in_scope
    member = users(:users_002)
    schedule = build(:audience => 'users', :audience_ids => member.id.to_s)
    assert_equal 0, schedule.out_of_scope_user_count
  end

  def test_an_out_of_scope_user_is_not_sent_the_report
    outsider = users(:users_004)
    schedule = build(:audience => 'users', :audience_ids => outsider.id.to_s)
    assert_empty schedule.recipient_groups
  end

  def test_a_member_receives_one_group
    member = users(:users_002)
    schedule = build(:audience => 'users', :audience_ids => member.id.to_s)
    assert_equal [[member.mail]], schedule.recipient_groups
  end

end
