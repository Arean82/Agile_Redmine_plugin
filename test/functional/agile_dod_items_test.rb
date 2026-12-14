# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The Definition of Done lines are read and written per project: the list is
# replaced as a whole, and writing needs manage_dod_items.
class AgileDodItemsTest < Redmine::ControllerTest
  tests AgileDodItemsController

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    AgileDodItem.where(:project_id => @project.id).delete_all
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
  end

  def teardown
    AgileDodItem.where(:project_id => @project.id).delete_all
  end

  def api_params(extra = {})
    { :project_id => @project.identifier, :format => 'json', :key => @token.value }.merge(extra)
  end

  def test_api_lists_no_items_initially
    get :show, :params => api_params

    assert_response :success
    assert_equal [], JSON.parse(response.body)['items']
  end

  def test_update_replaces_the_list
    put :update, :params => api_params(:labels => ['Reviewed', 'Merged'], :required => ['Reviewed'])

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal %w[Reviewed Merged], (payload['items'].map { |item| item['label'] })
    assert_equal [true, false], (payload['items'].map { |item| item['required'] })
  end

  def test_update_removes_lines_left_empty
    put :update, :params => api_params(:labels => ['Reviewed', 'Temp'])
    put :update, :params => api_params(:labels => ['Reviewed'])

    assert_equal 1, AgileDodItem.where(:project_id => @project.id).count
  end

  def test_update_requires_the_manage_permission
    token = Token.create!(:user => User.find(2), :action => 'api')
    put :update, :params => api_params(:key => token.value, :labels => ['Reviewed'])

    assert_response :forbidden
    assert_equal 0, AgileDodItem.where(:project_id => @project.id).count
  end

  def test_the_settings_form_posts_one_flag_per_row
    @request.session[:user_id] = 1
    put :update, :params => { :project_id => @project.identifier,
                              :labels => ['Reviewed', 'Merged'],
                              :required_flags => { '0' => '1', '1' => '0' } }

    assert_response :redirect
    items = AgileDodItem.for_project(@project)
    assert_equal %w[Reviewed Merged], items.map(&:label)
    assert_equal [true, false], items.map(&:required)
  end

  def test_clearing_every_row_removes_all_lines
    @request.session[:user_id] = 1
    put :update, :params => { :project_id => @project.identifier, :labels => ['Reviewed'] }
    assert_equal 1, AgileDodItem.where(:project_id => @project.id).count

    put :update, :params => { :project_id => @project.identifier,
                              :labels => ['', ''], :required_flags => { '0' => '0', '1' => '0' } }

    assert_response :redirect
    assert_equal 0, AgileDodItem.where(:project_id => @project.id).count
  end
end
