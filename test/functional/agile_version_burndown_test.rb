# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The release burndown page of a version: gated by view_release_plan, 404 for a
# version of another project, and the same series over JSON.
class AgileVersionBurndownTest < Redmine::ControllerTest
  tests AgileVersionBurndownController
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations,
           :enabled_modules, :versions

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @version = Version.create!(:project => @project, :name => 'Burndown 1.0',
                              :effective_date => Date.today + 10)
    @request.session[:user_id] = 1
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
  end

  def teardown
    @version.destroy
    @token.destroy
  end

  def test_the_page_renders_for_a_version_of_the_project
    get :show, :params => { :project_id => @project.id, :version_id => @version.id }

    assert_response :success
    assert_select 'h2', :text => /#{@version.name}/
    assert_select '#version-burndown-chart svg'
  end

  def test_json_answers_the_series
    get :show, :params => { :project_id => @project.id, :version_id => @version.id, :format => 'json',
                            :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)
    assert_equal @version.id, body['version_id']
    assert_equal 'story_points', body['unit']
    assert_equal body['days'].size, body['remaining'].size
    assert_equal body['days'].size, body['ideal'].size
  end

  def test_a_version_of_another_project_is_not_found
    other = Version.create!(:project => Project.find(2), :name => 'Other burndown')

    get :show, :params => { :project_id => @project.id, :version_id => other.id }

    assert_response :not_found
  ensure
    other.destroy
  end

  def test_a_user_without_the_permission_is_refused
    @request.session[:user_id] = 2
    Role.find(1).remove_permission!(:view_release_plan)

    get :show, :params => { :project_id => @project.id, :version_id => @version.id }

    assert_response :forbidden
  end
end
