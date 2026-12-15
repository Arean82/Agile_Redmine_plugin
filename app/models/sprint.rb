# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

class Sprint < ActiveRecord::Base

  belongs_to :user
  belongs_to :project
  has_many :issues, :dependent => :nullify
  has_many :efforts, :class_name => "SprintEffort", :dependent => :destroy
  has_one :retrospective, :class_name => "SprintRetrospective", :dependent => :destroy
  has_many :retro_actions, :class_name => 'AgileRetroAction', :dependent => :delete_all
  scope :sorted, -> { order(fields_for_order_statement) }
  scope :open, -> { where(:status => 'open') }

  include Redmine::SafeAttributes
  safe_attributes :name, :description, :sprint_goal, :sprint_start_date, :sprint_end_date, :status,
                  :shared, :scope_locked, :sharing

  SHARING = %w(none descendants hierarchy tree system).freeze
  validates :sharing, :inclusion => { :in => SHARING }
  validate :dates_do_not_overlap, :if => lambda { |sprint|
    !sprint.is_product_backlog? && sprint.sprint_start_date.present? && sprint.sprint_end_date.present?
  }

  # `sharing` is the vocabulary the agile_sprints API speaks; the boolean `shared`
  # used by the rest of the plugin stays in step with it.
  def sharing=(value)
    candidate = value.to_s
    candidate = 'none' unless SHARING.include?(candidate)
    write_attribute(:sharing, candidate)
    self.shared = candidate != 'none'
  end

  # The status the agile_sprints API reports: an open sprint whose dates cover
  # today is active, any other open sprint is open.
  def agile_status
    return 'closed' if status == 'closed'
    return 'active' if sprint_start_date.present? && sprint_end_date.present? &&
                       sprint_start_date <= Date.today && sprint_end_date >= Date.today

    'open'
  end

  SPRINT_STATUSES = %w(open closed)

  validates_presence_of :name
  validates_uniqueness_of :name, :scope => [:project_id]
  validates_length_of :name, :maximum => 60
  validates_presence_of :sprint_start_date, :unless => :is_product_backlog?
  validates_presence_of :sprint_end_date, :unless => :is_product_backlog?
  validates_inclusion_of :status, :in => SPRINT_STATUSES

  # A sprint is a commitment: it cannot be closed while unfinished work is still
  # in it. Spillover runs first (the close button, the deadline job), so a closed
  # sprint really is a finished one; a direct close answers an error instead of
  # stranding the work in a sprint that is over. Only the transition is checked,
  # so a sprint closed before this rule existed can still be edited.
  validate :cannot_close_with_open_issues, :if => :closing_now?
  after_save :create_successor_sprint, :if => :just_closed?

  # Reloads the association: spillover moves the issues out through their own save,
  # which does not touch the collection this sprint has already loaded.
  def open_issues
    issues.reload.to_a.reject(&:closed?)
  end

  def closable?
    open_issues.empty?
  end

  def closing_now?
    is_product_backlog? ? false : (status == 'closed' && (new_record? || will_save_change_to_status?))
  end

  def cannot_close_with_open_issues
    open = open_issues
    return if open.empty?

    errors.add(:status, I18n.t(:error_sprint_close_open_issues, :count => open.size))
  end

  # Sprint cadence: when the setting is on, closing a sprint opens the next one
  # with the following name, starting the next working day and lasting as long as
  # the sprint that just ended. It never creates a second open sprint.
  def just_closed?
    !is_product_backlog? && status == 'closed' && saved_change_to_status? &&
      saved_change_to_status.first == 'open' && Scrum::Setting.auto_create_next_sprint
  end

  def create_successor_sprint
    return if project.nil?
    return if project.sprints.where(:status => 'open', :is_product_backlog => false).where.not(:id => id).exists?
    return if sprint_start_date.nil? || sprint_end_date.nil?

    start = Scrum::WorkingCalendar.next_working_day(sprint_end_date + 1)
    duration = sprint_end_date - sprint_start_date
    successor = Sprint.new(:project => project, :user => user, :status => 'open',
                           :shared => shared, :sharing => sharing,
                           :name => Sprint.next_name_from(name) || Scrum::Setting.default_sprint_name,
                           :sprint_start_date => start,
                           :sprint_end_date => Scrum::WorkingCalendar.next_working_day(start + duration))
    successor.save
  end

  def to_s
    name
  end

  # The next sprint name is the last run of digits in the previous name,
  # incremented, keeping any prefix and suffix. Done with string operations
  # rather than a pattern so the rule against regex parsing holds.
  def self.next_name_from(previous_name)
    text = previous_name.to_s
    last_digit_index = nil
    text.each_char.with_index { |char, index| last_digit_index = index if digit_character?(char) }
    return nil if last_digit_index.nil?

    run_start = last_digit_index
    run_start -= 1 while run_start > 0 and digit_character?(text[run_start - 1])
    prefix = text[0...run_start]
    digits = text[run_start..last_digit_index]
    suffix = text[(last_digit_index + 1)..-1].to_s
    "#{prefix}#{digits.to_i + 1}#{suffix}"
  end

  def self.digit_character?(char)
    char >= '0' and char <= '9'
  end

  # Everything a sprint review needs, derived from the sprint's own data only.
  def review_summary
    completed = closed_pbis
    carried = not_closed_pbis
    stats = retro_action_stats
    issue_ids = issues.pluck(:id)
    builds = issue_ids.empty? ? [] : AgileCiStatus.where(:issue_id => issue_ids).to_a
    passed = builds.count { |row| row.state == 'passed' }
    decided = passed + builds.count { |row| row.state == 'failed' }
    {
      :completed => completed,
      :carried => carried,
      :completed_points => completed.sum { |pbi| pbi.story_points.to_f },
      :total_points => pbis.sum { |pbi| pbi.story_points.to_f },
      :carried_points => carried.sum { |pbi| pbi.story_points.to_f },
      :retro_open => stats[:open],
      :retro_done => stats[:done],
      :build_passed => passed,
      :build_decided => decided,
      :build_pass_rate => decided.positive? ? ((passed.to_f / decided) * 100).round(1) : nil
    }
  end

  def retro_action_stats
    actions = retro_actions.to_a
    { :open => actions.count { |action| !action.done? },
      :done => actions.count(&:done?),
      :total => actions.size }
  end

  # Two sprints of one project may not cover the same days unless one of them is
  # shared or the installation allows the overlap.
  def dates_do_not_overlap
    return if shared || Scrum::Setting.allow_sprint_overlap

    clash = self.class.where(:project_id => project_id, :is_product_backlog => false)
                      .where.not(:id => id)
                      .where('sprint_start_date <= ? AND sprint_end_date >= ?',
                             sprint_end_date, sprint_start_date)
                      .exists?
    errors.add(:sprint_start_date, I18n.t(:error_sprint_dates_overlap)) if clash
  end

  # A lock only bites once the sprint has started: before the start date the team
  # is still planning and moving work in is the point of planning.
  def scope_change_locked?
    scope_locked? && open? && !is_product_backlog? &&
      sprint_start_date.present? && sprint_start_date <= Date.today
  end

  def is_product_backlog?
    self.is_product_backlog
  end

  def pbis(options = {})
    conditions = {:tracker_id => Scrum::Setting.pbi_tracker_ids,
                  :status_id => Scrum::Setting.pbi_status_ids}
    order = "position ASC"
    if options[:position_bellow]
      first_issue = issues.where(conditions).order(order).first
      first_position = first_issue ? first_issue.position : (options[:position_bellow] - 1)
      last_position = options[:position_bellow] - 1
    elsif options[:position_above]
      last_issue = issues.where(conditions).order(order).last
      first_position = options[:position_above] + 1
      last_position = last_issue ? last_issue.position : (options[:position_above] + 1)
    end
    if options[:position_bellow] or options[:position_above]
      if last_position < first_position
        temp = last_position
        last_position = first_position
        first_position = temp
      end
      conditions[:position] = first_position..last_position
    end
    conditions[:project_id] = options[:filter_by_project] if options[:filter_by_project]
    if options[:work_type].to_s == 'spike'
      conditions[:tracker_id] = conditions[:tracker_id] & Scrum::Setting.spike_tracker_ids
    elsif options[:work_type].to_s == 'refactor'
      conditions[:tracker_id] = conditions[:tracker_id] & Scrum::Setting.refactor_tracker_ids
    end
    issues.visible.where(conditions).order(order)
  end

  def closed_pbis(options = {})
    pbis(options).select {|pbi| pbi.scrum_closed?}
  end

  def not_closed_pbis(options = {})
    pbis(options).select {|pbi| !pbi.scrum_closed?}
  end

  def next_sprint
    return nil unless project && sprint_end_date
    project.sprints
           .where('sprint_start_date >= ? AND id != ?', sprint_end_date, id)
           .order('sprint_start_date ASC, name ASC')
           .first ||
    project.sprints
           .where('id != ? AND status = ?', id, 'open')
           .order('sprint_start_date ASC, name ASC')
           .first
  end

  def spillover_target_destination
    target_type = Scrum::Setting.spillover_target
    backlog = project ? project.product_backlogs.first : nil
    if target_type == 'backlog'
      backlog
    else
      next_sprint || backlog
    end
  end

  # Moves the unfinished PBIs and their unfinished tasks. Moving only the PBI
  # left its open tasks behind in the sprint that was just closed.
  def spillover_incomplete_issues(user = User.current)
    target = spillover_target_destination
    return { success: false, message: 'No target sprint or product backlog available for spillover' } unless target

    issues_to_move = not_closed_pbis
    return { success: false, message: 'No incomplete issues to spill over' } if issues_to_move.empty?

    # Spillover is the sanctioned way out of a locked sprint, so it runs with the
    # scope lock open.
    return Scrum::ScopeLock.unlocked { spillover_incomplete_issues_locked(user, target, issues_to_move) }
  end

  def spillover_incomplete_issues_locked(user, target, issues_to_move)
    moved_count = 0
    moved_task_count = 0
    issues_to_move.each do |pbi|
      pbi.init_journal(user, I18n.t(:notice_spillover_journal, :from => name, :to => target.name))
      pbi.sprint = target
      moved_count += 1 if pbi.save
      moved_task_count += spillover_tasks(pbi, target, user)
    end

    {
      success: true,
      message: I18n.t(:notice_spillover_success, :count => moved_count,
                      :tasks => moved_task_count, :target => target.name),
      moved_count: moved_count,
      moved_tasks_count: moved_task_count,
      target: target
    }
  end

  def spillover_tasks(pbi, target, user)
    moved = 0
    pbi.children.each do |task|
      next if task.closed?
      next if task.sprint_id == target.id
      task.init_journal(user, I18n.t(:notice_spillover_journal, :from => name, :to => target.name))
      task.sprint = target
      moved += 1 if task.save
    end
    moved
  end

  def story_points(options = {})
    pbis(options).collect{|pbi| pbi.story_points.to_f}.sum
  end

  def closed_story_points(options = {})
    pbis(options).collect{|pbi| pbi.closed_story_points}.sum
  end

  def scheduled_story_points(options = {})
    pbis(options).select{|pbi| pbi.scheduled?}.collect{|pbi| pbi.story_points.to_f}.sum
  end

  def tasks(options = {})
    modified_options = options.clone
    conditions = {:tracker_id => Scrum::Setting.task_tracker_ids}
    if modified_options[:filter_by_project]
      conditions[:project_id] = modified_options[:filter_by_project]
      modified_options.delete(:filter_by_project)
    end
    conditions.merge!(modified_options)
    issues.visible.where(conditions)
  end

  def orphan_tasks
    tasks(:parent_id => nil)
  end

  def estimated_hours(filter = {})
    sum = 0.0
    tasks(filter).each do |task|
      if task.use_in_burndown?
        pending_effort = task.pending_efforts.where(['date < ?', self.sprint_start_date]).order('date ASC').last
        pending_effort = pending_effort.effort unless pending_effort.nil?
        if (!(pending_effort.nil?))
          sum += pending_effort
        elsif (!((estimated_hours = task.estimated_hours).nil?))
          sum += estimated_hours
        end
      end
    end
    return sum
  end

  def time_entries
    tasks.collect{|task| task.time_entries}.flatten
  end

  def time_entries_by_activity
    results = {}
    total = 0.0
    if User.current.allowed_to?(:view_sprint_stats, project)
      time_entries.each do |time_entry|
        if time_entry.activity and time_entry.hours > 0.0 and
           time_entry.spent_on and sprint_start_date and sprint_end_date and
           time_entry.spent_on >= sprint_start_date and time_entry.spent_on <= sprint_end_date
          if !results.key?(time_entry.activity_id)
            results[time_entry.activity_id] = {:activity => time_entry.activity, :total => 0.0}
          end
          results[time_entry.activity_id][:total] += time_entry.hours
          total += time_entry.hours
        end
      end
      results.values.each do |result|
        result[:percentage] = ((result[:total] * 100.0) / total).round
      end
    end
    return results.values, total
  end

  def time_entries_by_member
    results = {}
    total = 0.0
    if User.current.allowed_to?(:view_sprint_stats_by_member, project)
      time_entries.each do |time_entry|
        if time_entry.activity and time_entry.hours > 0.0 and
           time_entry.spent_on >= sprint_start_date and time_entry.spent_on <= sprint_end_date
          if !results.key?(time_entry.user_id)
            results[time_entry.user_id] = {:member => time_entry.user, :total => 0.0}
          end
          results[time_entry.user_id][:total] += time_entry.hours
          total += time_entry.hours
        end
      end
      results.values.each do |result|
        result[:percentage] = ((result[:total] * 100.0) / total).round
      end
    end
    results = results.values.sort{|a, b| a[:member] <=> b[:member]}
    return results, total
  end

  def efforts_by_member
    results = {}
    total = 0.0
    if User.current.allowed_to?(:view_sprint_stats_by_member, project)
      efforts.each do |effort|
        if effort.user and effort.effort > 0.0
          if !results.key?(effort.user_id)
            results[effort.user_id] = {:member => effort.user, :total => 0.0}
          end
          results[effort.user_id][:total] += effort.effort
          total += effort.effort
        end
      end
      results.values.each do |result|
        result[:percentage] = ((result[:total] * 100.0) / total).round
      end
    end
    results = results.values.sort{|a, b| a[:member] <=> b[:member]}
    return results, total
  end

  def efforts_by_member_and_activity
    results = {}
    if User.current.allowed_to?(:view_sprint_stats_by_member, project)
      members = Set.new
      time_entries.each do |time_entry|
        if time_entry.activity and time_entry.hours > 0.0 and
            time_entry.spent_on >= sprint_start_date and time_entry.spent_on <= sprint_end_date
          activity = time_entry.activity.name
          member = time_entry.user.name
          if !results.key?(activity)
            results[activity] = {}
          end
          if !results[activity].key?(member)
            results[activity][member] = 0.0
          end
          results[activity][member] += time_entry.hours
          members << member
        end
      end
      results.values.each do |data|
        members.each do |member|
          data[member] = 0.0 unless data.key?(member)
        end
      end
    end
    return results
  end

  def sps_by_pbi_category
    return sps_by_pbi_field(:category_id, nil, :category, :name, nil, nil)
  end

  def sps_by_pbi_type
    return sps_by_pbi_field(:tracker_id, nil, :tracker, :name, nil, nil)
  end

  def sps_by_pbi_creation_date
    return sps_by_pbi_field(:created_on, :to_date, :created_on, :to_date, self.sprint_start_date,
                            I18n.t(:label_date_previous_to, :date => self.sprint_start_date))
  end

  def self.fields_for_order_statement(table = nil)
    table ||= table_name
    ["(CASE WHEN #{table}.sprint_end_date IS NULL THEN 1 ELSE 0 END)",
     "#{table}.sprint_end_date",
     "#{table}.name",
     "#{table}.id"]
  end

  # Estimated hours committed to the sprint, counted once per unit of work:
  # leaf tasks for complex PBIs, the PBI itself for simple PBIs.
  def committed_hours
    pbis.inject(0.0) do |total, pbi|
      if pbi.is_simple_pbi? or pbi.children.none?
        total + pbi.estimated_hours.to_f
      else
        total + pbi.children.inject(0.0) { |sum, task| sum + task.estimated_hours.to_f }
      end
    end
  end

  def total_time
    pbis.collect{|pbi| pbi.total_time}.compact.sum
  end

  def hours_per_story_point
    sps = story_points
    sps > 0 ? (total_time / sps).round(2) : 0.0
  end

  def capacity_summary
    cap = efforts.sum(:effort).to_f
    comm = committed_hours.to_f
    pct = cap > 0 ? ((comm / cap) * 100.0).round(1) : 0.0
    {
      :capacity_hours => cap.round(2),
      :committed_hours => comm.round(2),
      :utilization_pct => pct,
      :overloaded => (cap > 0 && comm > cap)
    }
  end

  # Declared effort and committed estimates per member. A simple PBI is counted
  # itself, a complex PBI through its leaf tasks, matching committed_hours.
  def capacity_by_member
    capacity = Hash.new(0.0)
    efforts.includes(:user).each do |effort|
      capacity[effort.user_id] += effort.effort.to_f if effort.user
    end
    committed = Hash.new(0.0)
    pbis.each do |pbi|
      units = (pbi.is_simple_pbi? || pbi.children.none?) ? [pbi] : pbi.children.to_a
      units.each do |unit|
        committed[unit.assigned_to_id] += unit.estimated_hours.to_f if unit.assigned_to_id
      end
    end
    users = User.where(:id => (capacity.keys | committed.keys)).index_by(&:id)
    (capacity.keys | committed.keys).map do |user_id|
      cap = capacity[user_id].round(2)
      comm = committed[user_id].round(2)
      {
        :user => users[user_id],
        :capacity_hours => cap,
        :committed_hours => comm,
        :overloaded => (cap > 0 && comm > cap)
      }
    end.sort_by { |row| row[:user]&.name.to_s }
  end

  def closed?
    status == 'closed'
  end

  def open?
    status == 'open'
  end

  def get_dependencies
    dependencies = []
    pbis.each do |pbi|
      pbi_dependencies = pbi.get_dependencies
      dependencies << {:pbi => pbi, :dependencies => pbi_dependencies} if pbi_dependencies.count > 0
    end
    return dependencies
  end

  # Remaining pending effort at the start of every day that has capacity
  # recorded. Shared by the burndown chart and the burndown JSON endpoint so the
  # two can never drift apart.
  #
  # Returns {:points => [{:date, :pending_effort}], :final_effort, :last_date}.
  def pending_effort_series(filter = {})
    return {:points => [], :final_effort => 0.0, :last_date => nil} if sprint_start_date.nil? || sprint_end_date.nil?
    sprint_tasks = tasks(filter)
    points = []
    pending = pending_effort_at_day(sprint_tasks, sprint_start_date - 1)
    # Total scope hours do not change with the start date; the dashed line shows
    # how much was committed when the sprint began.
    total_scope = pending
    (sprint_start_date..sprint_end_date).each do |date|
      next unless efforts.where(['date >= ?', date]).any?
      points << {:date => date, :pending_effort => pending, :total => total_scope}
      pending = pending_effort_at_day(sprint_tasks, date) if date <= Date.today
    end
    {:points => points, :final_effort => pending, :total_effort => total_scope,
     :last_date => points.last && points.last[:date]}
  end

  # Total capacity recorded from every day onwards, for the estimated line.
  def estimated_effort_series
    return [] if sprint_start_date.nil? || sprint_end_date.nil?
    (sprint_start_date..sprint_end_date).each_with_object([]) do |date, series|
      efforts_from_day = efforts.where(['date >= ?', date])
      next unless efforts_from_day.any?
      series << {:date => date, :effort => efforts_from_day.collect { |effort| effort.effort }.compact.sum}
    end
  end

  def pending_effort_at_day(tasks, date)
    efforts = []
    tasks.each do |task|
      if task.use_in_burndown?
        task_efforts = task.pending_efforts.where(['date <= ?', date])
        efforts << (task_efforts.any? ? task_efforts.last.effort : task.estimated_hours)
      end
    end
    efforts.compact.sum
  end

  def completed_sps_by_day(filter = {})
    days = {}
    non_working_days = Setting.non_working_week_days.collect{|day| (day == '7') ? 0 : day.to_i}
    end_date = self.sprint_end_date + 1
    (self.sprint_start_date..end_date).each do |day|
      if (day == end_date) or (!(non_working_days.include?(day.wday)))
        days[day] = self.completed_sps_at_day(day, filter)
      end
    end
    return days
  end

  def completed_sps_at_day(day, filter = {})
    sps = self.pbis(filter).collect { |pbi| pbi.story_points_for_burdown(day) }.compact.sum
    sps = 0.0 unless sps
    return sps
  end

  # Cumulative flow: for every working day of the sprint, how many sprint
  # issues were sitting in each status at the end of that day. Built from the
  # status_id journal details, so it reflects history instead of a snapshot.
  def status_counts_by_day
    history = status_history
    status_ids = status_history_status_ids(history)
    days = sprint_working_days.map do |day|
      counts = {}
      status_ids.each { |status_id| counts[status_id] = 0 }
      history.each_value do |entry|
        status = status_at(entry, day)
        counts[status] = counts.fetch(status, 0) + 1
      end
      {:date => day, :counts => counts}
    end
    {:days => days, :status_ids => status_ids}
  end

  # Burnup: total scope, what completed, how many issues were created and the
  # ideal line (scope burned evenly over the sprint's working days).
  def burnup_by_day
    pbis_list = pbis.to_a
    days = sprint_working_days.to_a
    total_scope = pbis_list.sum { |pbi| pbi.story_points.to_f }
    days.each_with_index.map do |day, index|
      scope = 0.0
      completed = 0.0
      created = 0
      pbis_list.each do |pbi|
        points = pbi.story_points.to_f
        created += 1 if pbi.created_on.nil? || pbi.created_on.to_date <= day
        closed_on = pbi.closed_on_for_burndown
        completed += points if closed_on && closed_on.to_date <= day
        next if points <= 0.0
        scope += points if pbi.created_on.nil? || pbi.created_on.to_date <= day
      end
      ideal = days.empty? ? 0.0 : total_scope * ((index + 1).to_f / days.size)
      {:date => day, :scope => scope.round(2), :completed => completed.round(2),
       :created => created, :ideal => ideal.round(2)}
    end
  end

  # Velocity per sprint: the scope attributed to each sprint against what it
  # finished. Open sprints are only listed once their start date has passed.
  def self.velocity_rows(project, limit = 6)
    today = Date.today
    rows = project.sprints.select do |sprint|
      sprint.status == 'closed' || (sprint.sprint_start_date.present? && sprint.sprint_start_date <= today)
    end.sort_by { |sprint| sprint.sprint_start_date || Date.new(1970, 1, 1) }
    rows = rows.last(limit) if limit
    rows.map do |sprint|
      {:sprint_id => sprint.id, :name => sprint.name,
       :scope => sprint.story_points.to_f.round(2),
       :done => sprint.closed_story_points.to_f.round(2)}
    end
  end

  # Issues burndown by count: how many items were still open at the end of each
  # working day, the total created up to that day and the ideal line.
  def issues_burndown_by_day
    pbis_list = pbis.to_a
    days = sprint_working_days.to_a
    days.each_with_index.map do |day, index|
      created = pbis_list.select { |pbi| pbi.created_on.nil? || pbi.created_on.to_date <= day }
      actual = created.count do |pbi|
        closed_on = pbi.closed_on_for_burndown
        closed_on.nil? || closed_on.to_date > day
      end
      ideal = days.empty? ? 0.0 : created.size * (1 - ((index + 1).to_f / days.size))
      {:date => day, :actual => actual, :total => created.size, :ideal => ideal.round(2)}
    end
  end

  # Created against closed per working day.
  def created_closed_by_day
    pbis_list = pbis.to_a
    sprint_working_days.map do |day|
      created = pbis_list.count { |pbi| pbi.created_on && pbi.created_on.to_date == day }
      closed = pbis_list.count do |pbi|
        closed_on = pbi.closed_on_for_burndown
        closed_on && closed_on.to_date == day
      end
      {:date => day, :created => created, :closed => closed}
    end
  end

  # Cumulative flow by tracker: issues of each tracker created up to a day and
  # still present, closed items included.
  def tracker_counts_by_day
    pbis_list = pbis.to_a
    tracker_ids = pbis_list.map(&:tracker_id).compact.uniq
    days = sprint_working_days.map do |day|
      counts = {}
      tracker_ids.each { |tracker_id| counts[tracker_id] = 0 }
      pbis_list.each do |pbi|
        next if pbi.created_on && pbi.created_on.to_date > day

        counts[pbi.tracker_id] = counts.fetch(pbi.tracker_id, 0) + 1
      end
      {:date => day, :counts => counts}
    end
    {:days => days, :tracker_ids => tracker_ids}
  end

  # Throughput: how many PBIs were closed on each working day of the sprint.
  # Counts, not story points, so it measures flow rather than size.
  def throughput_by_day
    closed_by_day = Hash.new(0)
    pbis.where.not(:closed_on => nil).each do |pbi|
      closed_by_day[pbi.closed_on.to_date] += 1
    end
    sprint_working_days.map { |day| {:date => day, :count => closed_by_day[day]} }
  end

  # Control chart data: cycle time of every PBI closed in the sprint, in close
  # order, plus the mean the limits are drawn around.
  def cycle_time_series(status_ids = nil)
    wanted = Array(status_ids).map(&:to_i).reject(&:zero?)
    items = pbis.select { |pbi| pbi.closed_on }.sort_by(&:closed_on).map do |pbi|
      started = if wanted.empty?
                  first_work_on(pbi) || pbi.created_on
                else
                  first_entry_into_statuses(pbi, wanted) || pbi.created_on
                end
      days = started ? ((pbi.closed_on - started) / 86_400.0).round(1) : 0.0
      {:issue_id => pbi.id, :closed_on => pbi.closed_on.to_date, :cycle_days => days}
    end
    mean = items.empty? ? 0.0 : (items.sum { |item| item[:cycle_days] } / items.size).round(1)
    {:items => items, :mean => mean}
  end

  # First moment the issue entered one of the chosen statuses, from the journals.
  def first_entry_into_statuses(issue, status_ids)
    journal = issue.journals.includes(:details).order(:created_on, :id).detect do |entry|
      entry.details.any? do |detail|
        detail.property == 'attr' && detail.prop_key == 'status_id' &&
          status_ids.include?(detail.value.to_i) && !status_ids.include?(detail.old_value.to_i)
      end
    end
    journal && journal.created_on
  end

  # Flow efficiency: cycle time over lead time. It answers "how much of the time
  # an item spent in the system was it being worked on" without inventing hours.
  def flow_efficiency
    stats = cycle_time_stats
    lead = stats[:lead_time].to_f
    return {:cycle_days => 0.0, :lead_days => 0.0, :ratio => 0.0} if lead <= 0.0

    {:cycle_days => stats[:cycle_time].to_f,
     :lead_days => lead,
     :ratio => ((stats[:cycle_time].to_f / lead) * 100).round(1)}
  end

  # Lead time = created -> closed. Cycle time = first status change -> closed.
  # Both are measured from real timestamps; nothing is estimated.
  def cycle_time_stats
    closed = pbis.select { |pbi| pbi.closed_on }
    return {:lead_time => 0.0, :cycle_time => 0.0, :closed_count => 0} if closed.empty?
    lead_total = 0.0
    cycle_total = 0.0
    closed.each do |pbi|
      finished = pbi.closed_on
      started = pbi.created_on
      lead_total += (finished - started)
      first_work = first_work_on(pbi) || started
      cycle_total += (finished - first_work)
    end
    {:lead_time => (lead_total / closed.size / 86400.0).round(1),
     :cycle_time => (cycle_total / closed.size / 86400.0).round(1),
     :closed_count => closed.size}
  end

private

  def sprint_working_days
    non_working_days = Setting.non_working_week_days.collect { |day| (day == '7') ? 0 : day.to_i }
    return [] if sprint_start_date.nil? || sprint_end_date.nil?
    (sprint_start_date..sprint_end_date).reject do |day|
      non_working_days.include?(day.wday)
    end
  end

  def status_history
    @status_history ||= begin
      history = {}
      pbis.each do |pbi|
        events = []
        first_old_value = nil
        pbi.journals.order('created_on ASC').each do |journal|
          journal.details.each do |detail|
            next unless detail.property == 'attr' && detail.prop_key == 'status_id'
            next unless journal.created_on && detail.value
            first_old_value = detail.old_value.to_i if first_old_value.nil? && detail.old_value.present?
            events << [journal.created_on, detail.value.to_i]
          end
        end
        initial = first_old_value || pbi.status_id
        history[pbi.id] = {:initial => initial, :events => events}
      end
      history
    end
  end

  def status_history_status_ids(history)
    ids = history.values.collect { |entry| entry[:initial] }
    history.each_value { |entry| entry[:events].each { |event| ids << event[1] } }
    ids.compact.uniq
  end

  def status_at(entry, day)
    status = entry[:initial]
    entry[:events].each do |event|
      status = event[1] if event[0].to_date <= day
    end
    status
  end

  def first_work_on(pbi)
    pbi.journals.order('created_on ASC').each do |journal|
      journal.details.each do |detail|
        return journal.created_on if detail.property == 'attr' && detail.prop_key == 'status_id'
      end
    end
    nil
  end

  def sps_by_pbi_field(field_id, subfield_id, field, subfield, field_min, label_min)
    results = {}
    total = 0.0
    if User.current.allowed_to?(:view_sprint_stats, project)
      pbis.each do |pbi|
        pbi_story_points = pbi.story_points
        if pbi_story_points
          pbi_story_points = pbi_story_points.to_f
          if pbi_story_points > 0.0
            field_id_value = pbi.public_send(field_id)
            field_id_value = field_id_value.public_send(subfield_id) unless field_id_value.nil? or subfield_id.nil? or !(field_id_value.respond_to?(subfield_id))
            field_id_value = field_min unless field_min.nil? or (field_id_value > field_min)
            if !results.key?(field_id_value)
              field_value = pbi.public_send(field) unless !(pbi.respond_to?(field))
              field_value = field_value.public_send(subfield) unless field_value.nil? or subfield.nil? or !(field_value.respond_to?(subfield))
              field_value = label_min unless field_min.nil? or label_min.nil? or (field_value >= field_min)
              results[field_id_value] = {field => field_value, :total => 0.0}
            end
            results[field_id_value][:total] += pbi_story_points
            total += pbi_story_points
          end
        end
      end
      results.values.each do |result|
        result[:percentage] = ((result[:total] * 100.0) / total).round
      end
    end
    return results.values, total
  end

end
