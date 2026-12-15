# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Per-project Lean settings. A project without a row uses the defaults, so the
# Lean pages work before anyone configures them.
class AgileLeanSetting < ActiveRecord::Base
  belongs_to :project

  DEFAULT_TARGET = 40

  validates :project_id, :presence => true
  validates :flow_efficiency_target, :numericality => { :only_integer => true,
                                                        :greater_than => 0,
                                                        :less_than_or_equal_to => 100 },
            :allow_nil => true

  def self.for_project(project)
    return nil if project.nil? || project.id.nil?

    where(:project_id => project.id).first
  end

  def self.target_for(project)
    setting = for_project(project)
    setting && setting.flow_efficiency_target.to_i.positive? ? setting.flow_efficiency_target : DEFAULT_TARGET
  end

  def self.waste_custom_field_id_for(project)
    setting = for_project(project)
    setting && setting.waste_custom_field_id.to_i.positive? ? setting.waste_custom_field_id : nil
  end
end
