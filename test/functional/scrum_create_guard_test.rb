# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# The PBI create action used to assign issue[project_id] straight from the
# request, which bypassed Redmine's own filter: a member of one project could
# create an issue in a private project where it holds no role. Attributes now go
# through safe_attributes, so Redmine decides, and the sprint/project validation
# refuses an issue that would end up on another project's sprint.
class ScrumCreateGuardTest < Redmine::ControllerTest
  tests ScrumController

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints,
           :sprint_efforts, :pending_efforts

  def setup
    @project = projects(:projects_001)
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
    @sprint = sprints(:scrum_sprint_open)
    @tracker = @project.trackers.first
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => users(:users_002), :action => 'api')
  end

  # A json request without an API key is not an api_request?, so it falls
  # through to the js branch; the token is what selects the JSON contract.
  def create_pbi(attributes)
    post :create_pbi, :params => {:sprint_id => @sprint.id,
                                  :format => 'json',
                                  :key => @token.value,
                                  :issue => attributes}
    response
  end

  def private_project(identifier)
    Project.create!(:name => identifier.capitalize, :identifier => identifier,
                    :is_public => false)
  end

  def test_no_issue_is_created_in_a_private_project_the_user_cannot_use
    elsewhere = private_project('unrelated-project')
    create_pbi(:subject => 'Smuggled PBI', :tracker_id => @tracker.id,
               :project_id => elsewhere.id)

    assert_equal 0, Issue.where(:project_id => elsewhere.id).count,
                 'the posted project_id must not place an issue in that project'
    smuggled = Issue.find_by(:subject => 'Smuggled PBI')
    assert_not_nil smuggled, 'the PBI should still be created in the sprint project'
    assert_equal @project.id, smuggled.project_id,
                 'the posted project_id must be filtered out'
  end

  def test_a_pbi_created_without_a_project_id_lands_in_the_sprint_project
    create_pbi(:subject => 'Normal PBI', :tracker_id => @tracker.id)

    pbi = Issue.find_by(:subject => 'Normal PBI')
    assert_not_nil pbi, 'the PBI must have been created'
    assert_equal @project.id, pbi.project_id
    assert_equal @sprint.id, pbi.sprint_id
  end

end
