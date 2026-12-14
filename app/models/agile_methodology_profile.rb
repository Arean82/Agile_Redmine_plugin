# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Which methodology a project runs, and therefore which artefacts the plugin
# shows. A project without a profile keeps every artefact enabled, so adding the
# profile never changes an existing installation.
class AgileMethodologyProfile < ActiveRecord::Base
  belongs_to :project

  SCRUM = 'scrum'.freeze
  KANBAN = 'kanban'.freeze
  SCRUMBAN = 'scrumban'.freeze
  LEAN = 'lean'.freeze
  XP = 'xp'.freeze

  METHODOLOGIES = [SCRUM, KANBAN, SCRUMBAN, LEAN, XP].freeze

  # Artefacts each methodology turns on. `pairing` and `ci_status` belong to XP
  # and are reserved for the XP phase; a practice with no UI yet is harmless.
  PRACTICES = {
    SCRUM => %w[sprints backlog boards wip_columns flow_metrics releases retrospectives],
    KANBAN => %w[boards wip_columns flow_metrics],
    SCRUMBAN => %w[sprints backlog boards wip_columns flow_metrics releases],
    LEAN => %w[boards wip_columns flow_metrics],
    XP => %w[sprints backlog boards wip_columns flow_metrics releases retrospectives pairing ci_status]
  }.freeze

  ALL_PRACTICES = PRACTICES.values.flatten.uniq.freeze

  validates :methodology, :presence => true, :inclusion => { :in => METHODOLOGIES }

  def self.for_project(project)
    return nil if project.nil? || project.id.nil?

    where(:project_id => project.id).first
  end

  def self.methodology_for(project)
    profile = for_project(project)
    profile && profile.methodology
  end

  # No profile means "no restriction": every artefact stays available, which is
  # exactly the behaviour before methodology profiles existed.
  def self.practices_for(project)
    methodology = methodology_for(project)
    return ALL_PRACTICES if methodology.nil?

    PRACTICES.fetch(methodology, ALL_PRACTICES)
  end

  def self.practice?(project, practice)
    practices_for(project).include?(practice.to_s)
  end

  def practices
    PRACTICES.fetch(methodology, ALL_PRACTICES)
  end
end
