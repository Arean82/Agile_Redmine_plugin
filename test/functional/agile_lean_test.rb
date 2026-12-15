# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The Lean pages read the board's stage classification and the project's Lean
# settings. They are gated by the Lean practices: a Kanban project without them
# gets 403 to the page and the JSON, exactly like the menu entry disappearing.
class AgileLeanTest < Redmine::ControllerTest
  tests AgileLeanController

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enumerations, :enabled_modules

  def setup
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enable_module!(:scrum)
    @project.enable_module!(:kanban)
    @project.reload
    ScrumBoard.where(:project_id => @project.id).delete_all
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgileLeanSetting.where(:project_id => @project.id).delete_all
    @board = ScrumBoard.create!(:project => @project, :name => 'Lean board')
    ScrumBoardColumn.create!(:scrum_board => @board, :status_id => 1, :position => 1)
    ScrumBoardColumn.create!(:scrum_board => @board, :status_id => 2, :position => 2, :stage_type => 'waiting')
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
  end

  def teardown
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgileLeanSetting.where(:project_id => @project.id).delete_all
  end

  def lean!
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'lean')
  end

  def api_params(extra = {})
    { :project_id => @project.identifier, :format => 'json', :key => @token.value }.merge(extra)
  end

  def test_the_page_renders_the_metrics_when_lean_is_enabled
    lean!

    get :index, :params => { :project_id => @project.identifier }

    assert_response :success
    assert_select '#lean-kpis'
    assert_select '#lean-flow-efficiency'
    assert_select 'a.icon-help', :minimum => 1
    assert_select 'div#helpDialog_', :text => /#{Regexp.escape(I18n.t(:help_lean_dashboard_h2_1))}/
    assert_select '#lean-wait-time'
    assert_select '#lean-wip-age'
    assert_select '#lean-rework'
    assert_select '#lean-forecast'
  end

  def test_the_page_shows_the_metrics_of_a_closed_issue
    lean!
    issue = Issue.create!(:project_id => @project.id, :author_id => 1, :tracker_id => 1,
                          :status_id => 3, :subject => 'Lean closed item')
    journal = Journal.create!(:journalized_id => issue.id, :journalized_type => 'Issue',
                              :user_id => 1, :notes => '',
                              :created_on => Time.zone.parse('2026-12-01 00:00'),
                              :updated_on => Time.zone.parse('2026-12-01 00:00'))
    JournalDetail.create!(:journal_id => journal.id, :property => 'attr', :prop_key => 'status_id',
                          :old_value => '1', :value => '2')
    Issue.where(:id => issue.id).update_all(:created_on => Time.zone.parse('2026-11-28 00:00'),
                                            :closed_on => Time.zone.parse('2026-12-03 00:00'))

    get :index, :params => { :project_id => @project.identifier,
                             :from => '2026-12-01', :to => '2026-12-10' }

    assert_response :success
    assert_select '#lean-wait-by-status'
    assert_select '#lean-wip-oldest'
  ensure
    Issue.where(:id => issue&.id).destroy_all
  end

  def test_the_json_reports_the_metrics_and_the_target
    lean!

    get :index, :params => api_params

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal @board.id, payload['board_id']
    assert_equal AgileLeanSetting::DEFAULT_TARGET, payload['flow_efficiency_target']
    %w[flow_efficiency wait_time wip_age rework forecast value_stream].each do |key|
      assert payload.key?(key), "lean JSON is missing #{key}"
    end
    assert payload['flow_efficiency'].key?('ratio')
    assert payload['value_stream'].key?('stages')
  end

  def test_a_kanban_project_without_the_lean_practices_is_refused
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'kanban')

    get :index, :params => { :project_id => @project.identifier }

    assert_response :forbidden
  end

  def test_the_value_stream_page_and_json
    lean!

    get :value_stream, :params => { :project_id => @project.identifier }
    assert_response :success
    assert_select '#lean-value-stream'
    assert_select 'div#helpDialog_', :text => /#{Regexp.escape(I18n.t(:help_lean_value_stream_h2_1))}/

    get :value_stream, :params => api_params
    assert_response :success
    stages = JSON.parse(response.body)['value_stream']['stages']
    # The board's columns come first in column order; statuses observed in the
    # project but not on the board follow them.
    assert_equal [1, 2], (stages.map { |stage| stage['status_id'] }[0, 2])
    assert_equal [false, true], (stages.map { |stage| stage['waiting'] }[0, 2])
  end

  def test_update_stores_the_target_and_the_waste_field
    lean!

    put :update, :params => api_params(:flow_efficiency_target => 55, :waste_custom_field_id => '')

    assert_response :success
    assert_equal 55, AgileLeanSetting.target_for(@project)
  end

  def test_update_rejects_an_out_of_range_target
    lean!

    put :update, :params => api_params(:flow_efficiency_target => 500)

    assert_response 422
    assert_not_nil JSON.parse(response.body)['errors']
  end

end
