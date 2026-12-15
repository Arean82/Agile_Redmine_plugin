# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The version page (Redmine's own) carries the release burndown summary when the
# project runs the agile module and the user may view the release plan.
class VersionPageTest < Redmine::IntegrationTest
  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :trackers, :issue_statuses, :issues, :enumerations, :versions

  def setup
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    log_user('admin', 'admin')
  end

  def test_the_version_page_shows_the_release_burndown_box
    version = Version.create!(:project => @project, :name => 'Hook version',
                              :effective_date => Date.today + 7)

    get "/versions/#{version.id}"

    assert_response :success
    assert_select '#scrum-version-agile'
    assert_select '#scrum-version-agile a[href*="burndown"]'
  ensure
    version.destroy if version
  end

  def test_a_project_without_the_module_gets_no_box
    other = Project.find(2)
    other.enable_module!(:scrum)
    other.disable_module!(:scrum)
    version = Version.create!(:project => other, :name => 'No module version')

    get "/versions/#{version.id}"

    assert_response :success
    assert_select '#scrum-version-agile', :count => 0
  ensure
    version.destroy if version
  end
end
