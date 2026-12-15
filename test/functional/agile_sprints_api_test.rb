# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The agile_sprints REST surface: filters, sums, create, update and delete that
# only unlinks the issues.
class AgileSprintsApiTest < Redmine::ControllerTest
  tests AgileSprintsController
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    Sprint.where(:project_id => @project.id).destroy_all
    @sprint = Sprint.create!(:name => 'API sprint', :project => @project, :user => User.find(1),
                             :sprint_start_date => Date.today - 2, :sprint_end_date => Date.today + 7,
                             :status => 'open')
  end

  def teardown
    Sprint.where(:project_id => @project.id).destroy_all
    @token.destroy
  end

  def test_index_lists_the_sprints_with_paging
    get :index, :params => { :project_id => @project.id, :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)
    assert_equal @project.name, body['project_name']
    assert_equal 1, body['total_count']
    assert_equal 'active', body['sprints'].first['status']
    assert_equal 'none', body['sprints'].first['sharing']
  end

  def test_index_refuses_an_unparseable_date
    get :index, :params => { :project_id => @project.id, :from => 'not-a-date',
                             :format => 'json', :key => @token.value }

    assert_response :unprocessable_entity
  end

  def test_show_returns_the_sums_and_optional_issues
    issue = Issue.find(1)
    issue.update_columns(:project_id => @project.id, :status_id => 1, :sprint_id => @sprint.id)
    get :show, :params => { :project_id => @project.id, :id => @sprint.id, :include => 'issues',
                            :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)
    assert_equal 1, body['sprint']['total_issues']
    assert_equal 1, body['issues'].size
  ensure
    issue.update_columns(:sprint_id => nil)
  end

  def test_create_maps_the_status_and_sharing_codes
    post :create, :params => { :project_id => @project.id, :format => 'json', :key => @token.value,
                               :agile_sprint => { :name => 'Created sprint',
                                                  :start_date => (Date.today + 30).to_s,
                                                  :end_date => (Date.today + 40).to_s,
                                                  :status => 0, :sharing => 2 } }

    assert_response :created
    created = Sprint.find_by(:name => 'Created sprint')
    assert_not_nil created
    assert_equal 'open', created.status
    assert_equal 'hierarchy', created.sharing
    assert created.shared
  end

  def test_update_answers_no_content
    patch :update, :params => { :project_id => @project.id, :id => @sprint.id, :format => 'json',
                                :key => @token.value, :agile_sprint => { :name => 'Renamed' } }

    assert_response :no_content
    assert_equal 'Renamed', @sprint.reload.name
  end

  def test_delete_unlinks_the_issues_instead_of_keeping_them_blocked
    issue = Issue.find(1)
    issue.update_columns(:project_id => @project.id, :sprint_id => @sprint.id)

    delete :destroy, :params => { :project_id => @project.id, :id => @sprint.id,
                                  :format => 'json', :key => @token.value }

    assert_response :no_content
    assert_nil Issue.find(issue.id).sprint_id
  end

  def test_create_and_show_carry_the_sprint_goal
    post :create, :params => { :project_id => @project.id, :format => 'json', :key => @token.value,
                               :agile_sprint => { :name => 'Goal sprint',
                                                  :start_date => (Date.today + 60).to_s,
                                                  :end_date => (Date.today + 70).to_s,
                                                  :goal => 'Ship the release burndown' } }
    assert_response :created
    created = Sprint.find_by(:name => 'Goal sprint')
    assert_equal 'Ship the release burndown', created.sprint_goal

    get :show, :params => { :project_id => @project.id, :id => created.id,
                            :format => 'json', :key => @token.value }
    assert_response :success
    assert_equal 'Ship the release burndown', JSON.parse(@response.body)['goal']
  end

  def test_closing_a_sprint_with_open_issues_is_refused
    issue = Issue.find(1)
    issue.update_columns(:project_id => @project.id, :status_id => 1, :sprint_id => @sprint.id,
                         :closed_on => nil)

    patch :update, :params => { :project_id => @project.id, :id => @sprint.id, :format => 'json',
                                :key => @token.value, :agile_sprint => { :status => 2 } }

    assert_response :unprocessable_entity
    assert_equal 'open', @sprint.reload.status
    assert_match I18n.t(:error_sprint_close_open_issues, :count => 1), @response.body
  ensure
    issue.update_columns(:sprint_id => nil)
  end
end
