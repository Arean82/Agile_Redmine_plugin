# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

require 'date'

module Scrum
  # Flow metrics over any set of issues and a date range, so a Kanban board
  # without sprints still has throughput, WIP, cycle time and its percentiles.
  # Pure computation: callers pass the issues, this class never queries.
  class BoardFlowMetrics
    ATTRS = [:id, :created_on, :closed_on].freeze

    def initialize(issues, start_date, end_date)
      @issues = issues
      @start_date = start_date
      @end_date = end_date
    end

    # One entry per day in the range with the number of issues closed that day
    # and the number still open at the end of it.
    def series
      (start_date..end_date).map do |day|
        {:date => day,
         :closed => closed_on(day),
         :open => open_on(day)}
      end
    end

    # Cycle time per closed issue in close order, plus the mean and the p50/p85
    # the control chart draws its bands at.
    def cycle_time
      items = closed_issues.select { |issue| issue.closed_on && issue.created_on }.sort_by(&:closed_on).map do |issue|
        {:issue_id => issue.id, :closed_on => issue.closed_on.to_date,
         :cycle_days => ((issue.closed_on - issue.created_on) / 86_400.0).round(1)}
      end
      {:items => items, :mean => mean(items), :p50 => percentile(items, 50), :p85 => percentile(items, 85)}
    end

    def throughput
      series.map { |entry| {:date => entry[:date], :count => entry[:closed]} }
    end

    def wip
      series.map { |entry| {:date => entry[:date], :count => entry[:open]} }
    end

    # Cumulative flow: for every day in the range, how many issues in scope were
    # sitting in each status at the end of that day. Built from the status_id
    # journal details, so it reflects history rather than today's snapshot; this
    # is the one method that reads a journal.
    def cumulative_flow(status_ids)
      history = status_history
      ids = (status_ids.map(&:to_i) + history.values.flat_map { |entry|
        [entry[:initial]] + entry[:events].map { |event| event[1] }
      }).compact.uniq
      days = (start_date..end_date).map do |day|
        counts = {}
        ids.each { |id| counts[id] = 0 }
        history.each_value do |entry|
          status = status_at(entry, day)
          counts[status] = counts.fetch(status, 0) + 1
        end
        {:date => day, :counts => counts}
      end
      {:days => days, :status_ids => ids}
    end

    private

    def status_history
      @status_history ||= @issues.each_with_object({}) do |issue, history|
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
        history[issue.id] = {:initial => first_old_value || issue.status_id, :events => events}
      end
    end

    def status_at(entry, day)
      status = entry[:initial]
      entry[:events].each { |event| status = event[1] if event[0].to_date <= day }
      status
    end

    def start_date
      @start_date
    end

    def end_date
      @end_date
    end

    def closed_issues
      @closed_issues ||= @issues.select { |issue| issue.closed_on && issue.closed_on.to_date.between?(start_date, end_date) }
    end

    def closed_on(day)
      closed_issues.count { |issue| issue.closed_on.to_date == day }
    end

    def open_on(day)
      @issues.count do |issue|
        created = issue.created_on && issue.created_on.to_date
        next false if created.nil? || created > day

        issue.closed_on.nil? || issue.closed_on.to_date > day
      end
    end

    def mean(items)
      return 0.0 if items.empty?

      (items.sum { |item| item[:cycle_days] } / items.size).round(1)
    end

    # Nearest-rank percentile: the smallest value at or above the requested share.
    def percentile(items, share)
      return 0.0 if items.empty?

      sorted = items.map { |item| item[:cycle_days] }.sort
      rank = ((share / 100.0) * sorted.size).ceil
      rank = 1 if rank < 1
      sorted[rank - 1].round(1)
    end
  end
end
