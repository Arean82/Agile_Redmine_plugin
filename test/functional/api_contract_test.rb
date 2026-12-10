# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require File.expand_path('../../test_helper', __FILE__)

# Pins the JSON shapes that the README documents, so the REST API cannot drift
# silently again.
module ScrumApiContractHelpers

  def enable_scrum_module
    # EnabledModule is a plain join record: creating it does not fire the
    # Project callbacks that other plugins hook into.
    EnabledModule.create!(:project_id => @project.id, :name => 'scrum')
    @project.reload
  end

  # API requests authenticate with a key, not a session: Redmine deliberately
  # ignores sessions for api_request?.
  def authenticate_with_api_key
    Setting.rest_api_enabled = '1'
    @token = Token.create!(:user => users(:users_001), :action => 'api')
  end

  def stub_scrum_settings
    Scrum::Setting.stubs(:pbi_tracker_ids).returns([1])
    Scrum::Setting.stubs(:pbi_status_ids).returns([1, 2, 3])
    Scrum::Setting.stubs(:task_tracker_ids).returns([2])
    Scrum::Setting.stubs(:task_status_ids).returns([1, 2])
  end
end

class SprintsApiContractTest < Redmine::ControllerTest
  tests SprintsController
  include ScrumApiContractHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers,
           :enumerations, :enabled_modules,
           :sprints, :sprint_efforts, :pending_efforts, :tokens

  def setup
    @project = projects(:projects_001)
    enable_scrum_module
    authenticate_with_api_key
    @sprint = sprints(:scrum_sprint_open)
    stub_scrum_settings
  end

  def test_sprint_index_honours_limit_and_offset
    get :index, :params => {:project_id => @project.id, :format => 'json', :key => @token.value,
                            :limit => 1, :offset => 0}

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 1, payload['limit']
    assert_equal 0, payload['offset']
    assert payload.key?('total_count')
    assert_equal 1, payload['sprints'].size
  end

  # LIMIT -1 is rejected by PostgreSQL, so a negative value must be clamped
  # before it reaches SQL.
  def test_a_negative_limit_is_clamped_instead_of_raising
    get :index, :params => {:project_id => @project.id, :format => 'json',
                            :key => @token.value, :limit => '-1'}

    assert_response :success
    assert_equal SprintsController::API_DEFAULT_LIMIT, JSON.parse(response.body)['limit']
  end

  def test_an_oversized_limit_is_clamped
    get :index, :params => {:project_id => @project.id, :format => 'json',
                            :key => @token.value, :limit => '99999'}

    assert_response :success
    assert_equal SprintsController::API_MAX_LIMIT, JSON.parse(response.body)['limit']
  end

  def test_a_negative_offset_is_clamped
    get :index, :params => {:project_id => @project.id, :format => 'json',
                            :key => @token.value, :offset => '-5'}

    assert_response :success
    assert_equal 0, JSON.parse(response.body)['offset']
  end

  def test_sprint_index_json_contract
    get :index, :params => {:project_id => @project.id, :format => 'json', :key => @token.value}

    assert_response :success
    payload = JSON.parse(response.body)
    assert payload.key?('sprints')
    sprint = payload['sprints'].detect { |entry| entry['id'] == @sprint.id }
    refute_nil sprint
    %w(id name start_date end_date status is_product_backlog shared description).each do |key|
      assert sprint.key?(key), "sprint index is missing #{key}"
    end
  end

  def test_sprint_show_json_contract
    get :show, :params => {:id => @sprint.id, :format => 'json', :key => @token.value}

    assert_response :success
    sprint = JSON.parse(response.body)['sprint']
    refute_nil sprint
    %w(id name start_date end_date status is_product_backlog shared description pbis).each do |key|
      assert sprint.key?(key), "sprint show is missing #{key}"
    end
    assert_kind_of Array, sprint['pbis']
  end

  def test_sprint_update_json_contract
    put :update, :params => {:id => @sprint.id, :sprint => {:name => 'Renamed Sprint'}, :format => 'json', :key => @token.value}

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 'Renamed Sprint', payload['sprint']['name']
    assert_equal 'Renamed Sprint', @sprint.reload.name
    assert payload.key?('message')
  end


  def test_sprint_burndown_data_json_contract
    get :burndown_data, :params => {:id => @sprint.id, :format => 'json', :key => @token.value}

    assert_response :success
    payload = JSON.parse(response.body)
    %w(sprint type burndown_data).each do |key|
      assert payload.key?(key), "burndown_data is missing #{key}"
    end
    assert_kind_of Array, payload['burndown_data']
    %w(id name start_date end_date).each do |key|
      assert payload['sprint'].key?(key), "burndown_data.sprint is missing #{key}"
    end
  end

  def test_sprint_burndown_data_json_contract_for_story_points
    get :burndown_data, :params => {:id => @sprint.id, :type => 'sps',
                                    :format => 'json', :key => @token.value}

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 'story_points', payload['type']
    assert_kind_of Array, payload['burndown_data']
  end

  def test_user_stats_json_contract
    get :user_stats, :params => {:id => @sprint.id, :user_id => users(:users_002).id,
                                 :format => 'json', :key => @token.value}

    assert_response :success
    payload = JSON.parse(response.body)
    %w(user sprint statistics tasks).each do |key|
      assert payload.key?(key), "user_stats is missing #{key}"
    end
    %w(total_tasks completed_tasks completion_percentage total_pending_effort
       total_spent_hours total_planned_effort remaining_effort actual_effort_by_day).each do |key|
      assert payload['statistics'].key?(key), "user_stats.statistics is missing #{key}"
    end
    assert_kind_of Array, payload['tasks']
  end

  def test_spillover_error_json_contract
    post :spillover, :params => {:id => @sprint.id, :format => 'json', :key => @token.value}

    assert_response :unprocessable_entity
    payload = JSON.parse(response.body)
    assert_kind_of Array, payload['errors']
    assert payload['errors'].any?
  end
end

class ScrumApiContractTest < Redmine::ControllerTest
  tests ScrumController
  include ScrumApiContractHelpers

  fixtures :projects, :users, :issues, :issue_statuses, :trackers,
           :enumerations, :enabled_modules,
           :sprints, :sprint_efforts, :pending_efforts, :tokens

  def setup
    @project = projects(:projects_001)
    enable_scrum_module
    authenticate_with_api_key
    stub_scrum_settings
  end

  def test_pbi_tasks_json_contract
    issue = issues(:issues_001)
    assert issue.is_pbi?, 'fixture issue must use a PBI tracker for this contract test'

    get :pbi_tasks, :params => {:id => issue.id, :format => 'json', :key => @token.value}

    assert_response :success
    payload = JSON.parse(response.body)
    %w(pbi total_tasks completed_tasks total_estimated_hours total_spent_hours
       total_pending_effort tasks).each do |key|
      assert payload.key?(key), "pbi_tasks is missing #{key}"
    end
    assert_kind_of Array, payload['tasks']
    %w(id subject tracker_id tracker_name status_id status_name story_points sprint_id closed).each do |key|
      assert payload['pbi'].key?(key), "pbi_tasks.pbi is missing #{key}"
    end
  end

end
