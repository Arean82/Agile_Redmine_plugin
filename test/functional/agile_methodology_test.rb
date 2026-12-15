# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The methodology profile is read and written per project. Reading needs the
# plugin module; writing needs manage_agile_methodology, and blank means "no
# profile", which restores every artefact.
class AgileMethodologyTest < Redmine::ControllerTest
  tests AgileMethodologyController

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    # An API request authenticates with a key, never with the session.
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
  end

  def api_params(extra = {})
    { :project_id => @project.identifier, :format => 'json', :key => @token.value }.merge(extra)
  end

  def teardown
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def test_api_reports_every_practice_when_no_profile_exists
    get :show, :params => api_params

    assert_response :success
    payload = JSON.parse(response.body)
    assert_nil payload['methodology']
    assert_equal AgileMethodologyProfile::ALL_PRACTICES.sort, payload['practices'].sort
  end

  def test_update_stores_the_methodology
    put :update, :params => api_params(:agile_methodology_profile => { :methodology => 'kanban' })

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 'kanban', payload['methodology']
    assert_includes payload['practices'], 'boards'
    assert_not_includes payload['practices'], 'sprints'
    assert_equal 'kanban', AgileMethodologyProfile.methodology_for(@project)
  end

  def test_update_with_a_blank_methodology_removes_the_profile
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'kanban')

    put :update, :params => api_params(:agile_methodology_profile => { :methodology => '' })

    assert_response :success
    assert_nil AgileMethodologyProfile.methodology_for(@project)
    assert_equal AgileMethodologyProfile::ALL_PRACTICES.sort,
                 JSON.parse(response.body)['practices'].sort
  end

  def test_update_rejects_an_unknown_methodology
    put :update, :params => api_params(:agile_methodology_profile => { :methodology => 'waterfall' })

    assert_response 422
    assert_not_nil JSON.parse(response.body)['errors']
    assert_nil AgileMethodologyProfile.methodology_for(@project)
  end

  def test_update_stores_extra_practices_on_top_of_the_preset
    put :update, :params => api_params(:agile_methodology_profile => {
                                         :methodology => 'kanban', :extra_practices => ['pairing']
                                       })

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal ['pairing'], payload['extra_practices']
    assert_includes payload['practices'], 'pairing'
    assert_includes payload['practices'], 'boards'
    assert_not_includes payload['practices'], 'sprints'
  end

  def test_update_clears_the_extra_practices_when_an_empty_list_is_sent
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'kanban',
                                    :extra_practices => %w[pairing])

    put :update, :params => api_params(:agile_methodology_profile => {
                                         :methodology => 'kanban', :extra_practices => []
                                       })

    assert_response :success
    assert_equal [], JSON.parse(response.body)['extra_practices']
    assert_not_includes JSON.parse(response.body)['practices'], 'pairing'
  end

  def test_update_requires_the_manage_permission
    # jsmith is a member of the project but holds no plugin permission.
    token = Token.create!(:user => User.find(2), :action => 'api')
    put :update, :params => api_params(:key => token.value,
                                       :agile_methodology_profile => { :methodology => 'kanban' })

    assert_response :forbidden
    assert_nil AgileMethodologyProfile.methodology_for(@project)
  end
end
