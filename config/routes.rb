# Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

# Plugin's routes
# See: http://guides.rubyonrails.org/routing.html

resources :projects do
  resources :sprints, :shallow => true do
    member do
      get :edit_effort
      post :update_effort
      get :burndown
      get :stats
      get :retrospective
      get :board_check
      get :review
      post :save_retrospective
      get :roadmap
      get :epics
      get :wbs
      post :wbs_reparent
      post :wbs_create_child
      post :sort
      post :spillover
      get :user_stats
      get :burndown_data
    end
    collection do
      get :burndown_index
      get :stats_index
    end
  end
  post "sprints/change_issue_status",
       :controller => :sprints, :action => :change_issue_status,
       :as => :sprints_change_issue_status

  resources :product_backlog, :shallow => true do
    member do
      post :sort
      post :create_pbi
      get :burndown
      get :check_dependencies
      get :release_plan
      get :wbs
      post :wbs_reparent
      post :wbs_create_child
    end
  end
  get "product_backlog/new_pbi/:tracker_id",
      :controller => :product_backlog, :action => :new_pbi,
      :as => :product_backlog_new_pbi

  get "scrum/stats",
      :controller => :scrum, :action => :stats,
      :as => :scrum_stats

  get "wbs", :to => "agile_wbs#index", :as => :agile_wbs
  post "wbs/reparent", :to => "agile_wbs#reparent", :as => :agile_wbs_reparent
  post "wbs/create_child", :to => "agile_wbs#create_child", :as => :agile_wbs_create_child
  get "agile_gantt", :to => "agile_gantt#index", :as => :agile_gantt
  get "agile_gantt/data", :to => "agile_gantt#data", :as => :agile_gantt_data
  post "agile_gantt/reschedule", :to => "agile_gantt#reschedule", :as => :agile_gantt_reschedule
  post "agile_gantt/reschedule_preview", :to => "agile_gantt#reschedule_preview", :as => :agile_gantt_reschedule_preview
  post "agile_gantt/undo_reschedule", :to => "agile_gantt#undo_reschedule", :as => :agile_gantt_undo_reschedule
  post "agile_gantt/create_baseline", :to => "agile_gantt#create_baseline", :as => :agile_gantt_create_baseline
  delete "agile_gantt/baselines/:baseline_id", :to => "agile_gantt#destroy_baseline", :as => :agile_gantt_destroy_baseline
  get   "agile_dod_items", :to => "agile_dod_items#show",   :as => :agile_dod_items
  patch "agile_dod_items", :to => "agile_dod_items#update"
  put   "agile_dod_items", :to => "agile_dod_items#update"
  get   "agile_methodology", :to => "agile_methodology#show",   :as => :agile_methodology
  patch "agile_methodology", :to => "agile_methodology#update"
  put   "agile_methodology", :to => "agile_methodology#update"
  get "kanban", :to => "agile_kanban#index", :as => :agile_kanban
  post "kanban/move", :to => "agile_kanban#move", :as => :agile_kanban_move
  get    "kanban_boards",                :to => "agile_kanban_boards#index",   :as => :kanban_boards
  post   "kanban_boards",                :to => "agile_kanban_boards#create"
  get    "kanban_boards/:id",            :to => "agile_kanban_boards#show",    :as => :kanban_board
  get    "kanban_boards/:id/flow",       :to => "agile_kanban_boards#flow",    :as => :board_flow
  patch  "kanban_boards/:id",            :to => "agile_kanban_boards#update"
  put    "kanban_boards/:id",            :to => "agile_kanban_boards#update"
  delete "kanban_boards/:id",            :to => "agile_kanban_boards#destroy"
  post   "kanban_boards/:id/columns",    :to => "agile_kanban_boards#create_column",  :as => :kanban_board_columns
  patch  "kanban_boards/:id/columns/:column_id",  :to => "agile_kanban_boards#update_column",  :as => :kanban_board_column
  delete "kanban_boards/:id/columns/:column_id",  :to => "agile_kanban_boards#destroy_column"
  get   "lean",               :to => "agile_lean#index",        :as => :agile_lean
  get   "lean/value_stream",  :to => "agile_lean#value_stream", :as => :agile_lean_value_stream
  patch "lean",               :to => "agile_lean#update"
  put   "lean",               :to => "agile_lean#update"
  get   "xp",                 :to => "agile_xp#index",      :as => :agile_xp
  get   "xp/pairing",         :to => "agile_xp#pairing",    :as => :agile_xp_pairing
  get   "xp/ci_history",      :to => "agile_xp#ci_history", :as => :agile_xp_ci_history
end

get  "issues/:issue_id/pair_sessions", :to => "agile_pair_sessions#index", :as => :issue_pair_sessions
patch "issues/:issue_id/dod_checks", :to => "agile_dod_checks#update", :as => :issue_dod_checks
put   "issues/:issue_id/dod_checks", :to => "agile_dod_checks#update"
get   "issues/:issue_id/ci_statuses", :to => "agile_ci_statuses#index", :as => :issue_ci_statuses
post "issues/:issue_id/pair_sessions", :to => "agile_pair_sessions#create"
post "issues/:issue_id/pair_sessions/:id/stop", :to => "agile_pair_sessions#stop", :as => :issue_pair_session_stop
post "agile/ci_status", :to => "agile_ci_statuses#create", :as => :agile_ci_status
get "issues/:id/tasks", :controller => :scrum, :action => :pbi_tasks, :format => :json,
    :as => :scrum_pbi_tasks

get "scrum/board", :controller => :scrum, :action => :global_board, :as => :scrum_global_board

resources :scrum_board_queries, :only => [:index, :create, :update, :destroy]
resources :agile_chart_queries, :only => [:index, :create, :update, :destroy]
post 'agile_mcp', to: 'agile_mcp#handle'
get  'agile_mcp', to: 'agile_mcp#show'
post 'agile_mcp/token', to: 'agile_mcp_token#create', :as => 'agile_mcp_token'
get 'agile_mcp_settings/export', to: 'agile_mcp_settings#export', :as => 'agile_mcp_settings_export'
get "agile", :controller => :agile_overview, :action => :index, :as => :agile_overview
get "agile/manual", :controller => :agile_manual, :action => :show, :as => :agile_manual
get    "projects/:project_id/agile_sprints",     :to => "agile_sprints#index",   :as => :project_agile_sprints
post   "projects/:project_id/agile_sprints",     :to => "agile_sprints#create"
get    "projects/:project_id/agile_sprints/:id", :to => "agile_sprints#show",    :as => :project_agile_sprint
patch  "projects/:project_id/agile_sprints/:id", :to => "agile_sprints#update"
put    "projects/:project_id/agile_sprints/:id", :to => "agile_sprints#update"
delete "projects/:project_id/agile_sprints/:id", :to => "agile_sprints#destroy"
get    "issues/:issue_id/agile_data",            :to => "agile_data#show",       :as => :issue_agile_data
get    "agile/issues_timeline",                  :to => "agile_timeline#index",  :as => :agile_issues_timeline
get    "issues/:issue_id/history",                :to => "agile_issue_history#show", :as => :issue_agile_history
get    "projects/:project_id/progress",           :to => "agile_progress#show",   :as => :project_agile_progress
get    "projects/:project_id/versions/:version_id/burndown", :to => "agile_version_burndown#show",
                                                              :as => :project_version_burndown
get    "agile_dor_items", :to => "agile_dor_items#show", :as => :agile_dor_items
patch  "agile_dor_items", :to => "agile_dor_items#update"
put    "agile_dor_items", :to => "agile_dor_items#update"
patch  "issues/:issue_id/dor_checks", :to => "agile_dor_checks#update", :as => :issue_dor_checks
put    "issues/:issue_id/dor_checks", :to => "agile_dor_checks#update"
get    "sprints/:sprint_id/retro_actions", :to => "agile_retro_actions#index",  :as => :sprint_retro_actions
post   "sprints/:sprint_id/retro_actions", :to => "agile_retro_actions#create"
patch  "retro_actions/:id",                :to => "agile_retro_actions#update", :as => :agile_retro_action
put    "retro_actions/:id",                :to => "agile_retro_actions#update"
delete "retro_actions/:id",                :to => "agile_retro_actions#destroy"
get "agile/portfolio", :controller => :agile_portfolio, :action => :index, :as => :agile_portfolio
post "agile/portfolio/update_status", :controller => :agile_portfolio, :action => :update_status, :as => :agile_portfolio_update_status
get "agile/program", :controller => :agile_program, :action => :index, :as => :agile_program

post "issues/:id/story_points",
     :controller => :scrum, :action => :change_story_points,
     :as => :change_story_points
post "issues/:id/poker_vote",
     :controller => :scrum, :action => :poker_vote,
     :as => :scrum_poker_vote
post "issues/:id/poker_reveal",
     :controller => :scrum, :action => :poker_reveal,
     :as => :scrum_poker_reveal
post "issues/:id/poker_commit",
     :controller => :scrum, :action => :poker_commit,
     :as => :scrum_poker_commit
post "issues/:id/remaining_story_points",
     :controller => :scrum, :action => :change_remaining_story_points,
     :as => :change_remaining_story_points
post "issues/:id/pending_effort",
     :controller => :scrum, :action => :change_pending_effort,
     :as => :change_pending_effort
post "issues/:id/pending_efforts",
     :controller => :scrum, :action => :change_pending_efforts,
     :as => :change_pending_efforts
post "issues/:id/assigned_to",
     :controller => :scrum, :action => :change_assigned_to,
     :as => :change_assigned_to
get "issues/:id/time_entry",
     :controller => :scrum, :action => :new_time_entry,
     :as => :new_scrum_time_entry
post "issues/:id/time_entry",
     :controller => :scrum, :action => :create_time_entry,
     :as => :create_scrum_time_entry
get "scrum/:sprint_id/new_pbi/:tracker_id",
     :controller => :scrum, :action => :new_pbi,
     :as => :new_pbi
post "scrum/:sprint_id/create_pbi",
     :controller => :scrum, :action => :create_pbi,
     :as => :create_pbi
get "scrum/:pbi_id/new/:tracker_id",
    :controller => :scrum, :action => :new_task,
    :as => :new_task
post "scrum/:pbi_id/create_task",
     :controller => :scrum, :action => :create_task,
     :as => :create_task
get "scrum/:pbi_id/edit_pbi",
    :controller => :scrum, :action => :edit_pbi,
    :as => :edit_pbi
post "scrum/:pbi_id/update_pbi",
     :controller => :scrum, :action => :update_pbi,
     :as => :update_pbi
get "scrum/:pbi_id/move/:position",
    :controller => :scrum, :action => :move_pbi,
    :as => :move_pbi
get "scrum/:id/edit_task",
    :controller => :scrum, :action => :edit_task,
    :as => :edit_task
post "scrum/:id/update_task",
     :controller => :scrum, :action => :update_task,
     :as => :update_task
post "scrum/:pbi_id/move_to_last_sprint",
     :controller => :scrum, :action => :move_to_last_sprint,
     :as => :move_to_last_sprint
post "scrum/:sprint_id/move_not_closed_pbis_to_last_sprint",
     :controller => :scrum, :action => :move_not_closed_pbis_to_last_sprint,
     :as => :move_not_closed_pbis_to_last_sprint
post "scrum/:pbi_id/move_to_product_backlog",
     :controller => :scrum, :action => :move_to_product_backlog,
     :as => :move_to_product_backlog

post 'sprints/quick_note', to: 'sprints#quick_note'

# Admin: report schedules. Not project scoped and not part of the API.
get    'scrum_schedules',            :to => 'scrum_schedules#index',   :as => 'scrum_schedules'
get    'scrum_schedules/new',        :to => 'scrum_schedules#new',     :as => 'new_scrum_schedule'
post   'scrum_schedules',            :to => 'scrum_schedules#create'
get    'scrum_schedules/:id/edit',   :to => 'scrum_schedules#edit',    :as => 'edit_scrum_schedule'
put    'scrum_schedules/:id',        :to => 'scrum_schedules#update',  :as => 'scrum_schedule'
patch  'scrum_schedules/:id',        :to => 'scrum_schedules#update'
delete 'scrum_schedules/:id',        :to => 'scrum_schedules#destroy'
post   'scrum_schedules/:id/send_now', :to => 'scrum_schedules#send_now', :as => 'send_now_scrum_schedule'
post   'scrum_schedules/run_now',      :to => 'scrum_schedules#run_now',  :as => 'run_now_scrum_schedules'
post   'scrum_schedules/opt_out',      :to => 'scrum_schedules#opt_out',  :as => 'opt_out_scrum_schedules'
post   'scrum_schedules/opt_in',       :to => 'scrum_schedules#opt_in',   :as => 'opt_in_scrum_schedules'
post   'scrum_schedules/retry_webhook/:id', :to => 'scrum_schedules#retry_webhook',
        :as => 'retry_webhook_scrum_schedules'

get    'my/scrum_reports', :to => 'scrum_reports#show',   :as => 'my_scrum_reports'
put    'my/scrum_reports', :to => 'scrum_reports#update'
patch  'my/scrum_reports', :to => 'scrum_reports#update'
