# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.
require_dependency 'calendars_controller'
module Scrum
  module CalendarsControllerPatch
    def self.included(base)
      base.class_eval do

        around_action :add_sprints, :only => [:show]

        def add_sprints
          yield
          renderer = ApplicationController.renderer
          sprints = []
          query_sprints(sprints, @query, @calendar, true)
          query_sprints(sprints, @query, @calendar, false)
          response.body += renderer.render(:partial => 'scrum_hooks/calendars/sprints',
                                           :locals => {:sprints => sprints})
        end

        private
        def query_sprints(sprints, query, calendar, start)
          date_field = start ? 'sprint_start_date' : 'sprint_end_date'
          query.sprints.where(date_field => calendar.startdt..calendar.enddt,
                              is_product_backlog: false).each do |sprint|
            sprints << {:name => sprint.name,
                        :url => url_for(:controller => :sprints,
                                        :action => :show,
                                        :id => sprint.id,
                                        :only_path => true),
                        :day => sprint.send(date_field).day,
                        :week => sprint.send(date_field).cweek,
                        :start => start}
          end
        end

      end
    end
  end
end

