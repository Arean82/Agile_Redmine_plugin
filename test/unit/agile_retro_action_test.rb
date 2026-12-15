# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Retrospective actions are tracked rows: an owner, a due date and a done date,
# so the improvement loop can be measured instead of read.
class AgileRetroActionTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :projects_trackers, :enumerations

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @sprint = Sprint.create!(:name => 'Retro action sprint', :project => @project, :user => User.find(1),
                             :sprint_start_date => Date.today, :sprint_end_date => Date.today + 9,
                             :status => 'open')
  end

  def teardown
    AgileRetroAction.where(:sprint_id => @sprint.id).delete_all
    Sprint.where(:id => @sprint.id).destroy_all
  end

  def add(description, done_on = nil)
    AgileRetroAction.create!(:sprint => @sprint, :project => @project, :description => description,
                             :owner => User.find(2), :due_date => Date.today + 3, :done_on => done_on)
  end

  def test_description_is_required
    action = AgileRetroAction.new(:sprint => @sprint, :project => @project, :description => '  ')

    refute action.valid?
    assert action.errors[:description].any?
  end

  def test_for_sprint_lists_its_actions_only
    mine = add('Split the carry-over task')
    other_sprint = Sprint.create!(:name => 'Other sprint', :project => @project, :user => User.find(1),
                                  :sprint_start_date => Date.today, :sprint_end_date => Date.today + 9,
                                  :status => 'open')
    AgileRetroAction.create!(:sprint => other_sprint, :project => @project, :description => 'Other')

    assert_equal [mine.id], AgileRetroAction.for_sprint(@sprint).map(&:id)
  ensure
    other_sprint&.destroy
  end

  def test_stats_count_open_and_done
    add('Open action')
    add('Finished action', Date.today)

    stats = @sprint.retro_action_stats

    assert_equal 1, stats[:open]
    assert_equal 1, stats[:done]
    assert_equal 2, stats[:total]
  end

  def test_done_date_drives_the_json_flag
    action = add('Done action', Date.today)

    json = action.as_json
    assert_equal true, json[:done]
    assert_equal Date.today, json[:done_on]
    assert_equal User.find(2).name, json[:owner_name]
  end
end
