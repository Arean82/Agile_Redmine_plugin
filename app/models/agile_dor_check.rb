# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# A ticked Definition of Ready line on one issue, with who ticked it and when.
class AgileDorCheck < ActiveRecord::Base
  belongs_to :issue
  belongs_to :item, :class_name => 'AgileDorItem', :foreign_key => :agile_dor_item_id
  belongs_to :checked_by, :class_name => 'User', :foreign_key => :checked_by_id

  validates :issue_id, :presence => true
  validates :agile_dor_item_id, :presence => true,
                                :uniqueness => { :scope => :issue_id }

  def self.checked_item_ids(issue_id)
    where(:issue_id => issue_id).pluck(:agile_dor_item_id)
  end
end
