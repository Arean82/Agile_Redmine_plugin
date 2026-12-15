# encoding: UTF-8

# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
require_dependency File.dirname(__FILE__) + '/lib/scrum/helper_hooks'
require_dependency File.dirname(__FILE__) + '/lib/scrum/view_hooks'
require_dependency File.dirname(__FILE__) + '/lib/scrum/pdf_export'
require_dependency File.dirname(__FILE__) + '/lib/scrum/cron_expression'
require_dependency File.dirname(__FILE__) + '/lib/scrum/csv_sanitizer'
require_dependency File.dirname(__FILE__) + '/lib/scrum/report_delivery_job'
require_dependency File.dirname(__FILE__) + '/lib/scrum/schedule_runner'
require_dependency File.dirname(__FILE__) + '/lib/scrum/scheduler_tick_job'
require_dependency File.dirname(__FILE__) + '/lib/scrum/scheduler_hook'
require_dependency File.dirname(__FILE__) + '/lib/scrum/sidekiq_ticker'
require_dependency File.dirname(__FILE__) + '/lib/scrum/webhook_delivery_job'
require_dependency File.dirname(__FILE__) + '/lib/scrum/sprint_board_actions'
require_dependency File.dirname(__FILE__) + '/lib/scrum/sprint_effort_planning'
require_dependency File.dirname(__FILE__) + '/lib/scrum/sprint_burndown'
require_dependency File.dirname(__FILE__) + '/lib/scrum/sprint_statistics'
require_dependency File.dirname(__FILE__) + '/lib/scrum/wbs_actions'
require_dependency File.dirname(__FILE__) + '/lib/scrum/wbs_rollup'
require_dependency File.dirname(__FILE__) + '/lib/scrum/blocker_escalator'

require_dependency File.dirname(__FILE__) + '/lib/scrum/practice_gate'
require_dependency File.dirname(__FILE__) + '/lib/scrum/patches'

# Applied immediately (Redmine loads plugins after the initial prepare pass, so
# to_prepare alone would leave the first request unpatched) and again on every
# class reload. Scrum::Patches.apply! is guarded per class, so repeats are no-ops.
Scrum::Patches.apply!
Rails.application.config.to_prepare { Scrum::Patches.apply! }

# The schedules run from the Sidekiq service. install! returns false when the
# deployment has no Sidekiq, in which case the page-load hook is the fallback.
Scrum::SidekiqTicker.install!

Redmine::Plugin.register :Agile_Redmine_plugin do
  name              'Agile Redmine plugin'
  author            'Arean Narrayan'
  description       'Methodology-neutral agile delivery for Redmine: Scrum, Kanban, Scrumban, Lean or XP per project — sprints and product backlog, Kanban boards with WIP limits and classes of service, board flow metrics, WBS, Agile Gantt with critical path, program and portfolio boards, retrospectives, planning poker, XP pairing and build status, Definition of Done, reports and webhooks'
  version           '1.4.0'
  url               'https://github.com/Arean82/Agile_Redmine_plugin'
  author_url        'https://github.com/Arean82'
  requires_redmine  :version_or_higher => '6.0.0'

  project_module    :scrum do
    permission      :manage_agile_methodology,
                {:agile_methodology => [:show, :update],
                 :agile_lean => [:update]},
                :require => :member
    permission      :manage_dod_items,
                {:agile_dod_items => [:show, :update],
                 :agile_dor_items => [:show, :update]},
                :require => :member
    permission      :log_pair_session,
                {:agile_pair_sessions => [:index, :create, :stop]},
                :require => :member
    permission      :manage_sprints,
                    {:sprints => [:new, :create, :edit, :update, :destroy, :edit_effort, :update_effort, :spillover]},
                    :require => :member
    permission      :view_sprint_board,
                    {:sprints => [:index, :show, :retrospective, :roadmap, :epics, :wbs, :board_check, :review],
                     :agile_retro_actions => [:index],
                     :agile_sprints => [:index, :show],
                     :agile_progress => [:show],
                     :agile_data => [:show],
                     :agile_issue_history => [:show],
                     :scrum => [:pbi_tasks],
                     :agile_xp => [:index, :pairing, :ci_history],
                     :agile_ci_statuses => [:index]}
    permission      :edit_sprint_board,
                    {:agile_sprints => [:create, :update, :destroy],
                     :agile_retro_actions => [:create, :update, :destroy],
                     :sprints => [:change_issue_status, :sort, :save_retrospective, :quick_note,
                                  :wbs_reparent, :wbs_create_child],
                     :scrum => [:change_story_points, :change_remaining_story_points,
                                :change_pending_effort, :change_assigned_to,
                                :new_pbi, :create_pbi, :edit_pbi, :update_pbi,
                                :new_task, :create_task, :edit_task, :update_task]},
                    :require => :member
    permission      :sort_sprint_board,
                    {:sprints => [:sort]},
                    :require => :member
    permission      :view_sprint_burndown,
                    {:sprints => [:burndown_index, :burndown, :burndown_data]}
    permission      :view_sprint_stats, {:sprints => [:stats_index, :stats, :user_stats]}
    permission      :view_sprint_stats_by_member, {}
    permission      :view_product_backlog,
                    {:product_backlog => [:index, :show, :check_dependencies, :wbs]}
    permission      :edit_product_backlog,
                    {:product_backlog => [:new_pbi, :create_pbi, :wbs_reparent, :wbs_create_child],
                     :scrum => [:edit_pbi, :update_pbi, :poker_vote, :poker_reveal, :poker_commit]},
                    :require => :member
    permission      :sort_product_backlog,
                    {:product_backlog => [:sort],
                     :scrum => [:move_pbi]},
                    :require => :member
    permission      :view_product_backlog_burndown,
                    {:product_backlog => [:burndown]}
    permission      :view_release_plan,
                    {:product_backlog => [:release_plan],
                     :agile_version_burndown => [:show]}
    permission      :view_scrum_stats,
                    {:scrum => [:stats]}
    permission      :view_pending_effort,
                    {}
    permission      :edit_pending_effort,
                    {:scrum => [:change_pending_effort, :change_pending_efforts,
                                :change_story_points, :change_remaining_story_points]},
                    :require => :member
    permission      :view_remaining_story_points,
                    {}
    permission      :edit_remaining_story_points,
                    {:scrum => [:change_remaining_story_points]},
                    :require => :member
  end

  project_module    :wbs do
    permission      :view_wbs, {:agile_wbs => [:index]}, :read => true
    permission      :edit_wbs, {:agile_wbs => [:reparent, :create_child]}, :require => :member
  end

  project_module    :agile_gantt do
    permission      :view_agile_gantt, {:agile_gantt => [:index, :data]}, :read => true
    permission      :edit_agile_gantt,
                    {:agile_gantt => [:reschedule, :reschedule_preview, :undo_reschedule,
                                      :create_baseline, :destroy_baseline]},
                    :require => :member
  end

  project_module    :kanban do
    permission      :view_kanban,
                    {:agile_kanban => [:index],
                     :agile_kanban_boards => [:index, :show, :flow],
                     :agile_lean => [:index, :value_stream]}, :read => true
    permission      :edit_kanban,
                    {:agile_kanban => [:move],
                     :agile_kanban_boards => [:create, :update, :destroy,
                                              :create_column, :update_column, :destroy_column]},
                    :require => :member
  end

  menu              :account_menu, :scrum_reports, {:controller => :scrum_reports, :action => :show},
                    :caption => :label_my_scrum_reports, :after => :my_account, :if => Proc.new { User.current.logged? }
  # One Agile entry, reachable from the top menu, the account menu or the
  # administration menu. The hub it opens links every global and project board.
  agile_menu_positions = {
    :top_menu => { :after => :projects },
    :account_menu => { :after => :my_account },
    :admin_menu => { :after => :users }
  }
  agile_menu_positions.each do |menu_name, position|
    options = {
      :caption => Proc.new { |_project| Scrum::Setting.agile_menu_caption.presence || I18n.t(:label_agile_global) },
      :html => { :class => 'scrum-agile-menu' },
      :icon => 'agile',
      :plugin => :Agile_Redmine_plugin,
      :if => Proc.new {
        User.current.logged? &&
          Scrum::Setting.enable_global_agile &&
          Scrum::Setting.agile_menu_location == menu_name.to_s &&
          (menu_name != :admin_menu || User.current.admin?)
      }
    }
    options.merge!(position)
    menu menu_name,
         :"agile_overview_#{menu_name}_icon",
         { :controller => :agile_overview, :action => :index },
         options
  end

  menu              :project_menu, :product_backlog, {:controller => :product_backlog, :action => :index},
                    :caption => :label_menu_product_backlog, :after => :activity, :param => :project_id,
                    :if => Proc.new {|project| ::AgileMethodologyProfile.practice?(project, :backlog)}
  menu              :project_menu, :sprint, {:controller => :sprints, :action => :index},
                    :caption => :label_menu_sprint, :after => :activity, :param => :project_id,
                    :if => Proc.new {|project| ::AgileMethodologyProfile.practice?(project, :sprints)}
  menu              :project_menu, :agile_wbs, {:controller => :agile_wbs, :action => :index},
                    :caption => :label_wbs, :after => :sprint, :param => :project_id
  menu              :project_menu, :agile_gantt, {:controller => :agile_gantt, :action => :index},
                    :caption => :label_agile_gantt, :after => :agile_wbs, :param => :project_id
  menu              :project_menu, :agile_kanban, {:controller => :agile_kanban, :action => :index},
                    :caption => :label_agile_kanban, :after => :agile_gantt, :param => :project_id,
                    :if => Proc.new {|project| ::AgileMethodologyProfile.practice?(project, :boards)}
  menu              :project_menu, :agile_lean, {:controller => :agile_lean, :action => :index},
                    :caption => :label_agile_lean, :after => :agile_kanban, :param => :project_id,
                    :if => Proc.new {|project| ::AgileMethodologyProfile.practice?(project, :flow_efficiency)}
  menu              :project_menu, :agile_xp, {:controller => :agile_xp, :action => :index},
                    :caption => :label_agile_xp, :after => :agile_lean, :param => :project_id,
                    :if => Proc.new {|project| ::AgileMethodologyProfile.practice?(project, :pairing)}

  settings          :default => {:create_journal_on_pbi_position_change => '0',
                                 :class_of_service_custom_field_id => nil,
                                 :column_policies => {},
                                 :gantt_holiday_dates => [],
                                 :doer_color => 'post-it-color-5',
                                 :pbi_status_ids => [],
                                 :pbi_tracker_ids => [],
                                 :spike_tracker_ids => [],
                                 :refactor_tracker_ids => [],
                                 :reviewer_color => 'post-it-color-3',
                                 :doer_reviewer_postit_user_field_id => nil,
                                 :story_points_custom_field_id => nil,
                                 :blocked_custom_field_id => nil,
                                 :simple_pbi_custom_field_id => nil,
                                 :task_status_ids => [],
                                 :task_tracker_ids => [],
                                 :auto_update_pbi_status => '1',
                                 :closed_pbi_status_id => nil,
                                 :clear_new_tasks_assignee => '1',
                                 :verification_activity_ids => [],
                                 :inherit_pbi_attributes => '1',
                                 :postit_size => 'small',
                                 :random_posit_rotation => '1',
                                 :render_position_on_pbi => '0',
                                 :render_category_on_pbi => '1',
                                 :render_version_on_pbi => '1',
                                 :render_author_on_pbi => '1',
                                 :render_assigned_to_on_pbi => '0',
                                 :render_updated_on_pbi => '0',
                                 :check_dependencies_on_pbi_sorting => '0',
                                 :product_burndown_sprints => '4',
                                 :render_pbis_speed => '1',
                                 :render_tasks_speed => '1',
                                 :lowest_speed => 70,
                                 :low_speed => 80,
                                 :high_speed => 140,
                                 :render_plugin_tips => '1',
                                 :sprint_burndown_day_zero => '1',
                                 :pbi_is_closed_if_tasks_are_closed => '0',
                                 :show_project_totals_on_sprint => '0',
                                 :show_project_totals_on_backlog => '0',
                                 :use_remaining_story_points => '0',
                                 :product_burndown_extra_sprints => 3,
                                 :default_sprint_name => 'Sprint 1',
                                 :default_sprint_days => 10,
                                 :default_sprint_shared => '1',
                                 :spillover_mode => 'manual',
                                 :spillover_target => 'next_sprint',
                                 :notify_on_sprint_completed => '0',
                                 :monthly_report_enabled => '0',
                                 :monthly_report_receivers => '',
                                 :webhook_url => '',
                                 :dod_enforce => '0',
                                 :show_scope_creep => '0',
                                 :wip_limits => {},
                                 :blocker_escalation_days => 3,
                                 :blocker_escalation_email => '0',
                                 :agile_menu_location => 'top_menu',
                                 :agile_menu_caption => '',
                                 :enable_global_agile => '0',
                                 :enable_global_board => '0',
                                 :wip_limit => 6,
                                 :wip_limit_policy => 'warn',
                                 :sprint_overdue_action => 'notify',
                                 :sprint_due_reminder_days => 1,
                                 :board_poll_interval_seconds => 0,
                                 :ci_gate_closing => '0',
                                 :allow_sprint_overlap => '1',
                                 :project_progress_method => 'story_points',
                                 :project_progress_include_subtasks => '0',
                                 :project_progress_show_in_sidebar => '1',
                                 :auto_create_next_sprint => '0',
                                 :mcp_enabled => '0',
                                 :mcp_token => '',
                                 :max_report_deliveries => '200',
                                 :scheduler_interval_seconds => '60',
                                 :webhook_secret => '',
                                 :ci_token => ''},
                    :partial => 'settings/scrum_settings'
end
