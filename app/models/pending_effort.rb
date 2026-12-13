# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class PendingEffort < ActiveRecord::Base

  belongs_to :issue

  include Redmine::SafeAttributes
  safe_attributes :issue_id, :date, :effort

end
