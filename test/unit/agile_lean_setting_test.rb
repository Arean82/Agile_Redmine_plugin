# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Per-project Lean settings: a project without a row keeps the defaults, a stored
# target is validated to 1-100, and a blank waste field means "not configured".
class AgileLeanSettingTest < ActiveSupport::TestCase

  fixtures :projects

  def setup
    @project = Project.find(1)
    AgileLeanSetting.where(:project_id => @project.id).delete_all
  end

  def teardown
    AgileLeanSetting.where(:project_id => @project.id).delete_all
  end

  def test_a_project_without_a_row_uses_the_default_target
    assert_nil AgileLeanSetting.for_project(@project)
    assert_equal AgileLeanSetting::DEFAULT_TARGET, AgileLeanSetting.target_for(@project)
    assert_nil AgileLeanSetting.waste_custom_field_id_for(@project)
  end

  def test_the_stored_target_and_waste_field_are_returned
    AgileLeanSetting.create!(:project_id => @project.id, :flow_efficiency_target => 55,
                             :waste_custom_field_id => 7)

    assert_equal 55, AgileLeanSetting.target_for(@project)
    assert_equal 7, AgileLeanSetting.waste_custom_field_id_for(@project)
  end

  def test_the_target_must_be_between_one_and_one_hundred
    assert_not AgileLeanSetting.new(:project_id => @project.id, :flow_efficiency_target => 0).valid?
    assert_not AgileLeanSetting.new(:project_id => @project.id, :flow_efficiency_target => 101).valid?
    assert AgileLeanSetting.new(:project_id => @project.id, :flow_efficiency_target => 100).valid?
  end

  def test_a_blank_waste_field_is_treated_as_unset
    AgileLeanSetting.create!(:project_id => @project.id, :waste_custom_field_id => 0)

    assert_nil AgileLeanSetting.waste_custom_field_id_for(@project)
  end

  def test_destroying_a_project_removes_its_lean_rows
    project = Project.create!(:name => 'Lean cleanup', :identifier => 'lean-cleanup')
    AgileLeanSetting.create!(:project_id => project.id, :flow_efficiency_target => 50)
    AgileMethodologyProfile.create!(:project_id => project.id, :methodology => 'lean')
    AgileDodItem.create!(:project_id => project.id, :label => 'Reviewed', :position => 1)

    project.destroy!

    assert_equal 0, AgileLeanSetting.where(:project_id => project.id).count
    assert_equal 0, AgileMethodologyProfile.where(:project_id => project.id).count
    assert_equal 0, AgileDodItem.where(:project_id => project.id).count
  end

  def test_for_project_is_nil_without_a_project
    assert_nil AgileLeanSetting.for_project(nil)
  end
end
