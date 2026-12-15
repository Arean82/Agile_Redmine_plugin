# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# One line of a project's Definition of Ready. A PBI may not enter a sprint while a
# required line is unticked.
class AgileDorItem < ActiveRecord::Base
  belongs_to :project
  has_many :checks, :class_name => 'AgileDorCheck', :dependent => :delete_all

  validates :label, :presence => true, :length => { :maximum => 200 }
  validates :project_id, :presence => true

  scope :sorted, -> { order(:position, :id) }
  scope :required_items, -> { where(:required => true) }

  def self.for_project(project)
    return [] if project.nil?

    where(:project_id => project.id).sorted.to_a
  end
end
