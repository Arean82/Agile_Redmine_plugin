# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # WIP limit accounting shared by the sprint board and the Kanban board so both
  # boards answer a move the same way. The policy decides whether an exceeded limit
  # only warns (the historical behaviour) or refuses the move.
  class WipGuard

    def self.exceeded?(scope, status_id, issue = nil)
      limit = Scrum::Setting.wip_limit_for(status_id)
      return false if limit.nil?

      counted = scope.where(:status_id => status_id).includes(:custom_values)
      counted = counted.where.not(:id => issue.id) unless issue.nil?
      counted.to_a.count { |row| row.scrum_counts_towards_wip? } >= limit
    end

    def self.blocked?(scope, status_id, issue = nil)
      Scrum::Setting.wip_limit_blocks? && exceeded?(scope, status_id, issue)
    end

    def self.limit_message(status_id)
      limit = Scrum::Setting.wip_limit_for(status_id)
      status = IssueStatus.find_by(:id => status_id)
      I18n.t(:error_wip_limit_blocked,
             :status => status ? status.name : status_id.to_s,
             :limit => limit)
    end

  end
end
