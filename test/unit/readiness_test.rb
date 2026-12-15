# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Definition of Ready: required lines gate a PBI entering a sprint; a project
# without lines stays open and a sprint manager may override.
class ReadinessTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    @previous_user = User.current
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @issue = Issue.find(1)
    @issue.update_columns(:project_id => @project.id, :tracker_id => @project.trackers.first.id,
                          :status_id => 1, :sprint_id => nil)
    AgileDorItem.where(:project_id => @project.id).delete_all
    @sprint = Sprint.create!(:name => 'DoR sprint', :project => @project, :user => User.find(1),
                             :sprint_start_date => Date.today + 20, :sprint_end_date => Date.today + 30,
                             :status => 'open')
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([@project.trackers.first.id])
  end

  def teardown
    Scrum::Setting.unstub(:pbi_tracker_ids)
    AgileDorCheck.where(:issue_id => @issue.id).delete_all
    AgileDorItem.where(:project_id => @project.id).delete_all
    Sprint.where(:id => @sprint.id).destroy_all
    @issue.update_columns(:sprint_id => nil)
    User.current = @previous_user
    User.current = User.find(1)
  end

  def add_item(label, required)
    AgileDorItem.create!(:project_id => @project.id, :label => label, :required => required, :position => 1)
  end

  def test_unmet_lists_only_required_unticked_items
    required = add_item('Acceptance criteria', true)
    add_item('Estimate', false)

    assert_equal [required.id], Scrum::Readiness.unmet(@issue).map(&:id)
    refute Scrum::Readiness.ready?(@issue)
  end

  def test_ticking_the_required_item_makes_it_ready
    required = add_item('Acceptance criteria', true)
    AgileDorCheck.create!(:issue_id => @issue.id, :agile_dor_item_id => required.id,
                          :checked_by_id => User.find(1).id, :checked_on => Time.current)

    assert Scrum::Readiness.unmet(@issue).empty?
    assert Scrum::Readiness.ready?(@issue)
  end

  def test_a_project_without_items_is_always_ready
    assert Scrum::Readiness.ready?(@issue)
  end

  def test_pulling_a_pbi_into_a_sprint_is_refused_until_ready
    add_item('Acceptance criteria', true)
    User.current = User.find(2)
    @issue.stubs(:allowed_to?).returns(false)
    User.current.stubs(:allowed_to?).with(:manage_sprints, @project).returns(false)
    User.current.stubs(:allowed_to?).with(:edit_issues, @project).returns(true)

    @issue.reload.sprint_id = @sprint.id

    refute @issue.save
    assert_match I18n.t(:error_dor_not_ready, :items => 'Acceptance criteria'), @issue.errors[:base].join(' ')
  end

  def test_a_sprint_manager_may_override
    add_item('Acceptance criteria', true)
    User.current = User.find(1)

    @issue.reload.sprint_id = @sprint.id

    assert @issue.save, @issue.errors.full_messages.join(', ')
  end
end
