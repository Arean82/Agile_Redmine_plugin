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

  # Artefacts each methodology turns on. Lean keeps the Kanban board and adds its
  # own flow and waste analytics; XP keeps the Scrum cadence and adds the XP
  # engineering practices (pairing, build status) — it does not turn on the Lean
  # metrics, so selecting XP changes what the project shows. A practice can also
  # be added on top of any preset through `extra_practices`.
  PRACTICES = {
    SCRUM => %w[sprints backlog boards wip_columns flow_metrics releases retrospectives],
    KANBAN => %w[boards wip_columns flow_metrics],
    SCRUMBAN => %w[sprints backlog boards wip_columns flow_metrics releases],
    LEAN => %w[boards wip_columns flow_metrics flow_efficiency wait_times wip_age rework value_stream],
    XP => %w[sprints backlog boards wip_columns flow_metrics releases retrospectives pairing ci_status]
  }.freeze

  ALL_PRACTICES = PRACTICES.values.flatten.uniq.freeze

  validates :methodology, :presence => true, :inclusion => { :in => METHODOLOGIES }
  validate :extra_practices_are_known

  # Extra practices are stored as a comma-separated list, so the model carries no
  # serialisation dependency. Unknown names are dropped on assignment.
  def extra_practices
    read_attribute(:extra_practices).to_s.split(',').map(&:strip).reject(&:empty?)
  end

  def extra_practices=(values)
    list = Array(values).map { |value| value.to_s.strip }.reject(&:empty?).uniq
    list &= ALL_PRACTICES
    write_attribute(:extra_practices, list.join(','))
  end

  def extra_practices_are_known
    unknown = extra_practices.reject { |practice| ALL_PRACTICES.include?(practice) }
    errors.add(:extra_practices, :invalid) if unknown.any?
  end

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
    profile = for_project(project)
    return ALL_PRACTICES if profile.nil?

    profile.practices
  end

  def self.practice?(project, practice)
    practices_for(project).include?(practice.to_s)
  end

  # The preset plus whatever extras were turning on, in the canonical order of
  # ALL_PRACTICES so the matrix and the API always list them the same way.
  def practices
    enabled = PRACTICES.fetch(methodology, ALL_PRACTICES) | extra_practices
    ALL_PRACTICES.select { |practice| enabled.include?(practice) }
  end
end
