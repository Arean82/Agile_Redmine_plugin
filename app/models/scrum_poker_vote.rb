# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class ScrumPokerVote < ActiveRecord::Base
  belongs_to :issue
  belongs_to :user

  validates :issue_id, :user_id, :story_points, :presence => true
  validates :user_id, :uniqueness => { :scope => :issue_id }
end
