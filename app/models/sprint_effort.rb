# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class SprintEffort < ActiveRecord::Base

  belongs_to :user
  belongs_to :sprint

end
