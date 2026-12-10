# encoding: UTF-8

# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>
# Portions copyright (c) Emilio González Montaña (original redmine-plugin-scrum).
# Licence: MIT - see license.txt at the plugin root for the full text.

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

require_dependency File.dirname(__FILE__) + '/lib/scrum/patches'

# Applied immediately (Redmine loads plugins after the initial prepare pass, so
# to_prepare alone would leave the first request unpatched) and again on every
# class reload. Scrum::Patches.apply! is guarded per class, so repeats are no-ops.
Scrum::Patches.apply!
Rails.application.config.to_prepare { Scrum::Patches.apply! }

# The schedules run from the Sidekiq service. install! returns false when the
# deployment has no Sidekiq, in which case the page-load hook is the fallback.
Scrum::SidekiqTicker.install!

Redmine::Plugin.register :scrum do
  name              'Scrum Redmine plugin'
  author            'Arean Narrayan'
  description       'Enterprise Scrum methodology plugin for Redmine (Sprints, Product Backlog, Burndown & Velocity)'
  version           '1.0.0'
  url               'https://github.com/Arean82/scrum'
  author_url        'https://github.com/Arean82'
  requires_redmine  :version_or_higher => '6.0.0'

  project_module    :scrum do
    permission      :manage_sprints,
                    {:sprints => [:new, :create, :edit, :update, :destroy, :edit_effort, :update_effort, :spillover]},
                    :require => :member
    permission      :view_sprint_board,
                    {:sprints => [:index, :show, :retrospective, :roadmap, :epics],
                     :scrum => [:pbi_tasks]}
    permission      :edit_sprint_board,
                    {:sprints => [:change_issue_status, :sort, :save_retrospective, :quick_note],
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
                    {:product_backlog => [:index, :show, :check_dependencies]}
    permission      :edit_product_backlog,
                    {:product_backlog => [:new_pbi, :create_pbi],
                     :scrum => [:edit_pbi, :update_pbi]},
                    :require => :member
    permission      :sort_product_backlog,
                    {:product_backlog => [:sort],
                     :scrum => [:move_pbi]},
                    :require => :member
    permission      :view_product_backlog_burndown,
                    {:product_backlog => [:burndown]}
    permission      :view_release_plan,
                    {:product_backlog => [:release_plan]}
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

  menu              :account_menu, :scrum_reports, {:controller => :scrum_reports, :action => :show},
                    :caption => :label_my_scrum_reports, :after => :my_account, :if => Proc.new { User.current.logged? }

  menu              :project_menu, :product_backlog, {:controller => :product_backlog, :action => :index},
                    :caption => :label_menu_product_backlog, :after => :activity, :param => :project_id
  menu              :project_menu, :sprint, {:controller => :sprints, :action => :index},
                    :caption => :label_menu_sprint, :after => :activity, :param => :project_id

  settings          :default => {:create_journal_on_pbi_position_change => '0',
                                 :doer_color => 'post-it-color-5',
                                 :pbi_status_ids => [],
                                 :pbi_tracker_ids => [],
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
                                 :wip_limit => 6,
                                 :max_report_deliveries => '200',
                                 :scheduler_interval_seconds => '60',
                                 :webhook_secret => ''},
                    :partial => 'settings/scrum_settings'
end
