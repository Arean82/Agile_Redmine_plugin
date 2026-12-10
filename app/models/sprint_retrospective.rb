# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class SprintRetrospective < ActiveRecord::Base

  FIELDS = %w(went_well didnt_go_well action_items).freeze

  belongs_to :sprint

  validates_presence_of :sprint_id
  validates_uniqueness_of :sprint_id

  def self.for_sprint(sprint_id)
    find_by(:sprint_id => sprint_id)
  end

  # Creates or updates the single retrospective row for a sprint.
  def self.record!(sprint_id, attributes, user)
    retrospective = for_sprint(sprint_id) || new(:sprint_id => sprint_id)
    FIELDS.each { |field| retrospective.send("#{field}=", attributes[field].to_s) }
    retrospective.updated_by = user.name
    retrospective.updated_on = Time.now
    retrospective.save!
    retrospective
  end

  def to_h
    {'went_well' => went_well,
     'didnt_go_well' => didnt_go_well,
     'action_items' => action_items,
     'updated_by' => updated_by,
     'updated_at' => updated_on && updated_on.strftime('%Y-%m-%d %H:%M')}
  end

end
