# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

namespace :redmine do
  namespace :plugins do
    namespace :scrum do
      desc 'Send the monthly sprint report to the configured receivers'
      task :monthly_report => :environment do
        required = ['lib/scrum/setting', 'lib/scrum/monthly_report']
        required.each { |file| require File.join(Rails.root, 'plugins', 'scrum', file) }
        sent = Scrum::MonthlyReport.deliver!
        puts "Monthly report sent for #{sent.size} project(s)"
      end

      desc 'Run the due report schedules (call this from your OS scheduler)'
      task :run_schedules => :environment do
        result = Scrum::SidekiqTicker.tick_once
        if result.nil?
          puts 'Another process holds the scheduler lease; nothing to do.'
        else
          puts "Schedules due: #{result[:due]}, claimed: #{result[:claimed]}, " \
               "deliveries queued: #{result[:enqueued]} (#{result[:status]})"
        end
      end
    end
  end
end
