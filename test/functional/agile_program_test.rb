# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The program board shows epics across the open sprints: a login-only global
# page, with one cell per epic and sprint carrying the progress of that sprint.
class AgileProgramTest < Redmine::ControllerTest
  tests AgileProgramController

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enabled_modules, :enumerations, :sprints

  def setup
    # An API request authenticates with a key, never with the session.
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.reload
    @sprint = Sprint.where(:project_id => @project.id, :is_product_backlog => false).first ||
              Sprint.create!(:name => 'Program Sprint', :project => @project, :status => 'open',
                             :sprint_start_date => Date.today, :sprint_end_date => Date.today + 14)
    @epic = Issue.create!(:project => @project, :author_id => 1, :tracker_id => 1,
                          :subject => 'Program epic', :due_date => Date.today + 30)
    @child = Issue.create!(:project => @project, :author_id => 1, :tracker_id => 1,
                           :subject => 'Epic child', :parent_issue_id => @epic.id)
    @child.update_columns(:sprint_id => @sprint.id)
  end

  def test_requires_login
    get :index

    assert_response :redirect
  end

  def test_renders_epics_against_sprints
    @request.session[:user_id] = 1
    get :index

    assert_response :success
    assert_select 'table.scrum-program-board'
    assert_select 'th', :text => /Program Sprint/
    assert_select 'td', :text => /0\/1/
  end

  def test_api_lists_epics_with_their_sprint_progress
    @request.session[:user_id] = 1
    get :index, :params => { :format => 'json', :key => @token.value }

    assert_response :success
    payload = JSON.parse(response.body)
    epic = payload['epics'].detect { |entry| entry['id'] == @epic.id }
    assert_not_nil epic
    assert_equal 1, epic['sprints'][@sprint.id.to_s]['total']
  end
end
