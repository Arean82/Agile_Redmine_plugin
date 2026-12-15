# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The Definition of Ready settings save and read back, and ticking a line on the
# issue answers the readiness state.
class AgileDorItemsTest < Redmine::ControllerTest
  tests AgileDorItemsController
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    AgileDorItem.where(:project_id => @project.id).delete_all
  end

  def teardown
    AgileDorItem.where(:project_id => @project.id).delete_all
  end

  def test_save_readiness_lines
    put :update, :params => { :project_id => @project.identifier,
                              :labels => ['Acceptance criteria', 'Estimated', '', ''],
                              :required_flags => { '0' => '1', '1' => '0', '2' => '0', '3' => '0' } }

    assert_response :redirect
    items = AgileDorItem.for_project(@project)
    assert_equal ['Acceptance criteria', 'Estimated'], items.map(&:label)
    assert_equal [true, false], items.map(&:required)
  end

  def test_readiness_lines_are_returned_as_json
    AgileDorItem.create!(:project_id => @project.id, :label => 'Acceptance criteria', :required => true)

    get :show, :params => { :project_id => @project.identifier }

    assert_response :redirect
    assert_match %r{/projects/ecookbook/settings/dor}, @response.location
  end

  def test_ticking_a_readiness_line_on_the_issue
    item = AgileDorItem.create!(:project_id => @project.id, :label => 'Acceptance criteria',
                               :required => true)
    issue = Issue.find(1)
    issue.update_columns(:project_id => @project.id, :tracker_id => @project.trackers.first.id)

    @controller = AgileDorChecksController.new
    patch :update, :params => { :issue_id => issue.id, :item_ids => [item.id] }

    assert_response :redirect
    assert_equal [item.id], AgileDorCheck.checked_item_ids(issue.id)
    assert Scrum::Readiness.ready?(issue.reload)
  ensure
    AgileDorCheck.where(:issue_id => issue.id).delete_all
  end
end
