# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Saved board views are personal records: filters and colour rules round-trip
# through JSON, malformed rules are dropped instead of applied, and one user can
# never see another user's view.
class ScrumBoardQueryTest < ActiveSupport::TestCase

  fixtures :users

  def setup
    @user = User.find(1)
    @other = User.find(2)
  end

  def test_filters_round_trip_and_ignore_empty_values
    query = ScrumBoardQuery.new(:user => @user, :name => 'Mine')
    query.filters = { 'query' => 'bug', 'project_id' => '', 'swimlane' => 'assignee', 'bogus' => 'x' }

    assert_equal({ 'query' => 'bug', 'swimlane' => 'assignee' }, query.filters)
  end

  def test_color_rules_round_trip
    query = ScrumBoardQuery.new(:user => @user, :name => 'Colours')
    query.color_rules = [{ 'field' => 'class_of_service', 'value' => 'expedite', 'color' => '#ef4444' }]

    assert_equal [{ 'field' => 'class_of_service', 'value' => 'expedite', 'color' => '#ef4444' }],
                 query.color_rules
  end

  def test_invalid_color_rules_are_dropped
    query = ScrumBoardQuery.new(:user => @user, :name => 'Bad rules')
    query.color_rules = [
      { 'field' => 'unknown', 'value' => 'x', 'color' => '#fff' },
      { 'field' => 'priority_id', 'value' => '', 'color' => '#fff' },
      { 'field' => 'priority_id', 'value' => '5', 'color' => 'red' },
      { 'field' => 'priority_id', 'value' => '5', 'color' => '#0f0' }
    ]

    assert_equal [{ 'field' => 'priority_id', 'value' => '5', 'color' => '#0f0' }], query.color_rules
  end

  def test_broken_json_does_not_raise
    query = ScrumBoardQuery.new(:user => @user, :name => 'Broken', :filters_json => '{not json')

    assert_equal({}, query.filters)
    assert_equal [], query.color_rules
  end

  def test_name_is_unique_per_user_only
    ScrumBoardQuery.create!(:user => @user, :name => 'Shared name')
    same_user = ScrumBoardQuery.new(:user => @user, :name => 'Shared name')
    other_user = ScrumBoardQuery.new(:user => @other, :name => 'Shared name')

    assert_not same_user.valid?
    assert other_user.valid?
  end

  def test_name_is_required
    assert_not ScrumBoardQuery.new(:user => @user, :name => '').valid?
  end
end
