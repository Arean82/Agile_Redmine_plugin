# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The WIP guard is the single place both boards ask whether a move is allowed, so
# the warn/block policy is pinned here rather than only through a controller.
class WipGuardTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations

  def setup
    @project = Project.find(1)
    @sprint = Sprint.create!(:name => 'WIP guard sprint', :project => @project,
                             :user => User.find(1),
                             :sprint_start_date => Date.today, :sprint_end_date => Date.today + 9,
                             :status => 'open')
    @status = IssueStatus.where(:is_closed => false).order(:position).first
    @other_status = IssueStatus.where(:is_closed => false).order(:position).second
  end

  def teardown
    Issue.where(:sprint_id => @sprint.id).update_all(:sprint_id => nil)
    @sprint.destroy
  end

  def make_issue(status, subject)
    issue = Issue.new(:project => @project, :tracker => @project.trackers.first,
                      :author => User.find(1), :subject => subject, :status => status,
                      :priority => IssuePriority.first)
    issue.sprint_id = @sprint.id
    issue.save!
    issue
  end

  def scope
    Issue.where(:sprint_id => @sprint.id)
  end

  def test_exceeded_when_the_limit_is_reached_by_other_issues
    with_settings :plugin_Agile_Redmine_plugin => { 'wip_limit' => 1, 'wip_limit_policy' => 'warn' } do
      first = make_issue(@status, 'first in column')
      second = make_issue(@other_status, 'moving into the column')

      assert Scrum::WipGuard.exceeded?(scope, @status.id, second)
      refute Scrum::WipGuard.exceeded?(scope, @status.id, first)
      refute Scrum::WipGuard.exceeded?(scope, @other_status.id, second)
    end
  end

  def test_warn_policy_never_blocks
    with_settings :plugin_Agile_Redmine_plugin => { 'wip_limit' => 1, 'wip_limit_policy' => 'warn' } do
      make_issue(@status, 'filling the column')
      moving = make_issue(@other_status, 'moving into the column')

      refute Scrum::WipGuard.blocked?(scope, @status.id, moving)
    end
  end

  def test_block_policy_blocks_a_full_column
    with_settings :plugin_Agile_Redmine_plugin => { 'wip_limit' => 1, 'wip_limit_policy' => 'block' } do
      make_issue(@status, 'filling the column')
      moving = make_issue(@other_status, 'moving into the column')

      assert Scrum::WipGuard.blocked?(scope, @status.id, moving)
      assert_match @status.name, Scrum::WipGuard.limit_message(@status.id)
    end
  end

  def test_under_the_limit_never_blocks
    with_settings :plugin_Agile_Redmine_plugin => { 'wip_limit' => 2, 'wip_limit_policy' => 'block' } do
      make_issue(@status, 'first in the column')
      moving = make_issue(@other_status, 'moving into the column')

      refute Scrum::WipGuard.exceeded?(scope, @status.id, moving)
      refute Scrum::WipGuard.blocked?(scope, @status.id, moving)
    end
  end

  def test_expedite_items_are_not_counted_towards_the_limit
    field = IssueCustomField.create!(:name => 'Guard class of service', :field_format => 'list',
                                     :possible_values => ['Standard', 'Expedite'],
                                     :is_for_all => true, :tracker_ids => @project.trackers.pluck(:id))
    with_settings :plugin_Agile_Redmine_plugin => { 'wip_limit' => 1, 'wip_limit_policy' => 'block',
                                                   'class_of_service_custom_field_id' => field.id } do
      expedite = make_issue(@status, 'expedite item')
      expedite.reload.custom_value_for(field.id).update!(:value => 'Expedite')
      moving = make_issue(@other_status, 'moving into the column')

      refute Scrum::WipGuard.exceeded?(scope, @status.id, moving),
             'an expedite issue must not consume the WIP limit'
    end
    field.destroy
  end
end
