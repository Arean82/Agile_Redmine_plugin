# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

class ScrumPokerTest < Redmine::ControllerTest
  tests ScrumController

  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations, :sprints

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @role = @project.members.find_by(:user_id => 2).roles.first
    @issue = Issue.find(1)
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([@issue.tracker_id])
    @request.session[:user_id] = 2
  end

  def teardown
    Scrum::Setting.unstub(:pbi_tracker_ids)
  end

  def test_vote_denied_without_edit_product_backlog
    @role.remove_permission!(:edit_product_backlog)
    post :poker_vote, :params => { :id => @issue.id, :story_points => 3 }
    assert_response :forbidden
    assert_nil ScrumPokerVote.find_by(:issue_id => @issue.id, :user_id => 2)
  end

  def test_vote_allowed_with_edit_product_backlog
    @role.add_permission!(:edit_product_backlog)
    post :poker_vote, :params => { :id => @issue.id, :story_points => 3 }
    assert_response :success
    vote = ScrumPokerVote.find_by(:issue_id => @issue.id, :user_id => 2)
    assert_not_nil vote
    assert_equal 3.0, vote.story_points
  end

  def test_non_pbi_is_rejected
    @role.add_permission!(:edit_product_backlog)
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([])
    post :poker_vote, :params => { :id => @issue.id, :story_points => 3 }
    assert_response :unprocessable_entity
  end
end
