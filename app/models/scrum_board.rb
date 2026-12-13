# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# A named Kanban board inside a project. A project can run several boards at
# once — one per team, per service or per stage — each with its own columns,
# WIP limits and policies.
class ScrumBoard < ActiveRecord::Base
  belongs_to :project
  has_many :columns, -> { order(:position, :id) }, :class_name => 'ScrumBoardColumn',
                                                   :foreign_key => :scrum_board_id,
                                                   :dependent => :delete_all

  validates :name, :presence => true, :length => { :maximum => 100 }
  validates :name, :uniqueness => { :scope => :project_id }

  scope :sorted, -> { order(:position, :id) }

  # Statuses in the order they should appear. A board with no columns yet falls
  # back to every task status so a new board is usable immediately.
  def ordered_columns
    return columns.to_a if columns.any?

    IssueStatus.task_statuses.each_with_index.map do |status, index|
      ScrumBoardColumn.new(:scrum_board_id => id, :status_id => status.id, :position => index)
    end
  end
end
