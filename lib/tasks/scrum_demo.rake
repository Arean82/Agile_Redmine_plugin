# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Demo data for trying the plugin: one project with every Agile module enabled, a
# product backlog, several sprints (closed and open) with real history, a named
# Kanban board, dependencies, efforts and a retrospective. Everything it creates
# lives inside a single project, and removal deletes exactly that project.
#
#   bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:create
# The sprints carry a sprint goal (the board shows it above the columns).
#   bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:status
#   bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:remove
#
# The identifier is configurable: DEMO_PROJECT=demo2 DEMO_PROJECT_NAME="Demo two".
namespace :redmine do
  namespace :plugins do
    namespace :Agile_Redmine_plugin do
      namespace :demo do
        def demo_view_name
          'Demo: expedite first'
        end

        def demo_identifier
          value = ENV['DEMO_PROJECT'].to_s
          value.empty? ? 'agile-demo' : value
        end

        def demo_name
          value = ENV['DEMO_PROJECT_NAME'].to_s
          value.empty? ? 'Agile Demo' : value
        end

        def demo_project
          Project.find_by(:identifier => demo_identifier)
        end

        # Pairs of the project's sprints whose date ranges overlap; 0 when none do.
        def demo_overlapping_pairs(project)
          rows = Sprint.where(:project_id => project.id, :is_product_backlog => false).to_a
          pairs = 0
          rows.combination(2) do |left, right|
            next if left.sprint_start_date.nil? || right.sprint_start_date.nil?

            overlap = left.sprint_start_date <= right.sprint_end_date &&
                      right.sprint_start_date <= left.sprint_end_date
            pairs += 1 if overlap
          end
          pairs
        end

        def say(message)
          puts "[scrum demo] #{message}"
        end

        # A rollback (NAME=<id> VERSION=0) drops the plugin tables. Answer with a
        # clear instruction instead of a database error.
        def plugin_tables_present?
          required = %w[sprints sprint_efforts pending_efforts scrum_boards scrum_board_queries
                        agile_demo_setting_snapshots agile_methodology_profiles agile_lean_settings
                        agile_dod_items agile_dod_checks agile_pair_sessions agile_ci_statuses]
          missing = required.reject { |table| ActiveRecord::Base.connection.table_exists?(table) }
          return true if missing.empty?

          say "plugin tables are missing (#{missing.join(', ')}): the plugin is not installed"
          say 'run: bundle exec rake redmine:plugins:migrate RAILS_ENV=production'
          false
        end

        def demo_pbi_tracker(project)
          configured = Scrum::Setting.pbi_tracker_ids
          chosen = configured.map { |id| project.trackers.detect { |tracker| tracker.id == id.to_i } }.compact.first
          chosen || project.trackers.first || Tracker.sorted.first
        end

        def demo_task_tracker(project, exclude)
          others = project.trackers.reject { |tracker| tracker.id == exclude&.id }
          others.first || Tracker.sorted.detect { |tracker| tracker.id != exclude&.id }
        end

        def demo_status(closed)
          IssueStatus.where(:is_closed => closed).order(:position).first
        end

        def demo_priority
          IssuePriority.default_or_middle || IssuePriority.active.first
        end

        def demo_second_open_status(open_status)
          IssueStatus.where(:is_closed => false).order(:position)
                     .detect { |status| status.id != open_status.id }
        end

        # Moves an issue to another status through a journal, backdated, so the
        # Lean metrics see a queue stage and a working stage instead of a status
        # that was closed from birth.
        def move_with_history(issue, new_status, at, author)
          issue.reload
          issue.init_journal(author)
          issue.status = new_status
          issue.save!
          journal = issue.journals.order(:id).last
          journal.update_columns(:created_on => at) if journal
          issue
        end

        def assign_story_points(issue, points)
          assign_custom_value(issue, Scrum::Setting.story_points_custom_field_id, points.to_s)
        end

        # The plugin reads story points, class of service and the blocked flag from
        # custom fields, so the demo writes them through the same field ids the
        # settings hold instead of assuming one particular custom field.
        def assign_custom_value(issue, field_id, value)
          return if field_id.nil? || field_id.to_s.empty? || issue.nil?

          custom_value = issue.reload.custom_value_for(field_id)
          return if custom_value.nil?

          custom_value.value = value
          issue.save(:validate => false)
        end

        # Closes an issue through a journal entry and backdates it inside the
        # sprint window, so burndown, CFD and cycle time have real history to
        # read instead of a status that was closed from birth.
        def close_with_history(issue, closed_status, closed_at, author)
          # Creating a child recalculates its parent through a separate Issue
          # instance (Issue#recalculate_attributes_for), which bumps the parent's
          # lock_version, so the caller's object is stale by the time it is closed.
          issue.reload
          issue.init_journal(author)
          issue.status = closed_status
          issue.done_ratio = 100
          issue.save!
          journal = issue.journals.order(:id).last
          journal.update_columns(:created_on => closed_at) if journal
          issue.update_columns(:created_on => closed_at - 3.days, :closed_on => closed_at)
          issue
        end

        desc 'Create the demo project with sprints, PBIs, tasks, a Kanban board and dependencies'
        task :create => :environment do
          next unless plugin_tables_present?

          if demo_project
            say "project '#{demo_identifier}' already exists - run demo:remove first, or set DEMO_PROJECT"
            next
          end

          author = User.where(:admin => true).order(:id).first
          if author.nil?
            say 'no administrator found; create one before running the demo'
            next
          end

          previous_user = User.current
          User.current = author

          # Declared outside the transaction: a block-local variable would be gone
          # by the time the summary below prints.
          project = nil
          sprints = []
          pbi_count = 0
          task_count = 0
          demo_technical_issues = 0

          # Everything below runs in one transaction: a partial demo is worse than
          # none, because the project row would block the next run.
          begin
            ActiveRecord::Base.transaction do
              project = Project.new(:name => demo_name, :identifier => demo_identifier,
                                    :description => 'Demo data from redmine:plugins:Agile_Redmine_plugin:demo:create',
                                    :is_public => false)
              project.enabled_module_names = %w(scrum wbs agile_gantt kanban)
              project.save!
              Tracker.sorted.limit(4).each do |tracker|
                project.trackers << tracker unless project.trackers.include?(tracker)
              end
              project.reload

              # A private project with no members is invisible and has no assignee,
              # no efforts and an empty Members tab, so the demo adds the author as
              # manager and up to three active users as developers.
              manager_role = Role.givable.order(:id).detect { |role| role.permissions.include?(:edit_project) } ||
                             Role.givable.order(:id).first
              developer_role = Role.givable.order(:id).detect { |role| role.permissions.include?(:view_issues) } ||
                               manager_role
              demo_members = [author] + User.where(:status => 1).where.not(:id => author.id).order(:id).limit(3).to_a
              demo_members.each_with_index do |user, index|
                role = index.zero? ? manager_role : developer_role
                next if role.nil?

                Member.create!(:project => project, :user => user, :role_ids => [role.id])
              end
              project.reload

              pbi_tracker = demo_pbi_tracker(project)
              task_tracker = demo_task_tracker(project, pbi_tracker)
              open_status = demo_status(false)
              closed_status = demo_status(true)
              priority = demo_priority
              assignee = project.members.first&.user
              today = Date.today

              backlog = Sprint.create!(:name => 'Product backlog', :project => project, :user => author,
                                       :is_product_backlog => true, :status => 'open')

              goals = ['Ship the board and backlog', 'Close the reporting gaps',
                       'Deliver the sprint goal widget']
              [6, 4].each_with_index do |weeks_ago, index|
                start_date = today - (weeks_ago * 7)
                sprints << Sprint.create!(:name => "Demo sprint #{index + 1}", :project => project,
                                          :user => author, :status => 'closed',
                                          :sprint_start_date => start_date,
                                          :sprint_end_date => start_date + 9,
                                          :scope_locked => true,
                                          :sprint_goal => goals[index],
                                          :description => 'Completed sprint with history')
              end
              current_start = today - 2
              sprints << Sprint.create!(:name => "Demo sprint #{sprints.size + 1}", :project => project,
                                        :user => author, :status => 'open',
                                        :sprint_start_date => current_start,
                                        :sprint_end_date => current_start + 12,
                                        :sprint_goal => goals[sprints.size],
                                        :description => 'Sprint in flight')

              # A planned sprint that overlaps the one in flight, so the overlap
              # rule is visible: allowed while allow_sprint_overlap is on (the
              # default), refused when an administrator switched it off.
              if Scrum::Setting.allow_sprint_overlap
                sprints << Sprint.create!(:name => "Demo sprint #{sprints.size + 1} (planned)",
                                          :project => project, :user => author, :status => 'open',
                                          :sprint_start_date => current_start + 10,
                                          :sprint_end_date => current_start + 19,
                                          :description => 'Planned sprint, overlapping the one in flight')
              end

              # Efforts are per day, not per sprint: one row per member per working
              # day, which is what the capacity screen and the effort charts read.
              project.members.each do |member|
                sprints.each do |sprint|
                  (sprint.sprint_start_date..sprint.sprint_end_date).each do |day|
                    next if day.saturday? || day.sunday?

                    SprintEffort.create!(:sprint => sprint, :user_id => member.user_id,
                                         :date => day, :effort => 6)
                  end
                end
              end

              working_status = demo_second_open_status(open_status)
              closed_pbis = []
              open_pbis = []

              sprints.each_with_index do |sprint, sprint_index|
                closed_sprint = sprint.status == 'closed'
                3.times do |pbi_index|
                  pbi = Issue.new(:project => project)
                  pbi.tracker = pbi_tracker
                  pbi.author = author
                  pbi.subject = "Demo PBI #{sprint_index + 1}.#{pbi_index + 1}"
                  pbi.description = 'Seeded by the Scrum demo task'
                  pbi.status = open_status
                  pbi.priority = priority
                  pbi.assigned_to = assignee
                  pbi.start_date = sprint.sprint_start_date
                  pbi.due_date = sprint.sprint_end_date
                  pbi.estimated_hours = 16
                  pbi.sprint_id = sprint.id
                  pbi.save!
                  assign_story_points(pbi, [3, 5, 8][pbi_index])
                  pbi_count += 1

                  2.times do |task_index|
                    task = Issue.new(:project => project)
                    task.tracker = task_tracker
                    task.author = author
                    task.subject = "Task #{sprint_index + 1}.#{pbi_index + 1}.#{task_index + 1}"
                    task.status = open_status
                    task.priority = priority
                    task.assigned_to = assignee
                    task.estimated_hours = 6
                    task.parent_issue_id = pbi.id
                    task.sprint_id = sprint.id
                    task.save!
                    task_count += 1

                    if closed_sprint
                      close_with_history(task, closed_status,
                                         sprint.sprint_start_date + 4 + task_index,
                                         author)
                    else
                      2.times do |day|
                        PendingEffort.create!(:issue_id => task.id,
                                              :date => sprint.sprint_start_date + day,
                                              :effort => 6 - day)
                      end
                    end
                  end

                  if closed_sprint
                    move_with_history(pbi, working_status, sprint.sprint_end_date - 2, author) if working_status
                    close_with_history(pbi, closed_status, sprint.sprint_end_date, author)
                    closed_pbis << pbi
                  else
                    open_pbis << pbi
                  end
                end

                next unless closed_sprint

                AgileRetroAction.create!(:sprint_id => sprint.id, :project_id => project.id,
                                         :description => 'Split the carry-over task before the next sprint',
                                         :owner_id => author.id, :due_date => sprint.sprint_end_date + 7)
                AgileRetroAction.create!(:sprint_id => sprint.id, :project_id => project.id,
                                         :description => 'Keep the board inside its WIP limit',
                                         :owner_id => author.id, :done_on => sprint.sprint_end_date + 3)
                SprintRetrospective.record!(sprint.id,
                                            { :went_well => 'Demo: the board stayed inside its WIP limit.',
                                              :didnt_go_well => 'Demo: one task was carried over.',
                                              :action_items => 'Demo: split the carry-over task next time.' },
                                            author)
              end

              8.times do |index|
                pbi = Issue.new(:project => project)
                pbi.tracker = pbi_tracker
                pbi.author = author
                pbi.subject = "Backlog PBI #{index + 1}"
                pbi.status = open_status
                pbi.priority = priority
                pbi.estimated_hours = 8
                pbi.sprint_id = backlog.id
                pbi.save!
                assign_story_points(pbi, [2, 3, 5, 8][index % 4])
                pbi_count += 1
              end

              open_sprint = sprints.last
              chain = open_sprint.issues.select { |issue| issue.tracker_id == pbi_tracker.id }.sort_by(&:id)
              if chain.size >= 2
                IssueRelation.create!(:issue_from => chain[0], :issue_to => chain[1],
                                      :relation_type => 'precedes')
                if chain.size >= 3
                  IssueRelation.create!(:issue_from => chain[1], :issue_to => chain[2],
                                        :relation_type => 'precedes')
                end
              end

              [['Spike: investigate the demo export', Scrum::Setting.spike_tracker_ids],
               ['Refactor: simplify the demo importer', Scrum::Setting.refactor_tracker_ids]].each do |subject, tracker_ids|
                tracker = project.trackers.detect { |candidate| tracker_ids.include?(candidate.id) }
                next if tracker.nil?

                issue = Issue.new(:project => project)
                issue.tracker = tracker
                issue.author = author
                issue.subject = subject
                issue.status = open_status
                issue.priority = priority
                issue.assigned_to = assignee
                issue.estimated_hours = 4
                issue.sprint_id = open_sprint.id
                issue.save!
                demo_technical_issues += 1
              end

              board = ScrumBoard.create!(:project => project, :name => 'Demo delivery board', :position => 1)
              IssueStatus.sorted.first(4).each_with_index do |status, index|
                ScrumBoardColumn.create!(:scrum_board => board, :status_id => status.id, :position => index,
                                         :wip_limit => index.zero? ? nil : 3,
                                         :policy => index == 1 ? 'Pull only when the previous column is clear' : nil,
                                         :stage_type => index.zero? ? 'waiting' : 'working')
              end

              # Lean settings and the newer artefacts, so the Lean, DoD, pairing
              # and build-status surfaces have data instead of zeros.
              AgileLeanSetting.create!(:project => project, :flow_efficiency_target => 60)
              AgileDorItem.create!(:project => project, :label => 'Acceptance criteria written', :position => 1, :required => true)
              AgileDorItem.create!(:project => project, :label => 'Story points estimated', :position => 2, :required => false)
              AgileDodItem.create!(:project => project, :label => 'Tests pass', :position => 1, :required => true)
              AgileDodItem.create!(:project => project, :label => 'Code reviewed', :position => 2, :required => false)
              if closed_pbis.any?
                ticked = closed_pbis.first
                AgileDodItem.where(:project_id => project.id).each do |item|
                  AgileDodCheck.create!(:issue_id => ticked.id, :agile_dod_item_id => item.id,
                                        :checked_by_id => author.id, :checked_on => Time.current)
                end
              end

              # Pairing needs two different people: on a fresh installation the
              # administrator is the only user, so the sessions are skipped instead
              # of failing the whole demo on the driver != navigator rule.
              pairing_issue = open_pbis.first || closed_pbis.first
              navigator = User.where(:status => 1).where.not(:id => author.id).order(:id).first
              if pairing_issue && navigator
                AgilePairSession.create!(:issue_id => pairing_issue.id, :driver_id => author.id,
                                         :navigator_id => navigator.id, :started_at => Time.current - 2.hours,
                                         :created_by_id => author.id)
                AgilePairSession.create!(:issue_id => pairing_issue.id, :driver_id => author.id,
                                         :navigator_id => navigator.id, :started_at => 1.day.ago,
                                         :ended_at => 1.day.ago + 90.minutes, :created_by_id => author.id)
                AgilePairSession.create!(:issue_id => pairing_issue.id, :driver_id => navigator.id,
                                         :navigator_id => author.id, :started_at => 2.days.ago,
                                         :ended_at => 2.days.ago + 45.minutes, :created_by_id => author.id)
              end

              if closed_pbis.any?
                AgileCiStatus.record!(closed_pbis.first.id, 'passed', 'demo-1a2b3c',
                                      'https://ci.example.com/builds/demo-1', Time.current - 1.day)
              end
              if open_pbis.any?
                AgileCiStatus.record!(open_pbis.first.id, 'failed', 'demo-4d5e6f',
                                      'https://ci.example.com/builds/demo-2', Time.current - 2.hours)
              end

              # Preset plus extras: the Scrum cadence with the Lean and XP practices
              # turned on, so every dashboard the demo ships data for stays reachable.
              AgileMethodologyProfile.create!(:project_id => project.id, :methodology => 'scrum',
                                              :extra_practices => %w(flow_efficiency wait_times wip_age
                                                                     rework value_stream pairing ci_status))

              service_field_id = Scrum::Setting.class_of_service_custom_field_id
              if service_field_id.present? && open_pbis.any?
                assign_custom_value(open_pbis.first, service_field_id, 'Expedite')
                assign_custom_value(open_pbis[1], service_field_id, 'Fixed date') if open_pbis[1]
              end
              blocked_field_id = Scrum::Setting.blocked_custom_field_id
              if blocked_field_id.present? && open_pbis.any?
                blocked_task = Issue.where(:project_id => project.id, :parent_id => open_pbis.first.id)
                                    .order(:id).first
                assign_custom_value(blocked_task, blocked_field_id, '1')
              end

              view = ScrumBoardQuery.new(:user => author, :name => demo_view_name)
              view.filters = { 'swimlane' => 'assignee' }
              view.color_rules = [{ 'field' => 'class_of_service', 'value' => 'expedite',
                                    'color' => '#ef4444' }]
              view.save!
            end
          rescue StandardError => e
            User.current = previous_user
            say "demo:create failed and was rolled back: #{e.class}: #{e.message}"
            say 'nothing was created; fix the cause and run the task again'
            next
          end

          User.current = previous_user

          say "project      : #{project.name} (#{project.identifier})"
          say "members      : #{project.members.count} (the author as manager, up to three users as developers)"
          say "sprints      : #{sprints.size} (2 closed, 1 open) plus a product backlog"
          say "PBIs / tasks : #{pbi_count} / #{task_count}"
          say 'boards       : 1 named Kanban board with 4 columns, WIP limits and a queue column'
          demo_issue_ids = Issue.where(:project_id => project.id).select(:id)
          say "lean         : target 60%, 2 DoD lines, " \
              "#{AgilePairSession.where(:issue_id => demo_issue_ids).count} pairing session(s), " \
              "#{AgileCiStatus.where(:issue_id => demo_issue_ids).count} build state(s)"
          say 'methodology  : scrum preset plus the Lean and XP extras'
          say 'board data   : class of service on two PBIs, one blocked task'
          say "xp           : #{demo_technical_issues} technical-work issues (spike / refactor) in the open sprint"
          say "open it at   : /projects/#{project.identifier}"
          say 'remove with  : bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:remove'
        end

        desc 'Show what the demo task created'
        task :status => :environment do
          next unless plugin_tables_present?

          project = demo_project
          if project.nil?
            say "no demo project '#{demo_identifier}' - nothing to report"
            next
          end

          sprints = Sprint.where(:project_id => project.id)
          say "project  : #{project.name} (#{project.identifier})"
          say "members  : #{Member.where(:project_id => project.id).count}"
          say "sprints  : #{sprints.count} (#{sprints.where(:status => 'closed').count} closed, " \
              "#{sprints.where(:scope_locked => true).count} scope locked)"
          say "goals    : #{sprints.where.not(:sprint_goal => [nil, '']).count} sprint(s) with a goal, " \
              "cadence auto-create #{Scrum::Setting.auto_create_next_sprint ? 'on' : 'off'}"
          say "overlap  : #{demo_overlapping_pairs(project)} overlapping pair(s), allow_sprint_overlap " \
              "#{Scrum::Setting.allow_sprint_overlap ? 'on' : 'off'}"
          say "issues   : #{Issue.where(:project_id => project.id).count}"
          say "boards   : #{ScrumBoard.where(:project_id => project.id).count}"
          queue_columns = ScrumBoardColumn.where(:scrum_board_id => ScrumBoard.where(:project_id => project.id).select(:id),
                                                 :stage_type => 'waiting').count
          issue_ids = Issue.where(:project_id => project.id).select(:id)
          say "lean     : target #{AgileLeanSetting.target_for(project)}, queue columns #{queue_columns}, " \
              "methodology #{AgileMethodologyProfile.methodology_for(project) || 'not set'}"
          say "ready    : DoR lines #{AgileDorItem.where(:project_id => project.id).count}"
          say "retro    : action items #{AgileRetroAction.where(:project_id => project.id).count} " \
              "(#{AgileRetroAction.where(:project_id => project.id).where.not(:done_on => nil).count} done)"
          say "quality  : DoD lines #{AgileDodItem.where(:project_id => project.id).count}, " \
              "pairing sessions #{AgilePairSession.where(:issue_id => issue_ids).count}, " \
              "build states #{AgileCiStatus.where(:issue_id => issue_ids).count}"
          profile = AgileMethodologyProfile.for_project(project)
          say "practices: #{(profile ? profile.practices.join(', ') : 'every practice (no profile)')}"
          blocked_count = Scrum::Setting.blocked_custom_field_id.present? ? Issue.where(:project_id => project.id)
            .select { |issue| issue.scrum_blocked_value? }.size : 0
          service_count = Scrum::Setting.class_of_service_custom_field_id.present? ? Issue.where(:project_id => project.id)
            .select { |issue| issue.scrum_class_of_service != 'standard' }.size : 0
          say "board    : blocked issues #{blocked_count}, non-standard class of service #{service_count}" 
          tracker_ids = Scrum::Setting.spike_tracker_ids + Scrum::Setting.refactor_tracker_ids
          technical = tracker_ids.any? ? Issue.where(:project_id => project.id, :tracker_id => tracker_ids).count : 0
          say "xp       : technical-work issues #{technical} (spike tracker #{Scrum::Setting.spike_tracker_ids.inspect}, " \
              "refactor tracker #{Scrum::Setting.refactor_tracker_ids.inspect})"
          say "settings : #{AgileDemoSettingSnapshot.current ? 'configured by demo:configure' : 'not configured by the demo'}"
          say 'removal would delete exactly this project and its data'
        end

        desc 'Remove the demo project and everything the demo created'
        task :remove => :environment do
          next unless plugin_tables_present?

          project = demo_project
          if project.nil?
            say "no demo project '#{demo_identifier}' - nothing to remove"
            next
          end

          issue_ids = Issue.where(:project_id => project.id).select(:id)
          counts = { :members => Member.where(:project_id => project.id).count,
                     :issues => Issue.where(:project_id => project.id).count,
                     :sprints => Sprint.where(:project_id => project.id).count,
                     :boards => ScrumBoard.where(:project_id => project.id).count,
                     :lean_settings => AgileLeanSetting.where(:project_id => project.id).count,
                     :dod_items => AgileDodItem.where(:project_id => project.id).count,
                     :retro_actions => AgileRetroAction.where(:project_id => project.id).count,
                     :dor_items => AgileDorItem.where(:project_id => project.id).count,
                     :pairing_sessions => AgilePairSession.where(:issue_id => issue_ids).count,
                     :ci_statuses => AgileCiStatus.where(:issue_id => issue_ids).count }

          ScrumPortfolioOrder.where(:project_id => project.id).delete_all
          # Saved views belong to a user, so remove only the one the demo created.
          demo_author = User.where(:admin => true).order(:id).first
          ScrumBoardQuery.where(:name => demo_view_name, :user_id => demo_author&.id).delete_all
          project.destroy

          say "removed  : #{counts.inspect}"
          say "remaining: #{demo_project.nil? ? 'none' : demo_project.identifier}"
        end

        # The plugin settings are installation-wide, so demo:configure snapshots
        # them first and demo:unconfigure writes the snapshot back. Without that
        # pair, configuring them for a demo would silently reconfigure real projects.
        desc 'Configure the plugin settings the demo needs, remembering the previous values'
        task :configure => :environment do
          next unless plugin_tables_present?

          if AgileDemoSettingSnapshot.current
            say 'demo settings are already configured - run demo:unconfigure first'
            next
          end

          trackers = Tracker.sorted.to_a
          if trackers.empty?
            say 'no trackers found; create at least one tracker before configuring the demo'
            next
          end

          open_statuses = IssueStatus.where(:is_closed => false).order(:position).to_a
          if open_statuses.empty?
            say 'no open issue status found; the sprint board needs at least one'
            next
          end

          before = Setting.plugin_Agile_Redmine_plugin || {}
          previous = {}
          AgileDemoSettingSnapshot::SETTING_KEYS.each do |key|
            previous[key] = before[key] if before.key?(key)
          end

          created_field_ids = []
          # An issue custom field is only readable on an issue when it is attached to
          # that issue's tracker (Issue#available_custom_fields intersects the
          # tracker's fields), so every demo field is created for all trackers.
          all_tracker_ids = Tracker.pluck(:id)
          field = IssueCustomField.where(:name => 'Story points', :field_format => 'int').first
          if field.nil?
            field = IssueCustomField.create!(:name => 'Story points', :field_format => 'int',
                                             :is_for_all => true, :is_filter => true,
                                             :tracker_ids => all_tracker_ids)
            created_field_ids << field.id
          end

          service_field = IssueCustomField.where(:name => 'Class of service', :field_format => 'list').first
          if service_field.nil?
            service_field = IssueCustomField.create!(:name => 'Class of service', :field_format => 'list',
                                                     :possible_values => ['Expedite', 'Standard', 'Fixed date', 'Intangible'],
                                                     :is_for_all => true, :is_filter => true,
                                                     :tracker_ids => all_tracker_ids)
            created_field_ids << service_field.id
          end
          blocked_field = IssueCustomField.where(:name => 'Blocked', :field_format => 'bool').first
          if blocked_field.nil?
            blocked_field = IssueCustomField.create!(:name => 'Blocked', :field_format => 'bool',
                                                     :is_for_all => true, :is_filter => true,
                                                     :tracker_ids => all_tracker_ids)
            created_field_ids << blocked_field.id
          end

          applied = {
            'story_points_custom_field_id' => field.id,
            'class_of_service_custom_field_id' => service_field.id,
            'blocked_custom_field_id' => blocked_field.id,
            'pbi_tracker_ids' => [trackers.first.id],
            'task_tracker_ids' => [(trackers[1] || trackers.first).id],
            'task_status_ids' => open_statuses.map(&:id),
            'pbi_status_ids' => open_statuses.map(&:id)
          }
          # A third and fourth tracker, when the installation has them, become the
          # demo's spike and refactor trackers so the XP technical-work figures
          # have data.
          applied['spike_tracker_ids'] = [trackers[2].id] if trackers[2]
          applied['refactor_tracker_ids'] = [trackers[3].id] if trackers[3]

          Setting.plugin_Agile_Redmine_plugin = before.merge(applied)
          AgileDemoSettingSnapshot.record!(previous, applied, created_field_ids)

          say "story points field : #{field.name} (##{field.id}#{created_field_ids.include?(field.id) ? ', created now' : ', already existed'})"
          say "class of service   : #{service_field.name} (##{service_field.id}, " \
              "options #{service_field.possible_values.join(', ')})"
          say "blocked field      : #{blocked_field.name} (##{blocked_field.id})"
          say "PBI tracker       : #{trackers.first.name}"
          say "task tracker      : #{(trackers[1] || trackers.first).name}"
          say "spike tracker     : #{trackers[2] ? trackers[2].name : 'none available (needs a third tracker)'}"
          say "refactor tracker  : #{trackers[3] ? trackers[3].name : 'none available (needs a fourth tracker)'}"
          say "statuses          : #{open_statuses.map(&:name).join(', ')}"
          say 'undo with         : bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:unconfigure'
        end

        desc 'Restore the plugin settings demo:configure changed'
        task :unconfigure => :environment do
          next unless plugin_tables_present?

          snapshot = AgileDemoSettingSnapshot.current
          if snapshot.nil?
            say 'no demo settings configured - nothing to restore'
            next
          end

          current = Setting.plugin_Agile_Redmine_plugin || {}
          restored, kept = AgileDemoSettingSnapshot.plan_restore(current, snapshot.previous, snapshot.applied)
          Setting.plugin_Agile_Redmine_plugin = restored

          say "restored : #{(AgileDemoSettingSnapshot::SETTING_KEYS - kept).join(', ')}"
          unless kept.empty?
            say "kept     : #{kept.join(', ')} (changed since the demo was configured)"
          end

          snapshot.created_field_ids.each do |field_id|
            field = IssueCustomField.find_by(:id => field_id)
            next if field.nil? || CustomValue.where(:custom_field_id => field_id).exists?

            say "deleted  : #{field.name} (##{field_id})"
            field.destroy
          end

          snapshot.destroy
        end
      end
    end
  end
end
