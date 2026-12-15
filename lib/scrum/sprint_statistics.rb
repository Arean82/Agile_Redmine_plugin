# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

module Scrum
  module SprintStatistics
    # Sprint statistics and the per-member stats endpoint.

    def stats_index
      if @project.last_sprint
        redirect_to stats_sprint_path(@project.last_sprint)
      else
        render_error l(:error_no_sprints)
      end
    rescue => _exception
      render_404
    end

    def stats
      @days = []
      @members_efforts = {}
      @estimated_efforts_totals = {:days => {}, :total => 0.0}
      @done_efforts_totals = {:days => {}, :total => 0.0}
      ((@sprint.sprint_start_date)..(@sprint.sprint_end_date)).each do |date|
        if @sprint.efforts.where(['date = ?', date]).count > 0
          @days << {:date => date, :label => "#{I18n.l(date, :format => :scrum_day)} #{date.day}"}
          if User.current.allowed_to?(:view_sprint_stats_by_member, @project)
            estimated_effort_conditions = ['date = ?', date]
            done_effort_conditions = ['spent_on = ?', date]
          else
            estimated_effort_conditions = ['date = ? AND user_id = ?', date, User.current.id]
            done_effort_conditions = ['spent_on = ? AND user_id = ?', date, User.current.id]
          end
          @sprint.efforts.where(estimated_effort_conditions).each do |sprint_effort|
            if sprint_effort.effort
              init_members_efforts(@members_efforts, sprint_effort.user)
              member_estimated_efforts_days = init_member_efforts_days(@members_efforts,
                                                                       @sprint,
                                                                       sprint_effort.user,
                                                                       date,
                                                                       true)
              member_estimated_efforts_days[date] += sprint_effort.effort
              @members_efforts[sprint_effort.user.id][:estimated_efforts][:total] += sprint_effort.effort
              @estimated_efforts_totals[:days][date] = 0.0 unless @estimated_efforts_totals[:days].include?(date)
              @estimated_efforts_totals[:days][date] += sprint_effort.effort
              @estimated_efforts_totals[:total] += sprint_effort.effort
            end
          end
          project_efforts_for_stats(@project, @sprint, date, done_effort_conditions, @members_efforts, @done_efforts_totals)
        end
      end
      @members_efforts = @members_efforts.values.sort{|a, b| a[:member] <=> b[:member]}

      @sps_by_pbi_category, @sps_by_pbi_category_total = @sprint.sps_by_pbi_category

      @sps_by_pbi_type, @sps_by_pbi_type_total = @sprint.sps_by_pbi_type

      @sps_by_pbi_creation_date, @sps_by_pbi_creation_date_total = @sprint.sps_by_pbi_creation_date

      @effort_by_activity, @effort_by_activity_total = @sprint.time_entries_by_activity

      if User.current.allowed_to?(:view_sprint_stats_by_member, @project)
        @efforts_by_member_and_activity = @sprint.efforts_by_member_and_activity
        @efforts_by_member_and_activity_chart = {:id => 'stats_efforts_by_member_and_activity', :height => 400}
      end

      @chart_units = Scrum::ChartOptions.units(params[:unit])
      span = @sprint.sprint_start_date && @sprint.sprint_end_date ?
             (@sprint.sprint_end_date - @sprint.sprint_start_date).to_i + 1 : 0
      @chart_interval = Scrum::ChartOptions.interval(params[:interval], span)
      @cycle_status_ids = Array(params[:cycle_status_ids]).map(&:to_i).reject(&:zero?)

      @cycle_time_stats = @sprint.cycle_time_stats
      @burnup_by_day = @sprint.burnup_by_day
      @throughput_by_day = @sprint.throughput_by_day
      @cycle_time_series = @sprint.cycle_time_series
      @cycle_time_band = Scrum::Trend.band(@cycle_time_series[:items].map { |i| i[:cycle_days] }, 5)
      @flow_efficiency = @sprint.flow_efficiency
      @status_counts_by_day = @sprint.status_counts_by_day
      @issues_burndown_by_day = @sprint.issues_burndown_by_day
      @created_closed_by_day = @sprint.created_closed_by_day
      @tracker_counts_by_day = @sprint.tracker_counts_by_day
      @velocity_rows = Sprint.velocity_rows(@project, 6)
      @scope_burndown = Scrum::ScopeBurndown.for_project(@project, 8)
      @created_trend = Scrum::Trend.bucketed(@created_closed_by_day.map { |d| { :date => d[:date], :value => d[:created] } }, @chart_interval)
      @closed_trend = Scrum::Trend.bucketed(@created_closed_by_day.map { |d| { :date => d[:date], :value => d[:closed] } }, @chart_interval)

      respond_to do |format|
        format.html
        format.csv { send_data sprint_stats_csv, :type => 'text/csv; header=present',
                                                :filename => "sprint-stats-#{@sprint.id}.csv" }
        format.pdf { send_data sprint_stats_pdf, :type => 'application/pdf',
                                                :filename => "sprint-stats-#{@sprint.id}.pdf",
                                                :disposition => 'inline' }
        format.api {
          render :json => {
            :sprint => { :id => @sprint.id, :name => @sprint.name,
                         :start_date => @sprint.sprint_start_date,
                         :end_date => @sprint.sprint_end_date },
            :story_points => @sprint.story_points.to_f,
            :closed_story_points => @sprint.closed_story_points.to_f,
            :total_time => @sprint.total_time.to_f,
            :committed_hours => @sprint.committed_hours.to_f,
            :capacity => @sprint.capacity_summary,
            :cycle_time => @cycle_time_stats,
            :days => @days.map { |day| { :date => day[:date], :label => day[:label] } },
            :members_efforts => @members_efforts.as_json,
            :estimated_efforts_totals => @estimated_efforts_totals.as_json,
            :done_efforts_totals => @done_efforts_totals.as_json,
            :sps_by_pbi_category => @sps_by_pbi_category.as_json,
            :sps_by_pbi_category_total => @sps_by_pbi_category_total.to_f,
            :sps_by_pbi_type => @sps_by_pbi_type.as_json,
            :sps_by_pbi_type_total => @sps_by_pbi_type_total.to_f,
            :effort_by_activity => @effort_by_activity.as_json,
            :effort_by_activity_total => @effort_by_activity_total.to_f,
            :burnup_by_day => @burnup_by_day.as_json,
            :throughput_by_day => @throughput_by_day.as_json,
            :cycle_time_series => @cycle_time_series.as_json,
            :flow_efficiency => @flow_efficiency.as_json,
            :status_counts_by_day => @status_counts_by_day.as_json,
            :issues_burndown_by_day => @issues_burndown_by_day.as_json,
            :created_closed_by_day => @created_closed_by_day.as_json,
            :tracker_counts_by_day => @tracker_counts_by_day.as_json,
            :velocity => @velocity_rows.as_json,
            :scope_burndown => @scope_burndown.as_json
          }
        }
      end
    end

    def user_stats
      user_id = params[:user_id]
      @user = User.find(user_id)

      # Check if user is a member of the project
      unless @project.members.exists?(:user_id => @user.id)
        render :json => { :error => "User is not a member of this project" }, :status => 403
        return
      end

      # Get all tasks in this sprint assigned to this user
      tasks = @sprint.tasks(:assigned_to_id => @user.id)

      # Calculate statistics
      total_pending_effort = 0.0
      total_spent_hours = 0.0
      completed_tasks = 0
      total_tasks = tasks.count

      tasks.each do |task|
        # Pending effort
        if task.pending_effort
          total_pending_effort += task.pending_effort
        elsif task.estimated_hours
          total_pending_effort += task.estimated_hours
        end

        # Spent hours
        total_spent_hours += task.spent_hours if task.spent_hours

        # Completed tasks (closed status)
        completed_tasks += 1 if task.closed?
      end

      # Get efforts from sprint_efforts table (daily planned effort)
      sprint_efforts = @sprint.efforts.where(:user_id => @user.id)
      total_planned_effort = sprint_efforts.sum(:effort).to_f

      # Get time entries for this user in this sprint
      time_entries = TimeEntry.where(
        :user_id => @user.id,
        :spent_on => @sprint.sprint_start_date..@sprint.sprint_end_date
      ).joins(:issue).where(:issues => { :sprint_id => @sprint.id })

      actual_effort_by_day = {}
      time_entries.group_by(&:spent_on).each do |date, entries|
        actual_effort_by_day[date] = entries.sum(&:hours).to_f
      end

      render :json => {
        :user => {
          :id => @user.id,
          :name => @user.name,
          :login => @user.login
        },
        :sprint => {
          :id => @sprint.id,
          :name => @sprint.name,
          :start_date => @sprint.sprint_start_date,
          :end_date => @sprint.sprint_end_date
        },
        :statistics => {
          :total_tasks => total_tasks,
          :completed_tasks => completed_tasks,
          :completion_percentage => total_tasks > 0 ? (completed_tasks * 100.0 / total_tasks).round(2) : 0,
          :total_pending_effort => total_pending_effort.round(2),
          :total_spent_hours => total_spent_hours.round(2),
          :total_planned_effort => total_planned_effort.round(2),
          :remaining_effort => (total_pending_effort - total_spent_hours).round(2),
          :actual_effort_by_day => actual_effort_by_day.map { |date, hours| { :date => date, :hours => hours.round(2) } }
        },
        :tasks => tasks.map do |task|
          {
            :id => task.id,
            :subject => task.subject,
            :status => task.status.name,
            :status_id => task.status_id,
            :closed => task.closed?,
            :estimated_hours => task.estimated_hours,
            :spent_hours => task.spent_hours,
            :pending_effort => task.pending_effort,
            :parent_pbi_id => task.parent_id,
            :parent_pbi_subject => task.parent ? task.parent.subject : nil
          }
        end
      }
    rescue ActiveRecord::RecordNotFound
      render :json => { :error => "User not found" }, :status => 404
    rescue => _exception
      render_404
    end
    private

    # Sprint totals per member plus the sprint level figures, shared by the CSV
    # and the PDF so the two exports cannot drift.
    def sprint_stats_export
      headers = [I18n.t(:label_member), I18n.t(:label_estimated_effort),
                 I18n.t(:label_done_effort)]
      rows = (@members_efforts || []).map do |entry|
        [entry[:member].to_s,
         entry[:estimated_efforts][:total].round(2),
         entry[:done_efforts][:total].round(2)]
      end
      rows << [I18n.t(:label_total),
               @estimated_efforts_totals[:total].round(2),
               @done_efforts_totals[:total].round(2)]
      rows << [I18n.t(:label_story_points), @sprint.story_points.to_f.round(2),
               @sprint.closed_story_points.to_f.round(2)]
      rows << [I18n.t(:label_avg_lead_time), @cycle_time_stats[:lead_time], nil]
      rows << [I18n.t(:label_avg_cycle_time), @cycle_time_stats[:cycle_time], nil]
      [headers, rows]
    end

    def sprint_stats_csv
      headers, rows = sprint_stats_export
      CSV.generate do |csv|
        csv << headers
        rows.each { |row| csv << Scrum::CsvSanitizer.row(row) }
      end
    end

    def sprint_stats_pdf
      headers, rows = sprint_stats_export
      Scrum::PdfExport.table("#{I18n.t(:label_sprint_stats)} - #{@sprint.name}", headers, rows, 'P')
    end

    def init_members_efforts(members_efforts, member)
      unless members_efforts.include?(member.id)
        members_efforts[member.id] = {
          :member => member,
          :estimated_efforts => {
            :days => {},
            :total => 0.0
          },
          :done_efforts => {
            :days => {},
            :total => 0.0
          }
        }
      end
    end

    def init_member_efforts_days(members_efforts, _sprint, member, date, estimated)
      member_efforts_days = members_efforts[member.id][estimated ? :estimated_efforts : :done_efforts][:days]
      unless member_efforts_days.include?(date)
        member_efforts_days[date] = 0.0
      end
      return member_efforts_days
    end

    def project_efforts_for_stats(project, sprint, date, done_effort_conditions, members_efforts, done_efforts_totals)
      project.time_entries.where(done_effort_conditions).each do |time_entry|
        if time_entry.hours
          init_members_efforts(members_efforts, time_entry.user)
          member_done_efforts_days = init_member_efforts_days(members_efforts,
                                                              sprint,
                                                              time_entry.user,
                                                              date,
                                                              false)
          member_done_efforts_days[date] += time_entry.hours
          members_efforts[time_entry.user.id][:done_efforts][:total] += time_entry.hours
          done_efforts_totals[:days][date] = 0.0 unless done_efforts_totals[:days].include?(date)
          done_efforts_totals[:days][date] += time_entry.hours
          done_efforts_totals[:total] += time_entry.hours
        end
      end
      if sprint.shared
        project.children.visible.each do |sub_project|
          project_efforts_for_stats(sub_project, sprint, date, done_effort_conditions, members_efforts, done_efforts_totals)
        end
      end
    end

    def calculate_stats
      if Scrum::Setting.show_project_totals_on_sprint
        total_pbis_count = @sprint.pbis().count
        closed_pbis_count = @sprint.closed_pbis().count
        total_sps_count = @sprint.story_points()
        closed_sps_count = @sprint.closed_story_points()
        closed_total_percentage = (total_sps_count == 0.0) ? 0.0 : ((closed_sps_count * 100.0) / total_sps_count)
        @stats = {:total_pbis_count => total_pbis_count,
                  :closed_pbis_count => closed_pbis_count,
                  :total_sps_count => total_sps_count,
                  :closed_sps_count => closed_sps_count,
                  :closed_total_percentage => closed_total_percentage}
      end
    end

  end
end
