# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# A project's Definition of Done blocks closing an issue while a required item is
# unticked, and does nothing when the enforce setting is off or the project has
# no items.
class AgileDodTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enumerations, :enabled_modules

  def setup
    @project = Project.find(1)
    @issue = Issue.find(1)
    @closed_status = IssueStatus.where(:is_closed => true).first
    @open_status = IssueStatus.where(:is_closed => false).first
    AgileDodCheck.where(:issue_id => @issue.id).delete_all
    AgileDodItem.where(:project_id => @project.id).delete_all
    @item = AgileDodItem.create!(:project_id => @project.id, :label => 'Reviewed', :position => 1, :required => true)
    @issue.reload
  end

  def teardown
    AgileDodItem.where(:project_id => @project.id).delete_all
    AgileDodCheck.where(:issue_id => @issue.id).delete_all
    Setting.plugin_Agile_Redmine_plugin = Setting.plugin_Agile_Redmine_plugin.merge('dod_enforce' => '0')
  end

  def enforce!
    Setting.plugin_Agile_Redmine_plugin = Setting.plugin_Agile_Redmine_plugin.merge('dod_enforce' => '1')
  end

  def test_closing_is_blocked_while_a_required_item_is_unticked
    enforce!
    @issue.status = @closed_status

    assert_not @issue.valid?
    assert @issue.errors[:base].any?
  end

  def test_closing_is_allowed_once_the_item_is_ticked
    enforce!
    AgileDodCheck.create!(:issue_id => @issue.id, :agile_dod_item_id => @item.id, :checked_by_id => 1, :checked_on => Time.current)
    @issue.status = @closed_status

    assert @issue.valid?
  end

  def test_optional_items_do_not_block
    @item.update!(:required => false)
    enforce!
    @issue.status = @closed_status

    assert @issue.valid?
  end

  def test_nothing_blocks_when_enforcement_is_off
    @issue.status = @closed_status

    assert @issue.valid?
  end

  def test_a_project_without_items_keeps_the_older_behaviour
    AgileDodItem.where(:project_id => @project.id).delete_all
    enforce!
    @issue.status = @closed_status

    assert @issue.valid?
  end
end
