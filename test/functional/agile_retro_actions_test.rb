# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The retrospective page adds, ticks and deletes action items; the JSON API and
# the page share the same records.
class AgileRetroActionsTest < Redmine::ControllerTest
  tests AgileRetroActionsController
  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :projects_trackers, :enumerations

  def setup
    @request.session[:user_id] = 1
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @sprint = Sprint.create!(:name => 'Retro API sprint', :project => @project, :user => User.find(1),
                             :sprint_start_date => Date.today, :sprint_end_date => Date.today + 9,
                             :status => 'open')
  end

  def teardown
    AgileRetroAction.where(:sprint_id => @sprint.id).delete_all
    Sprint.where(:id => @sprint.id).destroy_all
    @token.destroy
  end

  def test_create_from_the_page
    post :create, :params => { :sprint_id => @sprint.id, :description => 'Book the demo slot',
                               :owner_id => 2, :due_date => (Date.today + 5).to_s }

    assert_response :redirect
    action = AgileRetroAction.where(:sprint_id => @sprint.id).first
    assert_not_nil action
    assert_equal 'Book the demo slot', action.description
    assert_equal 2, action.owner_id
  end

  def test_an_empty_description_is_refused
    post :create, :params => { :sprint_id => @sprint.id, :description => '   ' }

    assert_response :redirect
    assert_equal 0, AgileRetroAction.where(:sprint_id => @sprint.id).count
  end

  def test_a_blank_description_is_refused_over_the_api
    post :create, :params => { :sprint_id => @sprint.id, :description => '   ',
                               :format => 'json', :key => @token.value }

    assert_response :unprocessable_entity
  end

  def test_tick_a_done_action
    action = AgileRetroAction.create!(:sprint => @sprint, :project => @project,
                                      :description => 'Add a definition of ready')
    patch :update, :params => { :id => action.id, :done => '1' }

    assert_response :redirect
    assert_equal Date.today, action.reload.done_on
  end

  def test_reopen_and_delete_over_the_api
    action = AgileRetroAction.create!(:sprint => @sprint, :project => @project,
                                      :description => 'Add a definition of ready',
                                      :done_on => Date.today)

    patch :update, :params => { :id => action.id, :done => '0', :format => 'json', :key => @token.value }
    assert_response :success
    assert_nil action.reload.done_on

    delete :destroy, :params => { :id => action.id, :format => 'json', :key => @token.value }
    assert_response :success
    assert_nil AgileRetroAction.find_by(:id => action.id)
  end

  def test_index_api_returns_the_actions_and_the_stats
    AgileRetroAction.create!(:sprint => @sprint, :project => @project, :description => 'One')
    AgileRetroAction.create!(:sprint => @sprint, :project => @project, :description => 'Two',
                             :done_on => Date.today)

    get :index, :params => { :sprint_id => @sprint.id, :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)
    assert_equal 2, body['total_count']
    assert_equal 1, body['stats']['open']
    assert_equal 1, body['stats']['done']
  end

end
