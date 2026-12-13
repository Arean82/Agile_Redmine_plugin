# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The saved-view endpoints are scoped to their owner: a second user gets a 404
# when they try to touch someone else's view.
class ScrumBoardQueriesTest < Redmine::ControllerTest
  tests ScrumBoardQueriesController

  fixtures :users

  def setup
    @owner = User.find(1)
    @other = User.find(2)
    @request.session[:user_id] = @owner.id
    @query = ScrumBoardQuery.create!(:user => @owner, :name => 'Mine')
  end

  def test_requires_login
    @request.session[:user_id] = nil
    get :index

    assert_response :redirect
  end

  def test_index_lists_only_own_views
    ScrumBoardQuery.create!(:user => @other, :name => 'Theirs')

    get :index

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal ['Mine'], (payload['queries'].map { |query| query['name'] })
  end

  def test_create_stores_filters_and_rules
    post :create, :params => { :name => 'New view',
                               :filters => { :query => 'bug', :swimlane => 'priority' },
                               :color_rules => [{ :field => 'class_of_service',
                                                  :value => 'expedite', :color => '#ef4444' }] }

    assert_response :success
    payload = JSON.parse(response.body)
    assert payload['ok']
    stored = ScrumBoardQuery.find(payload['query']['id'])
    assert_equal 'bug', stored.filters['query']
    assert_equal 'expedite', stored.color_rules.first['value']
  end

  def test_create_rejects_a_duplicate_name_for_the_same_user
    post :create, :params => { :name => 'Mine' }

    assert_response :unprocessable_entity
  end

  def test_update_replaces_rules
    put :update, :params => { :id => @query.id,
                              :color_rules => [{ :field => 'priority_id', :value => '5', :color => '#0f0' }] }

    assert_response :success
    assert_equal 'priority_id', @query.reload.color_rules.first['field']
  end

  def test_destroy_removes_the_view
    delete :destroy, :params => { :id => @query.id }

    assert_response :success
    assert_nil ScrumBoardQuery.find_by(:id => @query.id)
  end

  def test_cannot_touch_another_users_view
    theirs = ScrumBoardQuery.create!(:user => @other, :name => 'Theirs')

    delete :destroy, :params => { :id => theirs.id }
    assert_response :not_found
    assert_not_nil ScrumBoardQuery.find_by(:id => theirs.id)

    put :update, :params => { :id => theirs.id, :name => 'Hijacked' }
    assert_response :not_found
  end
end
