# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# One column of a board: an issue status, optionally with its own WIP limit and
# policy text. The limit falls back to the plugin-wide setting when unset.
class ScrumBoardColumn < ActiveRecord::Base
  belongs_to :scrum_board
  belongs_to :status, :class_name => 'IssueStatus', :foreign_key => :status_id

  validates :status_id, :presence => true
  validates :status_id, :uniqueness => { :scope => :scrum_board_id }
  validates :wip_limit, :numericality => { :only_integer => true, :greater_than => 0 }, :allow_nil => true

  def wip_limit_or_default
    wip_limit && wip_limit.positive? ? wip_limit : Scrum::Setting.wip_limit_for(status_id)
  end

  # The column policy, falling back to the plugin-wide per-status policy.
  def policy_or_default
    policy.presence || Scrum::Setting.column_policy_for(status_id)
  end
end
