# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  # Runs the due schedules off the request path.
  class SchedulerTickJob < ActiveJob::Base

    queue_as :default

    def perform
      Scrum::ScheduleRunner.run!
      Scrum::SprintDeadline.run!
    end

  end
end
