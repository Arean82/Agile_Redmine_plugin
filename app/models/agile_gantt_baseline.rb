# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class AgileGanttBaseline < ActiveRecord::Base
  belongs_to :project
  belongs_to :created_by, :class_name => 'User'

  validates :project_id, :name, :snapshot_json, :presence => true

  def snapshot
    JSON.parse(snapshot_json)
  rescue JSON::ParserError
    {}
  end
end
