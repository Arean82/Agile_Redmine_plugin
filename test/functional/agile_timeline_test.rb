# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The issues_timeline endpoint: events or durations for issue ids over a window.
class AgileTimelineTest < Redmine::ControllerTest
  tests AgileTimelineController
  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :projects_trackers, :enumerations, :enabled_modules

  def setup
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => User.find(1), :action => 'api')
    @issue = Issue.find(1)
  end

  def teardown
    @token.destroy
  end

  def test_events_are_returned_for_a_requested_issue
    get :index, :params => { :issue_ids => [@issue.id], :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)['issues_timeline']
    assert_equal 1, body['total']
    assert body['issues'].first['id'] == @issue.id
    assert body.key?('refs')
  end

  def test_durations_mode_is_supported
    get :index, :params => { :issue_ids => [@issue.id], :mode => 'durations',
                             :format => 'json', :key => @token.value }

    assert_response :success
    row = JSON.parse(@response.body)['issues_timeline']['issues'].first
    assert row.key?('span')
    assert row.key?('in_status')
  end

  def test_an_unknown_field_is_refused
    get :index, :params => { :issue_ids => [@issue.id], :fields => { :nonsense => 'all' },
                             :format => 'json', :key => @token.value }

    assert_response :unprocessable_entity
  end

  def test_an_unparseable_date_is_refused
    get :index, :params => { :issue_ids => [@issue.id], :from => 'yesterday-ish',
                             :format => 'json', :key => @token.value }

    assert_response :unprocessable_entity
  end

  def test_anonymous_is_unauthorized
    get :index, :params => { :issue_ids => [@issue.id], :format => 'json' }

    assert_response :unauthorized
  end

  def test_include_trims_the_sections
    get :index, :params => { :issue_ids => [@issue.id], :include => ['events'],
                             :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)['issues_timeline']
    row = body['issues'].first
    assert row.key?('events')
    refute row.key?('initial'), 'initial was not requested'
    refute row.key?('final'), 'final was not requested'
    refute body.key?('refs'), 'refs was not requested'
    assert body.key?('has_more')
    assert body.key?('next_offset')
  end

  def test_count_only_answers_the_event_counts
    get :index, :params => { :issue_ids => [@issue.id], :count_only => '1',
                             :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)['issues_timeline']
    assert_equal 1, body['total']
    assert body['issues'].first.key?('events')
    refute body.key?('window'), 'count_only carries no window'
  end

  def test_count_only_refuses_include
    get :index, :params => { :issue_ids => [@issue.id], :count_only => '1', :include => ['events'],
                             :format => 'json', :key => @token.value }

    assert_response :unprocessable_entity
  end

  def test_an_unknown_section_is_refused
    get :index, :params => { :issue_ids => [@issue.id], :include => ['nonsense'],
                             :format => 'json', :key => @token.value }

    assert_response :unprocessable_entity
  end

  def test_a_section_of_the_other_mode_is_refused
    get :index, :params => { :issue_ids => [@issue.id], :include => ['span'],
                             :format => 'json', :key => @token.value }

    assert_response :unprocessable_entity
  end

  def test_paging_reports_has_more_and_next_offset
    get :index, :params => { :issue_ids => [Issue.find(1).id, Issue.find(2).id], :limit => 1,
                             :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)['issues_timeline']
    assert_equal 2, body['total']
    assert_equal 1, body['issues'].size
    assert_equal true, body['has_more']
    assert_equal 1, body['next_offset']

    get :index, :params => { :issue_ids => [Issue.find(1).id, Issue.find(2).id], :limit => 1,
                             :offset => 1, :format => 'json', :key => @token.value }
    body = JSON.parse(@response.body)['issues_timeline']
    assert_equal false, body['has_more']
    assert_nil body['next_offset']
  end

  def test_durations_carry_the_assignee_breakdowns_and_transitions
    get :index, :params => { :issue_ids => [@issue.id], :mode => 'durations',
                             :fields => { :status_id => 'all', :assigned_to_id => 'all' },
                             :format => 'json', :key => @token.value }

    assert_response :success
    row = JSON.parse(@response.body)['issues_timeline']['issues'].first
    assert row.key?('by_assignee')
    assert row.key?('in_status_by_assignee')
    assert row.key?('transitions')
    assert_equal(row['span']['seconds'], row['by_assignee'].sum { |entry| entry['seconds'] })
  end

  def test_sprint_values_select_issues_ever_in_a_sprint
    sprint = Sprint.create!(:name => 'Timeline sprint', :project => Project.find(1), :user => User.find(1),
                            :sprint_start_date => Date.today - 1, :sprint_end_date => Date.today + 8,
                            :status => 'open')
    get :index, :params => { :fields => { :agile_sprint_id => { :values => [sprint.id.to_s] } },
                             :format => 'json', :key => @token.value }

    assert_response :success
    body = JSON.parse(@response.body)['issues_timeline']
    assert body.key?('issues')
  ensure
    Sprint.where(:id => sprint && sprint.id).destroy_all
  end
end
