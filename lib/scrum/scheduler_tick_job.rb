# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  # Runs the due schedules off the request path.
  class SchedulerTickJob < ActiveJob::Base

    queue_as :default

    def perform
      Scrum::ScheduleRunner.run!
    end

  end
end
