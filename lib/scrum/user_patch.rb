# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

require_dependency "user"

module Scrum
  module UserPatch
    def self.included(base)
      base.class_eval do

        has_many :sprint_efforts, :dependent => :destroy

        def has_alias?
          return ((!((custom_field_id = Scrum::Setting.doer_reviewer_postit_user_field_id).nil?)) and
                  visible_custom_field_values.collect{|value| value.custom_field.id.to_s}.include?(custom_field_id))
        end

        def alias
          if has_alias? and
              !((custom_field_id = Scrum::Setting.doer_reviewer_postit_user_field_id).nil?) and
              !((custom_value = self.custom_value_for(custom_field_id)).nil?) and
              !((value = custom_value.value).blank?)
            return value
          end
        end

      end
    end
  end
end
