# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The timeline reads journals: initial state, events with their time and author,
# and durations in seconds per status.
class IssuesTimelineTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @issue = Issue.find(1)
    @issue.update_columns(:project_id => @project.id, :tracker_id => @project.trackers.first.id,
                          :status_id => 1)
    @journal = Journal.create!(:journalized_type => 'Issue', :journalized_id => @issue.id,
                               :user_id => User.find(1).id, :notes => '',
                               :created_on => Time.zone.local(2026, 12, 10, 9, 0))
    JournalDetail.create!(:journal_id => @journal.id, :property => 'attr', :prop_key => 'status_id',
                          :old_value => '1', :value => '2')
    @issue.update_columns(:status_id => 2)
  end

  def teardown
    Journal.where(:id => @journal.id).destroy_all
    @issue.update_columns(:status_id => 1)
  end

  def builder(fields: %w(status_id), mode: 'events', from: nil, to: nil, include: nil,
              count_only: false, sprint_member: false)
    Scrum::IssuesTimeline.new([@issue], :fields => fields,
                                         :from => from || Time.zone.local(2026, 12, 1),
                                         :to => to || Time.zone.local(2026, 12, 20),
                                         :mode => mode, :include => include,
                                         :count_only => count_only, :sprint_member => sprint_member)
  end

  def test_events_mode_reports_initial_events_and_final
    issue_row = builder.events_entry(@issue)

    event = issue_row[:events].detect { |row| row[:journal_id] == @journal.id }
    assert_not_nil event, 'the journaled status change must be an event'
    assert_equal 1, event[:status_id][:from]
    assert_equal 2, event[:status_id][:to]
    assert_equal User.find(1).id, event[:by]
    assert_equal 2, issue_row[:final]['status_id']
    assert_equal 1, issue_row[:initial]['status_id'], 'the initial state is the value before the event'
  end

  def test_assigned_to_is_an_object_with_its_type
    @issue.update_columns(:assigned_to_id => User.find(2).id)

    row = builder(fields: %w(assigned_to_id)).events_entry(@issue)

    assert_equal({:id => User.find(2).id, :type => 'User'}, row[:final]['assigned_to'])
    refute row[:final].key?('assigned_to_id'), 'the raw id must not be printed'
  ensure
    @issue.update_columns(:assigned_to_id => nil)
  end

  def test_durations_mode_counts_seconds_in_status
    payload = builder(mode: 'durations').durations_entry(@issue)

    assert_equal 19 * 86_400, payload[:span][:seconds]
    assert_equal 2, payload[:in_status].size
    assert_equal payload[:span][:seconds],
                 payload[:in_status].sum { |row| row[:seconds] },
                 'in_status must add up to the span'
    assert payload[:transitions].detect { |row| row[:status_id] == 2 }[:count] >= 1,
           'the journaled entry into status 2 is counted'
  end

  def test_by_assignee_and_by_status_and_assignee_add_up_to_the_span
    detail = JournalDetail.create!(:journal_id => @journal.id, :property => 'attr',
                                   :prop_key => 'assigned_to_id', :old_value => '',
                                   :value => User.find(2).id.to_s)
    @issue.update_columns(:assigned_to_id => User.find(2).id)

    payload = builder(mode: 'durations').durations_entry(@issue)

    assert_equal(payload[:span][:seconds], payload[:by_assignee].sum { |row| row[:seconds] })
    assert_equal(payload[:span][:seconds],
                 payload[:in_status_by_assignee].sum { |row| row[:seconds] })
    assigned = payload[:by_assignee].detect { |row| row[:id] == User.find(2).id }
    assert_not_nil assigned, 'the assignee must be in by_assignee'
    assert_equal 'User', assigned[:type]
    assert_equal 1, payload[:by_assignee].count { |row| !row.key?(:id) },
                 'time with nobody assigned is an entry without id'
  ensure
    detail.destroy if detail
    @issue.update_columns(:assigned_to_id => nil)
  end

  def test_refs_list_the_statuses_seen
    refs = builder.refs([@issue])

    assert_equal [1, 2].sort, refs[:statuses].map { |row| row[:id] }.sort
  end

  def test_unknown_fields_are_not_tracked
    row = builder(fields: %w(estimated_hours)).events_entry(@issue)

    assert_nil row[:events].detect { |event| event.key?(:estimated_hours) },
               'a status-only change yields no event for an untracked field'
  end

  def test_sections_can_be_trimmed
    row = builder(include: %w(final)).events_entry(@issue)

    assert row.key?(:final)
    refute row.key?(:events), 'events were not requested'
    refute row.key?(:initial), 'initial was not requested'
  end

  def test_unknown_sections_are_reported
    assert_equal ['nonsense'], builder(include: %w(nonsense)).unknown_sections
    assert_equal ['span'], builder(mode: 'events', include: %w(span)).unknown_sections
  end

  def test_count_only_counts_the_events
    assert_equal builder.events_entry(@issue)[:events].size, builder.count_entry(@issue)[:events]
  end

  def test_sprint_member_reports_entered_and_left
    row = builder(fields: %w(agile_sprint_id), sprint_member: true).events_entry(@issue)

    assert row[:final].key?('sprint_member'), 'the sprint field is sprint_member in that mode'
    refute row[:final].key?('sprint_id')
  end
end
