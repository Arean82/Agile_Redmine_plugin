# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  module SprintEffortPlanning
    # Day-by-day team capacity entry.

    def edit_effort
    end

    def update_effort
      params[:user].each_pair do |user_id, days|
        user_id = user_id.to_i
        days.each_pair do |day, effort|
          day = day.to_i
          date = @sprint.sprint_start_date + day.to_i
          sprint_effort = SprintEffort.where(:sprint_id => @sprint.id,
                                             :user_id => user_id,
                                             :date => date).first
          if sprint_effort.nil?
            unless effort.blank?
              sprint_effort = SprintEffort.new(:sprint_id => @sprint.id,
                                               :user_id => user_id,
                                               :date => @sprint.sprint_start_date + day,
                                               :effort => effort)
            end
          elsif effort.blank?
            sprint_effort.destroy
            sprint_effort = nil
          else
            sprint_effort.effort = effort
          end
          sprint_effort.save! unless sprint_effort.nil?
        end
      end
      flash[:notice] = l(:notice_successful_update)
      redirect_back_or_default settings_project_path(@project, :tab => 'sprints')
    end
  end
end
