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
    @epic = Issue.new(:project => @project)
    @epic.tracker = @project.trackers.first
    @epic.author = User.find(1)
    @epic.subject = 'Program epic'
    @epic.due_date = Date.today + 30
    @epic.save!

    @child = Issue.new(:project => @project)
    @child.tracker = @project.trackers.first
    @child.author = User.find(1)
    @child.subject = 'Epic child'
    @child.parent_issue_id = @epic.id
    @child.save!
    @child.reload
    @child.sprint_id = @sprint.id
    @child.save!(:validate => false)

    # Saving the child recalculates its parent, so the epic's dates are written
    # after the child exists instead of before it.
    @epic.reload
    @epic.project_id = @project.id
    @epic.parent_id = nil
    @epic.due_date = Date.today + 30
    @epic.save!(:validate => false)
    @epic.reload

    # The board selects visible root issues that carry a due date, so pin those
    # three facts here: when one of them is lost the grid is simply empty and the
    # assertion below would report a missing row instead of the real reason.
    assert_nil @epic.parent_id, 'the epic must stay a root issue'
    assert_equal Date.today + 30, @epic.due_date, 'the epic must keep its due date'
    assert_equal @project.id, @epic.project_id, 'the epic must stay in the project'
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
    assert_select 'th', :text => /#{Regexp.escape(@sprint.name)}/
    assert_select "tr[data-epic-id='#{@epic.id}'] td.scrum-program-cell", :text => /0\/1/
  end

  def test_api_lists_epics_with_their_sprint_progress
    @request.session[:user_id] = 1
    get :index, :params => { :format => 'json', :key => @token.value }

    assert_response :success
    payload = JSON.parse(response.body)
    epic = payload['epics'].detect { |entry| entry['id'] == @epic.id }
    assert_not_nil epic, "epic #{@epic.id} missing from: #{payload['epics'].map { |e| e['id'] }.inspect}"
    assert_equal 1, epic['sprints'][@sprint.id.to_s]['total']
  end
end
