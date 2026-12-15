# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The project settings tabs added with the methodology feature: the Methodology
# tab with the extra-practice checkboxes and the modules note, and the Lean tab
# that only appears when the Lean practices are enabled.
class ProjectMethodologySettingsTest < Redmine::IntegrationTest

  plugin_fixtures = File.expand_path('../fixtures', __dir__)
  self.fixture_paths += [plugin_fixtures] unless fixture_paths.include?(plugin_fixtures)

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :enumerations, :sprints

  def setup
    @project = projects(:projects_001)
    @project.enable_module!(:scrum)
    @project.enable_module!(:kanban)
    @project.reload
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgileLeanSetting.where(:project_id => @project.id).delete_all
    log_user('admin', 'admin')
  end

  def teardown
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgileLeanSetting.where(:project_id => @project.id).delete_all
  end

  def test_methodology_tab_shows_the_extra_practices_and_the_modules_note
    get "/projects/#{@project.identifier}/settings?tab=methodology"

    assert_response :success
    assert_select '#agile-extra-practices'
    assert_select 'input[name=?]', 'agile_methodology_profile[extra_practices][]', :minimum => 1
    assert_select '#agile-methodology-modules-note'
    assert_select 'a.icon-help', :minimum => 1
  end

  def test_lean_tab_follows_the_lean_practice
    # A project without a profile keeps every practice, so the Lean tab is there.
    get "/projects/#{@project.identifier}/settings?tab=methodology"
    assert_select '#tab-lean'

    # A Kanban project turns the Lean practices off, so the tab disappears.
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'kanban')
    get "/projects/#{@project.identifier}/settings?tab=methodology"
    assert_response :success
    assert_select '#tab-lean', :count => 0

    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'lean')
    get "/projects/#{@project.identifier}/settings?tab=methodology"
    assert_response :success
    assert_select '#tab-lean', :text => /#{Regexp.escape(I18n.t(:label_agile_lean))}/
  end

  def test_lean_tab_renders_the_target_and_the_waste_field
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'lean')

    get "/projects/#{@project.identifier}/settings?tab=lean"

    assert_response :success
    assert_select '#lean_flow_efficiency_target'
    assert_select '#lean_waste_custom_field'
    assert_select 'div#helpDialog_lean'
  end

  def test_the_settings_form_saves_extra_practices_on_top_of_the_preset
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'kanban')

    put "/projects/#{@project.identifier}/agile_methodology",
        :params => { :agile_methodology_profile => {
          :methodology => 'kanban', :extra_practices => ['', 'pairing']
        } }

    assert_response :redirect
    profile = AgileMethodologyProfile.for_project(@project)
    assert_equal ['pairing'], profile.extra_practices
    assert AgileMethodologyProfile.practice?(@project, :pairing)
  end
end
