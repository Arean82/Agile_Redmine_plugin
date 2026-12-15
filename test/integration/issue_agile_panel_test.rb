# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The issue page renders the methodology-dependent panels: the Definition of
# Done checklist, the pairing panel and the build status, and the issue form
# carries the reminder. Without the practice (or with a Scrum profile) the XP
# panels stay away.
class IssueAgilePanelTest < Redmine::IntegrationTest

  fixtures :projects, :users, :roles, :members, :member_roles, :enabled_modules,
           :issues, :issue_statuses, :trackers, :issue_categories, :enumerations,
           :workflows, :projects_trackers

  # This machine also has the unrelated redmine_risk_management plugin, whose
  # issue-show hook calls Issue#risks even when its association is not loaded.
  # The shim keeps the page renderable here; on a machine without that plugin
  # Issue already has no #risks and the shim is all the page needs.
  unless Issue.method_defined?(:risks)
    Issue.class_eval do
      def risks
        []
      end

      def risk
        nil
      end
    end
  end

  def setup
    @project = projects(:projects_001)
    @project.enable_module!(:scrum)
    @project.reload
    @issue = issues(:issues_001)
    AgileDodItem.where(:project_id => @project.id).delete_all
    AgileDodCheck.where(:issue_id => @issue.id).delete_all
    AgileCiStatus.where(:issue_id => @issue.id).delete_all
    AgilePairSession.where(:issue_id => @issue.id).delete_all
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    @item = AgileDodItem.create!(:project_id => @project.id, :label => 'Reviewed',
                                 :position => 1, :required => true)
    AgileCiStatus.record!(@issue.id, 'failed', 'abc123', 'https://ci.example.com/build/7')
    AgilePairSession.create!(:issue_id => @issue.id, :driver_id => 1, :navigator_id => 3,
                             :started_at => Time.current)
  end

  def teardown
    AgileDodItem.where(:project_id => @project.id).delete_all
    AgileDodCheck.where(:issue_id => @issue.id).delete_all
    AgileCiStatus.where(:issue_id => @issue.id).delete_all
    AgilePairSession.where(:issue_id => @issue.id).delete_all
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
  end

  def test_issue_page_renders_the_definition_of_done_checklist
    log_user('admin', 'admin')
    get "/issues/#{@issue.id}"

    assert_response :success
    assert_select '#scrum-dod .scrum-dod-check', 1
    assert_select '.scrum-dod-required', :text => I18n.t(:label_dod_required)
  end

  def test_issue_page_renders_the_pairing_panel_and_the_build_status
    log_user('admin', 'admin')
    get "/issues/#{@issue.id}"

    assert_response :success
    assert_select '#scrum-pairing .scrum-pairing-active'
    assert_select '.scrum-pairing-stop'
    assert_select '#scrum-ci .scrum-ci-badge.scrum-ci-failed'
    assert_select '#scrum-ci a.scrum-ci-link[href=?]', 'https://ci.example.com/build/7'
  end

  def test_issue_page_lists_the_build_history
    AgileCiStatus.record!(@issue.id, 'passed', 'ref-new', nil, Time.current - 30.minutes)

    log_user('admin', 'admin')
    get "/issues/#{@issue.id}"

    assert_response :success
    assert_select '#scrum-ci-history tr', :minimum => 2
    assert_select '#scrum-ci-history', :text => /ref-new/
  end

  def test_card_chip_shows_a_running_pairing_session
    log_user('admin', 'admin')
    get "/issues/#{@issue.id}"

    assert_response :success
    assert_select '.scrum-ci-ref', :text => 'abc123'
  end

  def test_the_issue_form_lists_the_definition_of_done_as_a_reminder
    log_user('admin', 'admin')
    get "/issues/#{@issue.id}/edit"

    assert_response :success
    assert_select '#scrum-dod-reminder', :text => /Reviewed/
  end

  def test_a_scrum_profile_hides_the_xp_panels
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'scrum')
    log_user('admin', 'admin')
    get "/issues/#{@issue.id}"

    assert_response :success
    assert_select '#scrum-dod'
    assert_select '#scrum-pairing', :count => 0
    assert_select '#scrum-ci', :count => 0
  end
end
