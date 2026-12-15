# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# agile_data reads an issue's agile fields and accepts the nested
# agile_data_attributes form on the issue update.
class AgileDataTest < Redmine::ControllerTest
  tests AgileDataController
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.enable_module!(:issue_tracking)
    @project.reload
    @sprint = Sprint.create!(:name => 'Data sprint', :project => @project, :user => User.find(1),
                             :sprint_start_date => Date.today, :sprint_end_date => Date.today + 9,
                             :status => 'open')
    @issue = Issue.find(1)
    @issue.update_columns(:project_id => @project.id, :tracker_id => @project.trackers.first.id,
                          :sprint_id => @sprint.id)
  end

  def teardown
    @issue.update_columns(:sprint_id => nil)
    Sprint.where(:id => @sprint.id).destroy_all
    @token.destroy
  end

  def test_show_returns_the_agile_fields
    get :show, :params => { :issue_id => @issue.id, :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)
    assert_equal @issue.id, body['issue_id']
    assert_equal @sprint.id, body['agile_sprint_id']
    assert body.key?('story_points')
    assert body.key?('position')
  end

  def test_the_nested_attribute_sets_the_sprint
    User.current = User.find(1)
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([@project.trackers.first.id])
    issue = @issue.reload
    issue.sprint_id = nil
    issue.save!

    issue.reload.safe_attributes = { 'agile_data_attributes' => { 'agile_sprint_id' => @sprint.id } }
    assert issue.save, issue.errors.full_messages.join(', ')
    assert_equal @sprint.id, issue.reload.sprint_id
  ensure
    Scrum::Setting.unstub(:pbi_tracker_ids)
    User.current = User.anonymous
  end
end
