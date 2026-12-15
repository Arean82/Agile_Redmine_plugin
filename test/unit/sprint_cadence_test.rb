# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require File.expand_path('../../test_helper', __FILE__)

# Sprint cadence: with the setting on, closing a sprint opens the next one with the
# following name, starting the next working day and lasting as long as the sprint
# that ended; with it off nothing is created, and a project never gets a second
# open sprint.
class SprintCadenceTest < ActiveSupport::TestCase
  fixtures :projects, :users, :roles, :members, :member_roles,
           :issues, :issue_statuses, :trackers, :projects_trackers,
           :enabled_modules, :enumerations

  def setup
    @project = Project.create!(:name => 'Cadence project', :identifier => 'cadence-project')
    @project.enable_module!(:scrum)
    @project.trackers << Tracker.first unless @project.trackers.include?(Tracker.first)
    @project.reload
    @admin = User.find(1)
    @previous_auto = Setting.plugin_Agile_Redmine_plugin
  end

  def teardown
    Sprint.where(:project_id => @project.id).destroy_all
    @project.destroy
    Setting.plugin_Agile_Redmine_plugin = @previous_auto
  end

  def set_auto(value)
    settings = (Setting.plugin_Agile_Redmine_plugin || {}).merge('auto_create_next_sprint' => value)
    Setting.plugin_Agile_Redmine_plugin = settings
  end

  def make_sprint(name)
    Sprint.create!(:name => name, :project => @project, :user => @admin,
                   :sprint_start_date => Date.new(2026, 3, 2), :sprint_end_date => Date.new(2026, 3, 13),
                   :status => 'open')
  end

  def test_no_successor_when_the_setting_is_off
    set_auto('0')
    sprint = make_sprint('Cadence 1')

    sprint.update!(:status => 'closed')

    assert_nil Sprint.find_by(:project_id => @project.id, :name => 'Cadence 2')
  end

  def test_closing_creates_the_next_sprint
    set_auto('1')
    sprint = make_sprint('Cadence 1')

    sprint.update!(:status => 'closed')

    successor = Sprint.find_by(:project_id => @project.id, :name => 'Cadence 2')
    assert_not_nil successor, 'the successor sprint was not created'
    assert_equal 'open', successor.status
    assert_equal Date.new(2026, 3, 16), successor.sprint_start_date
    assert_equal Date.new(2026, 3, 27), successor.sprint_end_date
    successor.destroy
  end

  def test_no_second_open_sprint_when_one_is_already_open
    set_auto('1')
    make_sprint('Cadence 1')
    make_sprint('Cadence 3')
    sprint = Sprint.find_by(:project_id => @project.id, :name => 'Cadence 1')

    sprint.update!(:status => 'closed')

    open_sprints = Sprint.where(:project_id => @project.id, :status => 'open', :is_product_backlog => false)
    assert_equal ['Cadence 3'], open_sprints.map(&:name)
  end
end
