# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Saved chart views: personal to the user, the options round-trip through JSON,
# and another user never sees or deletes them.
class AgileChartQueriesTest < Redmine::ControllerTest
  tests AgileChartQueriesController
  fixtures :projects, :users, :roles, :members, :member_roles, :enumerations, :enabled_modules

  def setup
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
    @project = Project.find(1)
    AgileChartQuery.where(:user_id => User.find(1).id).delete_all
  end

  def teardown
    AgileChartQuery.where(:user_id => User.find(1).id).delete_all
    @token.destroy
  end

  def test_create_stores_the_options_and_lists_them
    post :create, :params => { :format => 'json', :key => @token.value, :name => 'Sprint demo',
                               :project_id => @project.id,
                               :options => { :unit => 'story_points', :interval => 'week',
                                             :cycle_status_ids => ['1', '2'] } }

    assert_response :success
    body = JSON.parse(response.body)
    assert body['ok']
    assert_equal 'story_points', body['query']['options']['unit']

    get :index, :params => { :format => 'json', :key => @token.value }
    names = JSON.parse(response.body)['queries'].map { |q| q['name'] }
    assert_includes names, 'Sprint demo'
  end

  def test_a_duplicate_name_is_refused
    post :create, :params => { :format => 'json', :key => @token.value, :name => 'Same',
                               :project_id => @project.id, :options => { :unit => 'issues' } }
    assert_response :success

    post :create, :params => { :format => 'json', :key => @token.value, :name => 'Same',
                               :project_id => @project.id, :options => { :unit => 'issues' } }
    assert_response :unprocessable_entity
  end

  def test_another_users_view_is_not_found
    other = AgileChartQuery.create!(:user_id => User.find(2).id, :name => 'Private',
                                    :project_id => @project.id)
    other.options = {'unit' => 'hours'}
    other.save!

    delete :destroy, :params => { :format => 'json', :key => @token.value, :id => other.id }

    assert_response :not_found
    assert AgileChartQuery.exists?(other.id)
  ensure
    other.destroy if other
  end

  def test_update_replaces_the_options
    query = AgileChartQuery.new(:user_id => User.find(1).id, :name => 'Mine', :project_id => @project.id)
    query.options = {'unit' => 'issues'}
    query.save!

    patch :update, :params => { :format => 'json', :key => @token.value, :id => query.id,
                                :options => { :unit => 'hours', :interval => 'month' } }

    assert_response :success
    assert_equal 'hours', query.reload.options['unit']
    assert_equal 'month', query.options['interval']
  end
end
