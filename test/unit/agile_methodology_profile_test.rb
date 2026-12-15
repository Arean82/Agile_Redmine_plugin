# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# The methodology profile only decides which artefacts the plugin shows. A project
# without a profile keeps every practice, so an existing installation never loses
# a screen when the feature is not configured.
class AgileMethodologyProfileTest < ActiveSupport::TestCase

  fixtures :projects

  def setup
    @project = Project.find(1)
  end

  def profile!(methodology)
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => methodology)
    @project.reload
  end

  def test_without_a_profile_every_practice_is_enabled
    assert_nil AgileMethodologyProfile.methodology_for(@project)
    assert_equal AgileMethodologyProfile::ALL_PRACTICES.sort,
                 AgileMethodologyProfile.practices_for(@project).sort
    assert AgileMethodologyProfile.practice?(@project, :sprints)
    assert AgileMethodologyProfile.practice?(@project, :boards)
    assert AgileMethodologyProfile.practice?(@project, :pairing)
  end

  def test_kanban_hides_sprints_and_backlog
    profile!('kanban')

    assert_equal 'kanban', AgileMethodologyProfile.methodology_for(@project)
    assert AgileMethodologyProfile.practice?(@project, :boards)
    assert AgileMethodologyProfile.practice?(@project, :wip_columns)
    assert_not AgileMethodologyProfile.practice?(@project, :sprints)
    assert_not AgileMethodologyProfile.practice?(@project, :backlog)
    assert_not AgileMethodologyProfile.practice?(@project, :pairing)
  end

  def test_scrum_keeps_every_artefact_except_the_xp_practices
    profile!('scrum')

    assert AgileMethodologyProfile.practice?(@project, :sprints)
    assert AgileMethodologyProfile.practice?(@project, :backlog)
    assert AgileMethodologyProfile.practice?(@project, :boards)
    assert_not AgileMethodologyProfile.practice?(@project, :pairing)
    assert_not AgileMethodologyProfile.practice?(@project, :ci_status)
  end

  def test_xp_adds_the_xp_practices
    profile!('xp')

    assert AgileMethodologyProfile.practice?(@project, :sprints)
    assert AgileMethodologyProfile.practice?(@project, :pairing)
    assert AgileMethodologyProfile.practice?(@project, :ci_status)
  end

  def test_xp_is_not_identical_to_no_profile
    profile!('xp')

    assert_not_equal AgileMethodologyProfile::ALL_PRACTICES.sort,
                     AgileMethodologyProfile.practices_for(@project).sort
    # The Lean analytics are not part of XP; a project that wants them adds them
    # as extra practices or picks Lean.
    %i[flow_efficiency wait_times wip_age rework value_stream].each do |practice|
      assert_not AgileMethodologyProfile.practice?(@project, practice), "xp should not enable #{practice}"
    end
  end

  def test_xp_can_take_the_lean_practices_as_extras
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'xp',
                                    :extra_practices => %w[flow_efficiency value_stream])
    @project.reload

    assert AgileMethodologyProfile.practice?(@project, :flow_efficiency)
    assert AgileMethodologyProfile.practice?(@project, :value_stream)
    assert_not AgileMethodologyProfile.practice?(@project, :rework)
  end

  def test_unknown_methodology_is_rejected
    profile = AgileMethodologyProfile.new(:project_id => @project.id, :methodology => 'waterfall')

    assert_not profile.valid?
  end

  def test_lean_keeps_the_board_and_adds_its_own_practices
    profile!('lean')

    %w[boards wip_columns flow_metrics flow_efficiency wait_times wip_age rework value_stream].each do |practice|
      assert AgileMethodologyProfile.practice?(@project, practice), "lean should enable #{practice}"
    end
    assert_not AgileMethodologyProfile.practice?(@project, :sprints)
    assert_not AgileMethodologyProfile.practice?(@project, :backlog)
    assert_not AgileMethodologyProfile.practice?(@project, :pairing)
  end

  def test_lean_and_kanban_are_no_longer_the_same_set
    profile!('kanban')
    kanban = AgileMethodologyProfile.practices_for(@project)
    profile!('lean')
    lean = AgileMethodologyProfile.practices_for(@project)

    assert_not_equal kanban, lean
    assert_empty kanban - lean, 'lean must keep every Kanban practice'
    assert_equal %w[flow_efficiency rework value_stream wait_times wip_age], (lean - kanban).sort
  end

  def test_extra_practices_are_added_to_the_preset
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    profile = AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'scrumban',
                                              :extra_practices => %w[pairing ci_status nope])
    @project.reload

    assert AgileMethodologyProfile.practice?(@project, :sprints)
    assert AgileMethodologyProfile.practice?(@project, :pairing)
    assert AgileMethodologyProfile.practice?(@project, :ci_status)
    assert_equal %w[pairing ci_status], profile.reload.extra_practices,
                 'unknown practice names are dropped on assignment'
  end

  def test_clearing_the_extra_practices_returns_to_the_preset
    AgileMethodologyProfile.where(:project_id => @project.id).delete_all
    profile = AgileMethodologyProfile.create!(:project_id => @project.id, :methodology => 'kanban',
                                              :extra_practices => %w[pairing])
    @project.reload
    assert AgileMethodologyProfile.practice?(@project, :pairing)

    profile.update!(:extra_practices => [])
    @project.reload

    assert_not AgileMethodologyProfile.practice?(@project, :pairing)
  end

  def test_practice_is_scoped_per_project
    profile!('kanban')
    other = Project.find(2)
    AgileMethodologyProfile.where(:project_id => other.id).delete_all

    assert_not AgileMethodologyProfile.practice?(@project, :sprints)
    assert AgileMethodologyProfile.practice?(other, :sprints)
  end
end
