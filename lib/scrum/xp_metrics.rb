# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require 'date'

module Scrum
  # XP metrics over a set of issues and a date range: pairing time, build state
  # pass rate and the share of technical work (spikes and refactorings). Pure
  # over the rows handed in; the caller supplies the issue list and the tracker
  # mapping, this class never reads settings itself.
  class XpMetrics
    def initialize(issues, start_date, end_date, options = {})
      @issues = issues
      @start_date = start_date
      @end_date = end_date
      @spike_tracker_ids = Array(options[:spike_tracker_ids]).map(&:to_i)
      @refactor_tracker_ids = Array(options[:refactor_tracker_ids]).map(&:to_i)
    end

    # Pairing time inside the range. A running session has no minutes yet and is
    # reported as running, so a session that is still open is not counted twice.
    def pairing
      sessions = issue_ids.empty? ? [] : AgilePairSession.where(:issue_id => issue_ids)
                                                         .where('started_at >= ? AND started_at < ?',
                                                                @start_date.to_time, (@end_date + 1).to_time)
                                                         .to_a
      finished = sessions.select(&:ended_at)
      minutes = Hash.new(0.0)
      drive_counts = Hash.new(0)
      navigate_counts = Hash.new(0)
      pair_minutes = Hash.new(0.0)
      pair_sessions = Hash.new(0)
      total_minutes = 0.0
      finished.each do |session|
        duration = (session.ended_at - session.started_at) / 60.0
        total_minutes += duration
        # Each of the two members spent that time pairing.
        minutes[session.driver_id] += duration
        minutes[session.navigator_id] += duration
        drive_counts[session.driver_id] += 1
        navigate_counts[session.navigator_id] += 1
        pair_minutes[[session.driver_id, session.navigator_id]] += duration
        pair_sessions[[session.driver_id, session.navigator_id]] += 1
      end
      per_member = (drive_counts.keys | navigate_counts.keys).sort.map do |user_id|
        {:user_id => user_id,
         :drive_sessions => drive_counts[user_id],
         :navigate_sessions => navigate_counts[user_id],
         :minutes => minutes[user_id].round(1)}
      end
      pairs = pair_sessions.keys.sort_by { |key| [-pair_minutes[key], key] }.map do |key|
        {:driver_id => key[0], :navigator_id => key[1],
         :sessions => pair_sessions[key], :minutes => pair_minutes[key].round(1)}
      end
      {:sessions => sessions.size, :finished => finished.size,
       :running => sessions.size - finished.size,
       :minutes => total_minutes.round(1),
       :per_member => per_member, :pairs => pairs}
    end

    # Build states reported in the range. Pass rate is passed over the decided
    # outcomes (passed + failed); running and canceled builds are not outcomes.
    def ci
      rows = if issue_ids.empty?
               []
             else
               AgileCiStatus.where(:issue_id => issue_ids)
                            .where('reported_at >= ? AND reported_at < ?',
                                   @start_date.to_time, (@end_date + 1).to_time)
                            .to_a
             end
      by_state = AgileCiStatus::STATES.each_with_object({}) do |state, counts|
        counts[state] = rows.count { |row| row.state == state }
      end
      decided = by_state['passed'] + by_state['failed']
      {:total => rows.size, :by_state => by_state,
       :pass_rate_pct => decided.positive? ? ((by_state['passed'].to_f / decided) * 100).round(1) : nil}
    end

    # Newest build state of one issue and whether it is green, plus the close gate
    # built on it: a PBI may not close while the last reported build is not passed.
    def self.latest_state(issue)
      status = AgileCiStatus.latest_for(issue.id)
      status && status.state
    end

    def self.build_green?(issue)
      latest_state(issue) == 'passed'
    end

    def self.close_blocked?(issue)
      return false unless Scrum::Setting.ci_gate_closing?
      project = issue.project
      return false if project.nil?
      return false unless ::AgileMethodologyProfile.practice?(project, :ci_status)

      !build_green?(issue)
    end

    def self.close_blocked_message(issue)
      state = latest_state(issue) || I18n.t(:label_none)
      I18n.t(:error_ci_not_passed, :state => state)
    end

    # Share of the issues that are technical work (spike or refactoring trackers).
    def technical_work
      total = @issues.size
      spike = @issues.count { |issue| @spike_tracker_ids.include?(issue.tracker_id.to_i) }
      refactor = @issues.count { |issue| @refactor_tracker_ids.include?(issue.tracker_id.to_i) }
      share = total.positive? ? (((spike + refactor).to_f / total) * 100).round(1) : 0.0
      {:total => total, :spike => spike, :refactor => refactor,
       :share_pct => share, :mapped => @spike_tracker_ids.any? || @refactor_tracker_ids.any?}
    end

    private

    def issue_ids
      @issue_ids ||= @issues.map(&:id)
    end
  end
end
