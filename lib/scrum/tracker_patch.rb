# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require_dependency "tracker"

module Scrum
  module TrackerPatch
    def self.included(base)
      base.class_eval do

        def self.pbi_trackers_ids
          Scrum::Setting.pbi_tracker_ids
        end

        def self.pbi_trackers(project = nil)
          trackers_ids = pbi_trackers_ids
          trackers_ids &= project.trackers.collect{ |tracker| tracker.id } if project
          Tracker.where(:id => trackers_ids).sort
        end

        def is_pbi?
          Scrum::Setting.pbi_tracker_ids.include?(id)
        end

        def self.task_trackers_ids
          Scrum::Setting.task_tracker_ids
        end

        def self.task_trackers(project = nil)
          if project
            project.trackers.where(:id => task_trackers_ids)
          else
            Tracker.where(:id => task_trackers_ids)
          end
        end

        def is_task?
          Scrum::Setting.task_tracker_ids.include?(id)
        end

        def post_it_css_class
          Scrum::Setting.tracker_id_color(id)
        end

        def field?(field)
          Scrum::Setting.tracker_field?(self.id, field)
        end

        def custom_field?(custom_field)
          Scrum::Setting.tracker_field?(self.id, custom_field.id, Scrum::Setting::TrackerFields::CUSTOM_FIELDS) or custom_field.is_required
        end

      end
    end
  end
end
