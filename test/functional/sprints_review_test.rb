# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The sprint review page reads only the sprint's own data: what finished, what
# carried over, the improvement loop and the build state.
class SprintsReviewTest < Redmine::ControllerTest
  tests SprintsController
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @sprint = Sprint.create!(:name => 'Review sprint', :project => @project, :user => User.find(1),
                             :sprint_start_date => Date.today - 10, :sprint_end_date => Date.today - 1,
                             :status => 'closed')
  end

  def teardown
    AgileRetroAction.where(:sprint_id => @sprint.id).delete_all
    Issue.where(:sprint_id => @sprint.id).update_all(:sprint_id => nil)
    Sprint.where(:id => @sprint.id).destroy_all
  end

  def test_the_review_page_renders
    get :review, :params => { :id => @sprint.id }

    assert_response :success
    assert_select '#scrum-sprint-review'
    assert_select 'th', :text => I18n.t(:label_sprint_review_completed)
    assert_select 'th', :text => I18n.t(:label_retro_actions)
  end

  def test_the_review_shows_the_sprint_goal
    @sprint.update_columns(:sprint_goal => 'Ship the burndown')

    get :review, :params => { :id => @sprint.id }

    assert_response :success
    assert_select 'th', :text => I18n.t(:label_sprint_goal)
    assert_select 'td', :text => 'Ship the burndown'
  end

  def test_the_summary_counts_completed_and_retro_actions
    AgileRetroAction.create!(:sprint => @sprint, :project => @project, :description => 'One')

    summary = @sprint.review_summary

    assert_equal 0, summary[:completed].size
    assert_equal 1, summary[:retro_open]
    assert_equal 0, summary[:retro_done]
    assert_nil summary[:build_pass_rate]
  end
end
