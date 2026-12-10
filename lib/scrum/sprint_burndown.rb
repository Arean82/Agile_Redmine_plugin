# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

module Scrum
  module SprintBurndown
    # Burndown chart and its JSON endpoint.

    def burndown_index
      if @project.last_sprint
        redirect_to burndown_sprint_path(@project.last_sprint, :type => params[:type])
      else
        render_error l(:error_no_sprints)
      end
    rescue StandardError => _exception
      render_404
    end

    def burndown
      if @sprint.is_product_backlog
        redirect_to(burndown_product_backlog_path(@sprint))
      else
        if @pbi_filter and @pbi_filter[:filter_by_project] == 'without-total'
          @pbi_filter.delete(:filter_by_project)
          without_total = true
        else
          without_total = false
        end
        @only_one = @project.children.visible.empty?
        @x_axis_labels = []
        serie_label = @only_one ? l(:field_pending_effort) : "#{l(:field_pending_effort)} (#{l(:label_all)})"
        all_projects_serie = burndown_for_project(@sprint, @project, serie_label, @pbi_filter, @x_axis_labels)
        @series = []
        @series << all_projects_serie unless without_total
        unless @only_one
          if @pbi_filter.empty? and @subprojects.count > 2
            sub_series = recursive_burndown(@sprint, @project)
            @series += sub_series
          end
          @series.sort! { |serie_1, serie_2|
            closed = ((serie_1[:project].respond_to?('closed?') and serie_1[:project].closed?) ? 1 : 0) -
                     ((serie_2[:project].respond_to?('closed?') and serie_2[:project].closed?) ? 1 : 0)
            if 0 != closed
              closed
            else
              serie_2[:max_value] <=> serie_1[:max_value]
            end
          }
        end
        if params[:type] == 'effort'
          @series = [estimated_effort_serie(@sprint)] + @series
        end
        if @series.count > MAX_SERIES
          @warning = l(:label_limited_to_n_series, :n => MAX_SERIES)
          @series = @series.first(MAX_SERIES)
        end
      end
    end

    def burndown_data
      type = params[:type] || 'effort'  # 'effort' or 'sps' (story points)

      if type == 'sps'
        # Story points burndown
        non_working_days = ::Setting.non_working_week_days.collect { |day| (day == '7') ? 0 : day.to_i }
        end_date = @sprint.sprint_end_date + 1
        data = []
        last_sps = @sprint.completed_sps_at_day(@sprint.sprint_start_date - 1)

        (@sprint.sprint_start_date..end_date).each do |day|
          if (day == end_date) || (!non_working_days.include?(day.wday))
            sps = @sprint.completed_sps_at_day(day)
            data << {
              :date => day,
              :label => "#{I18n.l(day, :format => :scrum_day)} #{day.day}",
              :pending_story_points => last_sps.round(2),
              :completed_story_points_today => (last_sps - sps).round(2),
              :total_completed_story_points => (@sprint.story_points - sps).round(2)
            }
            last_sps = sps
          end
        end

        render :json => {
          :sprint => {
            :id => @sprint.id,
            :name => @sprint.name,
            :start_date => @sprint.sprint_start_date,
            :end_date => @sprint.sprint_end_date
          },
          :type => 'story_points',
          :total_story_points => @sprint.story_points.round(2),
          :burndown_data => data
        }
      else
        # Effort burndown (hours)
        series = @sprint.pending_effort_series
        data = []
        series[:points].each_with_index do |point, index|
          end_of_day = series[:points][index + 1] ? series[:points][index + 1][:pending_effort] : series[:final_effort]
          data << {
            :date => point[:date],
            :label => "#{I18n.l(point[:date], :format => :scrum_day)} #{point[:date].day}",
            :pending_effort => point[:pending_effort].round(2),
            :effort_completed_today => (point[:pending_effort] - end_of_day).round(2)
          }
        end

        # Calculate ideal line
        total_effort = data.first ? data.first[:pending_effort] : 0
        days_count = data.count
        ideal_per_day = days_count > 0 ? total_effort / days_count : 0

        data.each_with_index do |point, index|
          point[:ideal_effort] = (total_effort - (ideal_per_day * index)).round(2)
        end

        render :json => {
          :sprint => {
            :id => @sprint.id,
            :name => @sprint.name,
            :start_date => @sprint.sprint_start_date,
            :end_date => @sprint.sprint_end_date
          },
          :type => 'effort',
          :total_estimated_effort => total_effort.round(2),
          :burndown_data => data
        }
      end
    rescue => _exception
      render_404
    end

    private

    def find_subprojects
      if @project and @sprint
        @subprojects = [[l(:label_all), calculate_path(@sprint)]]
        @subprojects << [l(:label_all_but_total), calculate_path(@sprint, 'without-total')] if action_name == 'burndown'
        @subprojects += find_recursive_subprojects(@project, @sprint)
      end
    end

    def find_recursive_subprojects(project, sprint, tabs = '')
      options = [[tabs + project.name, calculate_path(sprint, project)]]
      project.children.visible.to_a.each do |child|
        options += find_recursive_subprojects(child, sprint, tabs + '» ')
      end
      return options
    end

    def filter_by_project
      @pbi_filter = {}
      unless params[:filter_by_project].blank?
        @pbi_filter = {:filter_by_project => params[:filter_by_project]}
      end
    end

    def calculate_path(sprint, project = nil)
      options = {}
      path_method = :burndown_sprint_path
      if ['burndown'].include?(action_name)
        options[:type] = params[:type] unless params[:type].blank?
      end
      if project.nil?
        project_id = nil
      elsif project == 'without-total'
        options[:filter_by_project] = 'without-total'
        project_id = 'without-total'
      else
        options[:filter_by_project] = project.id
        project_id = project.id.to_s
      end
      result = send(path_method, sprint, options)
      if (project.nil? and params[:filter_by_project].blank?) or
         (project_id == params[:filter_by_project])
        @selected_subproject = result
      end
      return result
    end

    def burndown_for_project(sprint, project, label, pbi_filter = {}, x_axis_labels = nil)
      serie = {:data => [],
               :label => label,
               :project => pbi_filter.include?(:filter_by_project) ?
                           Project.find(pbi_filter[:filter_by_project]) :
                           project,
               :max_value => 0.0}

      if params[:type] == 'sps'
        last_sps = sprint.completed_sps_at_day(sprint.sprint_start_date - 1, pbi_filter)
        last_day = nil
        last_label = l(:label_begin) if Scrum::Setting.sprint_burndown_day_zero?
        sprint.completed_sps_by_day(pbi_filter).each do |date, sps|
          date_label = "#{I18n.l(date, :format => :scrum_day)} #{date.day}"
          last_label = date_label unless Scrum::Setting.sprint_burndown_day_zero?
          x_axis_labels << last_label unless x_axis_labels.nil?
          serie[:max_value] = last_sps if last_sps and last_sps > serie[:max_value]
          serie[:data] << {:day => date,
                           :pending_sps => last_sps,
                           :pending_sps_tooltip => l(:label_pending_sps_tooltip,
                                                     :date => last_label,
                                                     :sps => last_sps)}
          last_sps = sps
          last_day = date.day
          last_label = date_label if Scrum::Setting.sprint_burndown_day_zero?
        end
        if serie[:data].any?
          unless x_axis_labels.nil?
            if Scrum::Setting.sprint_burndown_day_zero?
              x_axis_labels << last_label
            else
              x_axis_labels[x_axis_labels.length - 1] = l(:label_end)
            end
          end
          serie[:max_value] = last_sps if last_sps and last_sps > serie[:max_value]
          serie[:data].last[:pending_sps_tooltip] = l(:label_pending_sps_tooltip,
                                                      :date => last_label,
                                                      :sps => last_sps)
        end
        @type = :sps
      else
        series = sprint.pending_effort_series(pbi_filter)
        last_day = nil
        last_label = l(:label_begin) if Scrum::Setting.sprint_burndown_day_zero?
        series[:points].each do |point|
          date_label = "#{I18n.l(point[:date], :format => :scrum_day)} #{point[:date].day}"
          last_label = date_label unless Scrum::Setting.sprint_burndown_day_zero?
          x_axis_labels << last_label unless x_axis_labels.nil?
          serie[:max_value] = point[:pending_effort] if point[:pending_effort] and point[:pending_effort] > serie[:max_value]
          serie[:data] << {:day => point[:date],
                           :effort => point[:pending_effort],
                           :tooltip => l(:label_pending_effort_tooltip,
                                         :date => last_label,
                                         :hours => point[:pending_effort])}
          last_day = point[:date].day
          last_label = date_label if Scrum::Setting.sprint_burndown_day_zero?
        end
        last_label = l(:label_end) unless Scrum::Setting.sprint_burndown_day_zero?
        x_axis_labels << last_label unless x_axis_labels.nil?
        serie[:max_value] = series[:final_effort] if series[:final_effort] and series[:final_effort] > serie[:max_value]
        serie[:data] << {:day => last_day,
                         :effort => series[:final_effort],
                         :tooltip => l(:label_pending_effort_tooltip,
                                       :date => last_label,
                                       :hours => series[:final_effort])}
        @type = :effort
      end
      return serie
    end

    def estimated_effort_serie(sprint)
      serie = {:data => [],
               :label => l(:label_estimated_effort)}
      last_day = nil
      last_label = l(:label_begin) if Scrum::Setting.sprint_burndown_day_zero
      sprint.estimated_effort_series.each do |point|
        date_label = "#{I18n.l(point[:date], :format => :scrum_day)} #{point[:date].day}"
        last_label = date_label unless Scrum::Setting.sprint_burndown_day_zero
        serie[:data] << {:day => point[:date],
                         :effort => point[:effort],
                         :tooltip => l(:label_estimated_effort_tooltip,
                                       :date => last_label,
                                       :hours => point[:effort])}
        last_day = point[:date].day
        last_label = date_label if Scrum::Setting.sprint_burndown_day_zero
      end
      last_label = l(:label_end) unless Scrum::Setting.sprint_burndown_day_zero
      serie[:data] << {:day => last_day,
                       :effort => 0,
                       :tooltip => l(:label_estimated_effort_tooltip,
                                     :date => last_label,
                                     :hours => 0)}
      return serie
    end

    def recursive_burndown(sprint, project)
      serie_name = "#{l(:field_pending_effort)} (#{project.name})"
      series = [burndown_for_project(@sprint, @project, serie_name,
                                     {:filter_by_project => project.id})]
      project.children.visible.to_a.each do |child|
        series += recursive_burndown(sprint, child)
      end
      return series
    end

  end
end
