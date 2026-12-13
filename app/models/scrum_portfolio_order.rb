# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Manual ordering of projects inside the portfolio board. Kept in the plugin so
# Redmine's own projects table is never altered; a project without a row sorts
# after the ordered ones, by name.
class ScrumPortfolioOrder < ActiveRecord::Base
  belongs_to :project

  validates :project_id, :presence => true, :uniqueness => true

  def self.record!(project, position)
    order = find_or_initialize_by(:project_id => project.id)
    order.position = position.to_i
    order.save!
    order
  end

  # Sorts projects: known positions first (ascending), then the rest by name.
  def self.sort_projects(projects)
    positions = where(:project_id => projects.map(&:id)).pluck(:project_id, :position).to_h
    projects.sort_by do |project|
      position = positions[project.id]
      [position ? 0 : 1, position || 0, project.name.to_s.downcase]
    end
  end
end
