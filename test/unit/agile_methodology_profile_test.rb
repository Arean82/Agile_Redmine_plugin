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

  def test_unknown_methodology_is_rejected
    profile = AgileMethodologyProfile.new(:project_id => @project.id, :methodology => 'waterfall')

    assert_not profile.valid?
  end

  def test_practice_is_scoped_per_project
    profile!('kanban')
    other = Project.find(2)
    AgileMethodologyProfile.where(:project_id => other.id).delete_all

    assert_not AgileMethodologyProfile.practice?(@project, :sprints)
    assert AgileMethodologyProfile.practice?(other, :sprints)
  end
end
