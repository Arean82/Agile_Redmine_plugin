# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class ScrumBlockerAlert < ActiveRecord::Base
  belongs_to :issue

  validates :issue_id, :alerted_on, :presence => true
  validates :issue_id, :uniqueness => { :scope => :alerted_on }
end
