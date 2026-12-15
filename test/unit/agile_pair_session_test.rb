# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Pairing sessions record who drove, who navigated and for how long. A running
# session has no duration yet; stopping it stamps the end once.
class AgilePairSessionTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :issues, :issue_statuses, :trackers

  def setup
    @issue = Issue.find(1)
    AgilePairSession.where(:issue_id => @issue.id).delete_all
  end

  def test_started_session_has_no_duration_until_stopped
    session = AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 2,
                                       :started_at => Time.zone.parse('2026-01-05 10:00'), :created_by_id => 1)

    assert_nil session.minutes
    assert session.ended_at.nil?

    session.stop!(Time.zone.parse('2026-01-05 10:45'))

    assert_equal 45.0, session.reload.minutes
    refute_nil session.ended_at
  end

  def test_stopping_twice_keeps_the_first_end
    session = AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 2,
                                       :started_at => Time.zone.parse('2026-01-05 10:00'))
    session.stop!(Time.zone.parse('2026-01-05 10:30'))
    session.stop!(Time.zone.parse('2026-01-05 12:00'))

    assert_equal 30.0, session.reload.minutes
  end

  def test_started_at_is_required
    session = AgilePairSession.new(:issue_id => @issue.id)

    assert_not session.valid?
    assert session.errors[:started_at].any?
  end

  def test_driver_and_navigator_must_be_different_people
    session = AgilePairSession.new(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 1,
                                   :started_at => Time.zone.parse('2026-01-05 10:00'))

    assert_not session.valid?
    assert session.errors[:navigator_id].any?
  end

  def test_ended_at_must_be_after_started_at
    session = AgilePairSession.new(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 2,
                                   :started_at => Time.zone.parse('2026-01-05 10:00'),
                                   :ended_at => Time.zone.parse('2026-01-05 09:00'))

    assert_not session.valid?
    assert session.errors[:ended_at].any?
  end

  def test_only_one_session_may_run_on_an_issue
    AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 2,
                             :started_at => Time.zone.parse('2026-01-05 10:00'))
    second = AgilePairSession.new(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 2,
                                  :started_at => Time.zone.parse('2026-01-05 11:00'))

    assert_not second.valid?
    assert second.errors[:base].any?
  end

  def test_a_finished_session_does_not_block_a_new_one
    AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 2,
                             :started_at => Time.zone.parse('2026-01-05 10:00'),
                             :ended_at => Time.zone.parse('2026-01-05 10:30'))
    later = AgilePairSession.new(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 2,
                                 :started_at => Time.zone.parse('2026-01-05 11:00'))

    assert later.valid?
  end

  def test_a_session_needs_a_driver_and_a_navigator
    session = AgilePairSession.new(:issue_id => @issue.id, :started_at => Time.current,
                                   :driver_id => 1)

    assert_not session.valid?
    assert session.errors[:navigator_id].any?
  end

  def test_active_scope_lists_open_sessions_only
    open_session = AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 2,
                                            :started_at => Time.current)
    closed = AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 2,
                                      :started_at => 1.hour.ago, :ended_at => Time.current)

    active = AgilePairSession.active.where(:issue_id => @issue.id).map(&:id)

    assert_includes active, open_session.id
    assert_not_includes active, closed.id
  end
end
