# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Ticking a Definition of Done line replaces the issue's ticks with the posted
# list. Ticking is an issue edit, so it needs edit_issues, and items of another
# project are ignored.
class AgileDodChecksTest < Redmine::ControllerTest
  tests AgileDodChecksController

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enabled_modules

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @issue = Issue.find(1)
    AgileDodItem.where(:project_id => @project.id).delete_all
    AgileDodCheck.where(:issue_id => @issue.id).delete_all
    @required = AgileDodItem.create!(:project_id => @project.id, :label => 'Reviewed', :position => 1, :required => true)
    @optional = AgileDodItem.create!(:project_id => @project.id, :label => 'Documented', :position => 2, :required => false)
  end

  def teardown
    AgileDodItem.where(:project_id => @project.id).delete_all
    AgileDodCheck.where(:issue_id => @issue.id).delete_all
  end

  # The checklist posts to the HTML URL with a JSON Accept header: a .json URL
  # is an API request in Redmine and gets a null session.
  def tick(item_ids)
    @request.env['HTTP_ACCEPT'] = 'application/json'
    patch :update, :params => { :issue_id => @issue.id, :item_ids => item_ids }
  end

  def test_ticking_items_stores_one_check_per_item
    tick([@required.id, @optional.id])

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 2, payload['done']
    assert_equal 2, payload['total']
    assert payload['complete']
    assert_equal [@required.id, @optional.id].sort, AgileDodCheck.checked_item_ids(@issue.id).sort
  end

  def test_unticking_removes_the_check_and_reports_the_missing_required_line
    AgileDodCheck.create!(:issue_id => @issue.id, :agile_dod_item_id => @required.id,
                          :checked_by_id => 1, :checked_on => Time.current)

    tick([])

    assert_response :success
    assert_equal 0, AgileDodCheck.where(:issue_id => @issue.id).count
    payload = JSON.parse(response.body)
    refute payload['complete']
    assert_equal ['Reviewed'], payload['required_missing']
  end

  def test_only_the_posted_items_stay_ticked
    tick([@required.id, @optional.id])
    tick([@optional.id])

    assert_equal [@optional.id], AgileDodCheck.checked_item_ids(@issue.id)
  end

  def test_items_of_another_project_are_ignored
    other = Project.find(2)
    foreign = AgileDodItem.create!(:project_id => other.id, :label => 'Theirs', :position => 1, :required => true)

    tick([@required.id, foreign.id])

    assert_response :success
    assert_equal [@required.id], AgileDodCheck.checked_item_ids(@issue.id)
  end

  def test_html_request_redirects_back_to_the_issue
    patch :update, :params => { :issue_id => @issue.id, :item_ids => [@required.id] }

    assert_response :redirect
    assert_equal [@required.id], AgileDodCheck.checked_item_ids(@issue.id)
  end

  def test_ticking_needs_the_edit_issues_permission
    role = Role.create!(:name => 'DoD read only', :permissions => [:view_issues])
    member = Member.create!(:project => @project, :user_id => 4, :role_ids => [role.id])
    @request.session[:user_id] = 4

    tick([@required.id])

    assert_response :forbidden
    assert_equal 0, AgileDodCheck.where(:issue_id => @issue.id).count
  ensure
    member&.destroy
    role&.destroy
  end
end
