# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Definition of Ready: a PBI may only enter a sprint once every required readiness
  # line of its project is ticked. A project without lines is always ready.
  module Readiness

    def self.unmet(issue)
      items = AgileDorItem.required_items.where(:project_id => issue.project_id).sorted.to_a
      return [] if items.empty?

      ticked = AgileDorCheck.checked_item_ids(issue.id)
      items.reject { |item| ticked.include?(item.id) }
    end

    def self.ready?(issue)
      unmet(issue).empty?
    end

    def self.message(issue)
      I18n.t(:error_dor_not_ready, :items => unmet(issue).map(&:label).join(', '))
    end

  end
end
