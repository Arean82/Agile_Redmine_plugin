# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

class PendingEffort < ActiveRecord::Base

  belongs_to :issue

  include Redmine::SafeAttributes
  safe_attributes :issue_id, :date, :effort

end
