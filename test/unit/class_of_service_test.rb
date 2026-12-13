# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Class of service and column policies: the expedite class is exempt from WIP
# limits, and a column policy is read per status id so renaming a status keeps it.
class ClassOfServiceTest < ActiveSupport::TestCase

  fixtures :projects, :users, :roles, :members, :member_roles, :issues,
           :issue_statuses, :trackers, :enabled_modules, :custom_fields,
           :custom_values, :sprints

  def setup
    @project = Project.find(1)
    @issue = Issue.find(1)
    @field = IssueCustomField.create!(:name => 'Class of Service', :field_format => 'list',
                                      :is_for_all => true, :tracker_ids => [],
                                      :possible_values => ['standard', 'expedite', 'Fixed Date'])
  end

  def set_service(value)
    CustomValue.create!(:customized => @issue, :custom_field => @field, :value => value)
    Scrum::Setting.stubs(:class_of_service_custom_field_id).returns(@field.id)
    @issue.reload
  end

  def test_standard_when_no_field_is_configured
    Scrum::Setting.stubs(:class_of_service_custom_field_id).returns(nil)
    @issue.reload

    assert_equal 'standard', @issue.scrum_class_of_service
    assert_not @issue.scrum_expedite?
    assert @issue.scrum_counts_towards_wip?
  end

  def test_value_is_normalised
    set_service('Fixed Date')
    assert_equal 'fixed_date', @issue.scrum_class_of_service
  end

  def test_expedite_is_detected_and_exempt_from_wip
    set_service('expedite')

    assert @issue.scrum_expedite?
    assert_not @issue.scrum_counts_towards_wip?
  end

  def test_unknown_value_is_reported_verbatim_and_still_counts_towards_wip
    set_service('Expedited')

    assert_equal 'expedited', @issue.scrum_class_of_service
    assert_not @issue.scrum_expedite?
    assert @issue.scrum_counts_towards_wip?
  end

  def test_column_policy_is_read_by_status_id
    status = IssueStatus.find(1)
    Scrum::Setting.stubs(:setting_or_default).with(:column_policies).
      returns({ status.id.to_s => '  No new work: finish first  ' })

    assert_equal 'No new work: finish first', Scrum::Setting.column_policy_for(status.id)
  end

  def test_column_policy_absent_returns_nil
    Scrum::Setting.stubs(:setting_or_default).with(:column_policies).returns({})

    assert_nil Scrum::Setting.column_policy_for(999_999)
  end
end
