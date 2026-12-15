# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The sprint history table reads the journals: what entered or left the sprint and
# how the estimates and story points moved, day by day.
class SprintHistoryTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations,
           :enabled_modules, :journals, :journal_details, :issue_statuses

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @sprint = Sprint.create!(:name => 'History sprint', :project => @project, :user => User.find(1),
                             :sprint_start_date => Date.today - 5, :sprint_end_date => Date.today + 5,
                             :status => 'open')
    @issue = Issue.find(1)
    @issue.update_columns(:project_id => @project.id, :tracker_id => @project.trackers.first.id,
                          :sprint_id => @sprint.id)
    Scrum::Setting.stubs(:story_points_custom_field_id).returns(nil)
  end

  def teardown
    Scrum::Setting.unstub(:story_points_custom_field_id)
    Journal.where(:journalized_type => 'Issue', :journalized_id => @issue.id, :user_id => 999).delete_all
    @issue.update_columns(:sprint_id => nil)
    Sprint.where(:id => @sprint.id).destroy_all
  end

  def add_journal(created_on, details)
    journal = Journal.create!(:journalized_type => 'Issue', :journalized_id => @issue.id,
                              :user_id => 999, :notes => '', :created_on => created_on)
    details.each do |detail|
      JournalDetail.create!(:journal_id => journal.id, :property => detail[:property],
                            :prop_key => detail[:prop_key], :old_value => detail[:old_value],
                            :value => detail[:value])
    end
    journal
  end

  def test_events_are_grouped_by_day
    add_journal(Time.zone.local(2026, 12, 10, 9), [
      {:property => 'attr', :prop_key => 'sprint_id', :old_value => nil, :value => @sprint.id.to_s}
    ])
    add_journal(Time.zone.local(2026, 12, 11, 9), [
      {:property => 'attr', :prop_key => 'estimated_hours', :old_value => '4', :value => '7'}
    ])

    rows = Scrum::SprintHistory.new(@sprint).events_by_day

    added_row = rows.detect { |row| row[:date] == Date.new(2026, 12, 10) }
    estimate_row = rows.detect { |row| row[:date] == Date.new(2026, 12, 11) }
    assert_equal 1, added_row[:added]
    assert_equal 3.0, estimate_row[:estimate_delta]
  end

  def test_removal_from_the_sprint_is_counted
    add_journal(Time.zone.local(2026, 12, 12, 9), [
      {:property => 'attr', :prop_key => 'sprint_id', :old_value => @sprint.id.to_s, :value => nil}
    ])

    totals = Scrum::SprintHistory.new(@sprint).totals

    assert_equal 1, totals[:removed]
  end

  def test_an_empty_sprint_has_no_rows
    assert_equal [], Scrum::SprintHistory.new(@sprint).events_by_day
  end
end
