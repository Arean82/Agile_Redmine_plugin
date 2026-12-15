# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

namespace :redmine do
  namespace :plugins do
    namespace :Agile_Redmine_plugin do
      desc 'Send the monthly sprint report to the configured receivers'
      task :monthly_report => :environment do
        plugin_root = File.expand_path('../..', __dir__)
        ['lib/scrum/setting', 'lib/scrum/monthly_report'].each { |file| require File.join(plugin_root, file) }
        sent = Scrum::MonthlyReport.deliver!
        puts "Monthly report sent for #{sent.size} project(s)"
      end

      desc 'Send the sprint due reminders and act on overdue sprints'
      task :sprint_deadlines => :environment do
        result = Scrum::SprintDeadline.run!
        puts "Sprint reminders: #{result[:reminders]}, overdue reported: #{result[:overdue]}, " \
             "overdue closed: #{result[:closed]}"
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
