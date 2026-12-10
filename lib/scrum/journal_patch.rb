# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require_dependency "journal"

module Scrum
  module JournalPatch
    def self.included(base)
      base.class_eval do

      private

      alias_method :add_attribute_detail_without_scrum, :add_attribute_detail
        def add_attribute_detail(attribute, old_value, value)
          if Scrum::Setting.create_journal_on_pbi_position_change or (attribute != 'position')
            add_attribute_detail_without_scrum(attribute, old_value, value)
          end
        end

      end
    end
  end
end
