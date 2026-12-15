# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# One retrospective action item: what to improve, who owns it, when it is due and
# when it was done. The improvement loop ends here instead of in a text box.
class AgileRetroAction < ActiveRecord::Base
  belongs_to :sprint
  belongs_to :project
  belongs_to :owner, :class_name => 'User'
  belongs_to :created_by, :class_name => 'User'

  validates :sprint_id, :project_id, :presence => true
  validates :description, :presence => true, :length => { :maximum => 500 }

  scope :sorted, -> { order(:done_on => :asc, :id => :asc) }
  scope :open_items, -> { where(:done_on => nil) }
  scope :done_items, -> { where.not(:done_on => nil) }

  def done?
    done_on.present?
  end

  def self.for_sprint(sprint)
    return [] if sprint.nil?

    where(:sprint_id => sprint.id).sorted.to_a
  end

  def as_json(*)
    {
      :id => id,
      :sprint_id => sprint_id,
      :project_id => project_id,
      :description => description,
      :owner_id => owner_id,
      :owner_name => owner ? owner.name : nil,
      :due_date => due_date,
      :done_on => done_on,
      :done => done?
    }
  end
end
