# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The standalone WBS page is a filtered tree: the Sprint and Tracker selects
# narrow the roots, descendants of a matching root are always kept, and the tree
# can be collapsed, expanded and re-parented.
class AgileWbsTest < Redmine::ControllerTest
  tests AgileWbsController

  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations, :sprints

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:wbs)
    @project.enable_module!(:scrum)
    @project.reload
    @sprint = Sprint.where(:project_id => @project.id, :is_product_backlog => false).first ||
              Sprint.create!(:name => 'WBS Filter Sprint', :project => @project,
                             :sprint_start_date => Date.today, :sprint_end_date => Date.today + 14)
    @tracker_a = @project.trackers.first
    @tracker_b = Tracker.where.not(:id => @tracker_a.id).first
    @root_a = create_issue('WBS root in sprint', @tracker_a, @sprint.id)
    @root_b = create_issue('WBS root without sprint', @tracker_b, nil)
    @child_a = create_issue('WBS child', @tracker_a, @sprint.id, @root_a.id)
  end

  def create_issue(subject, tracker, sprint_id, parent_id = nil)
    Issue.create!(:project => @project, :author_id => 1, :tracker => tracker,
                  :subject => subject, :sprint_id => sprint_id, :parent_issue_id => parent_id)
  end

  def test_without_filters_every_root_is_listed
    get :index, :params => { :project_id => @project.identifier }

    assert_response :success
    assert_select "tr.scrum-wbs-row[data-issue-id=?]", @root_a.id.to_s
    assert_select "tr.scrum-wbs-row[data-issue-id=?]", @root_b.id.to_s
  end

  def test_tracker_filter_narrows_the_roots
    get :index, :params => { :project_id => @project.identifier, :tracker_id => @tracker_b.id }

    assert_response :success
    assert_select "tr.scrum-wbs-row[data-issue-id=?]", @root_b.id.to_s
    assert_select "tr.scrum-wbs-row[data-issue-id=?]", @root_a.id.to_s, :count => 0
  end

  def test_sprint_filter_narrows_the_roots_and_keeps_their_children
    get :index, :params => { :project_id => @project.identifier, :sprint_id => @sprint.id }

    assert_response :success
    assert_select "tr.scrum-wbs-row[data-issue-id=?]", @root_a.id.to_s
    assert_select "tr.scrum-wbs-row[data-issue-id=?][data-parent-id=?]",
                  @child_a.id.to_s, @root_a.id.to_s
    assert_select "tr.scrum-wbs-row[data-issue-id=?]", @root_b.id.to_s, :count => 0
  end

  def test_both_filters_apply_together
    get :index, :params => { :project_id => @project.identifier,
                             :sprint_id => @sprint.id, :tracker_id => @tracker_b.id }

    assert_response :success
    assert_select 'p.nodata'
    assert_select 'tr.scrum-wbs-row', :count => 0
  end

  def test_filter_form_offers_sprint_and_tracker_selects
    get :index, :params => { :project_id => @project.identifier }

    assert_response :success
    assert_select 'select#wbs-sprint-filter'
    assert_select 'select#wbs-tracker-filter'
    assert_select 'select#wbs-sprint-filter option[value=?]', @sprint.id.to_s
    assert_select 'select#wbs-tracker-filter option[value=?]', @tracker_b.id.to_s
  end

  def test_selected_filter_stays_selected
    get :index, :params => { :project_id => @project.identifier, :tracker_id => @tracker_b.id }

    assert_select 'select#wbs-tracker-filter option[selected][value=?]', @tracker_b.id.to_s
  end

  def test_tree_offers_collapse_expand_and_reparent_controls
    get :index, :params => { :project_id => @project.identifier }

    assert_response :success
    assert_select '#wbs-expand-all'
    assert_select '#wbs-collapse-all'
    assert_select "span.scrum-wbs-toggle[data-issue-id=?]", @root_a.id.to_s
    assert_select 'div.scrum-wbs-root-drop[data-reparent-url]'
  end

  def test_api_response_reports_the_active_filters
    Setting.rest_api_enabled = '1'
    token = Token.create!(:user => User.find(1), :action => 'api')

    get :index, :params => { :project_id => @project.identifier, :format => 'json',
                             :tracker_id => @tracker_b.id, :key => token.value }

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal @tracker_b.id.to_s, payload['filters']['tracker_id']
    ids = payload['nodes'].map { |node| node['id'] }
    assert_includes ids, @root_b.id
    assert_not_includes ids, @root_a.id
    # Every returned root must actually belong to the requested tracker, whatever
    # else the fixtures put in the project.
    payload['nodes'].each { |node| assert_equal @tracker_b.id, node['tracker_id'] }
  end

  def test_work_type_filter_narrows_the_roots_to_the_mapped_trackers
    Setting.plugin_Agile_Redmine_plugin =
      Setting.plugin_Agile_Redmine_plugin.merge('spike_tracker_ids' => [@tracker_a.id])

    get :index, :params => { :project_id => @project.identifier, :work_type => 'spike' }

    assert_response :success
    assert_select "tr.scrum-wbs-row[data-issue-id=?]", @root_a.id.to_s
    assert_select "tr.scrum-wbs-row[data-issue-id=?]", @root_b.id.to_s, :count => 0
    assert_select '#wbs-work-type-filter'
  ensure
    Setting.plugin_Agile_Redmine_plugin =
      Setting.plugin_Agile_Redmine_plugin.merge('spike_tracker_ids' => [])
  end
end
