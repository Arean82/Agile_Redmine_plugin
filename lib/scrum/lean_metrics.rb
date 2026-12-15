# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require 'date'

module Scrum
  # Lean flow analysis over a set of issues, a date range and the board's stage
  # classification. Pure computation: the caller passes the issues and the
  # classification, this class reads their journal status changes.
  #
  # waiting_status_ids: statuses classified as a queue (ScrumBoardColumn#stage_type
  # == 'waiting'). Empty means the project has not classified its stages, so the
  # flow efficiency falls back to cycle time over lead time and no wait time is
  # reported.
  class LeanMetrics
    DAY = 86_400.0

    def initialize(issues, start_date, end_date, options = {})
      @issues = issues
      @start_date = start_date
      @end_date = end_date
      @order = Array(options[:order]).map(&:to_i)
      @waiting_ids = Array(options[:waiting_status_ids]).map(&:to_i)
    end

    # How much of the lead time was active work. With a stage classification the
    # active time comes from the spans; without one the cycle time (first status
    # change to close) stands in for it.
    def flow_efficiency
      closed = closed_in_range
      return {:active_days => 0.0, :wait_days => 0.0, :lead_days => 0.0, :ratio => 0.0} if closed.empty?

      active = 0.0
      wait = 0.0
      lead = 0.0
      closed.each do |issue|
        lead += ((issue.closed_on - issue.created_on) / DAY)
        if classified?
          spans_for(issue).each do |from, to, status_id|
            days = (to - from) / DAY
            if @waiting_ids.include?(status_id)
              wait += days
            else
              active += days
            end
          end
        else
          active += cycle_days(issue)
        end
      end
      lead = lead / closed.size
      active = active / closed.size
      wait = wait / closed.size
      {:active_days => active.round(1), :wait_days => wait.round(1),
       :lead_days => lead.round(1),
       :ratio => lead.positive? ? ((active / lead) * 100).round(1) : 0.0}
    end

    # Waiting time share and the queue statuses that produce it.
    def wait_time
      closed = closed_in_range
      by_status = Hash.new(0.0)
      total = 0.0
      lead = 0.0
      closed.each do |issue|
        lead += ((issue.closed_on - issue.created_on) / DAY)
        spans_for(issue).each do |from, to, status_id|
          next unless @waiting_ids.include?(status_id)

          days = (to - from) / DAY
          by_status[status_id] += days
          total += days
        end
      end
      {:total_days => total.round(1),
       :share_pct => lead.positive? ? ((total / lead) * 100).round(1) : 0.0,
       :by_status => by_status.sort_by { |_id, days| -days }.map { |id, days|
         {:status_id => id, :days => days.round(1)}
       }}
    end

    # Age of the open work: how long each open issue has been sitting in its
    # current status.
    def wip_age
      open = open_items
      ages = open.map { |issue| wip_age_days(issue) }
      oldest = open.zip(ages).sort_by { |_issue, days| -days }.first(5).map do |issue, days|
        {:issue_id => issue.id, :subject => issue.subject,
         :status_id => issue.status_id, :days => days}
      end
      {:count => open.size,
       :avg_days => ages.empty? ? 0.0 : (ages.sum / ages.size).round(1),
       :max_days => ages.max || 0.0,
       :oldest => oldest}
    end

    # Rework: a transition to an earlier stage of the board. Needs the board's
    # column order; without it nothing is reported.
    def rework
      return {:transitions => 0, :backward => 0, :rate_pct => nil, :items_reworked => 0} if @order.empty?

      index = @order.each_with_index.to_h
      transitions = 0
      backward = 0
      reworked = 0
      @issues.each do |issue|
        issue_backward = false
        entry = history[issue.id]
        next if entry.nil?

        previous = entry[:initial]
        entry[:events].each do |_time, status|
          from = index[previous]
          to = index[status]
          if from && to
            transitions += 1
            if to < from
              backward += 1
              issue_backward = true
            end
          end
          previous = status
        end
        reworked += 1 if issue_backward
      end
      {:transitions => transitions, :backward => backward,
       :rate_pct => transitions.positive? ? ((backward.to_f / transitions) * 100).round(1) : 0.0,
       :items_reworked => reworked}
    end

    # Little's Law: average WIP divided by throughput gives the expected time an
    # item takes to leave the system.
    def forecast
      days = ((@end_date - @start_date).to_i + 1)
      throughput = closed_in_range.size.to_f / days
      avg_wip = average_wip
      {:avg_wip => avg_wip, :throughput_per_day => throughput.round(2),
       :days => throughput.positive? ? (avg_wip / throughput).round(1) : nil}
    end

    # Value stream: each stage of the board in column order with the average time
    # an issue spent there and its share of the total time.
    def value_stream
      closed = closed_in_range
      dwell = Hash.new(0.0)
      touched = Hash.new(0)
      closed.each do |issue|
        spans_for(issue).each do |from, to, status_id|
          dwell[status_id] += (to - from) / DAY
          touched[status_id] += 1
        end
      end
      total = dwell.values.sum
      statuses = @order.empty? ? dwell.keys.sort : (@order + dwell.keys).uniq
      stages = statuses.map do |status_id|
        {:status_id => status_id,
         :position => @order.index(status_id),
         :waiting => @waiting_ids.include?(status_id),
         :count => touched[status_id],
         :avg_dwell_days => touched[status_id].positive? ? (dwell[status_id] / touched[status_id]).round(1) : 0.0,
         :share_pct => total.positive? ? ((dwell[status_id] / total) * 100).round(1) : 0.0}
      end
      {:total_days => total.round(1), :stages => stages}
    end

    private

    def classified?
      @waiting_ids.any?
    end

    def closed_in_range
      @closed_in_range ||= @issues.select do |issue|
        issue.closed_on && issue.created_on &&
          issue.closed_on.to_date.between?(@start_date, @end_date)
      end
    end

    def open_items
      now = Time.zone.now
      @issues.select do |issue|
        (issue.created_on.nil? || issue.created_on <= now) &&
          (issue.closed_on.nil? || issue.closed_on > now)
      end
    end

    def average_wip
      days = (@start_date..@end_date).to_a
      return 0.0 if days.empty?

      total = days.sum do |day|
        @issues.count do |issue|
          created = issue.created_on && issue.created_on.to_date
          next false if created.nil? || created > day

          issue.closed_on.nil? || issue.closed_on.to_date > day
        end
      end
      (total.to_f / days.size).round(1)
    end

    def cycle_days(issue)
      started = first_status_change(issue) || issue.created_on
      started ? ((issue.closed_on - started) / DAY) : 0.0
    end

    def first_status_change(issue)
      entry = history[issue.id]
      return nil if entry.nil? || entry[:events].empty?

      entry[:events].first[0]
    end

    def wip_age_days(issue)
      entry = history[issue.id]
      last = entry && entry[:events].last ? entry[:events].last[0] : issue.created_on
      return 0.0 if last.nil?

      [((Time.zone.now - last) / DAY), 0.0].max.round(1)
    end

    # [from_time, to_time, status_id] spans of one issue, bounded by its creation
    # and close (or the end of the range while it is still open).
    def spans_for(issue)
      entry = history[issue.id]
      finish = issue.closed_on || @end_date.to_time
      start = issue.created_on || finish
      spans = []
      return spans if entry.nil? || entry[:initial].nil?

      current_status = entry[:initial]
      current_time = start
      entry[:events].each do |time, status|
        next if time.nil? || time < current_time
        break if time > finish

        spans << [current_time, time, current_status]
        current_time = time
        current_status = status
      end
      spans << [current_time, finish, current_status] if finish > current_time
      spans
    end

    def history
      @history ||= @issues.each_with_object({}) do |issue, result|
        events = []
        first_old_value = nil
        issue.journals.reorder(:created_on, :id).each do |journal|
          journal.details.each do |detail|
            next unless detail.property == 'attr' && detail.prop_key == 'status_id'
            next unless journal.created_on && detail.value

            first_old_value = detail.old_value.to_i if first_old_value.nil? && detail.old_value.present?
            events << [journal.created_on, detail.value.to_i]
          end
        end
        result[issue.id] = {:initial => first_old_value || issue.status_id, :events => events}
      end
    end
  end
end
