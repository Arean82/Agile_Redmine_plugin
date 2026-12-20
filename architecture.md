# Architecture

How the Agile Redmine plugin is put together: what it adds to Redmine, where the
code lives, and the invariants it maintains. Written for maintainers; end-user
behaviour is in [USER_MANUAL.md](USER_MANUAL.md), setup in [README.md](README.md).

---

## 1. Shape of the plugin

The plugin adds methodology-neutral agile delivery to Redmine **without forking
it**: a project runs Scrum, Kanban, Scrumban, Lean or XP (`AgileMethodologyProfile`)
and the plugin offers the artefacts that methodology enables, while a project
without a profile keeps every artefact. It contains no copied Redmine classes:
everything is added through Redmine's own extension points.

| Layer | Where | Responsibility |
| --- | --- | --- |
| Registration | `init.rb` | Plugin metadata, four project modules (`scrum`, `wbs`, `agile_gantt`, `kanban`), permissions, the configurable single Agile menu, settings defaults, `require`s |
| Patch layer | `lib/scrum/*_patch.rb`, `lib/scrum/patches.rb` | Adds columns, associations, validations and helpers to core classes |
| Domain models | `app/models/` | `Sprint`, `SprintEffort`, `PendingEffort`, `SprintRetrospective`, `ScrumReportSchedule` / `ScrumReportDelivery` / `ScrumReportOptout`, `ScrumRunnerHeartbeat`, `ScrumSchedulerLease`, `ScrumWebhookDelivery`, `ScrumPokerVote`, `ScrumBlockerAlert`, `AgileGanttBaseline`, `ScrumBoard` / `ScrumBoardColumn`, `ScrumBoardQuery`, `ScrumGanttReschedule`, `ScrumPortfolioOrder`, `AgileDemoSettingSnapshot`, `AgileMethodologyProfile`, `AgilePairSession`, `AgileCiStatus`, `AgileDodItem`, `AgileDodCheck`, `AgileDorItem`, `AgileDorCheck`, `AgileRetroAction` and `AgileLeanSetting` |
| Behaviour mixins | `lib/scrum/sprint_*.rb`, `lib/scrum/sprint_board_actions.rb` | Board, burndown, statistics, effort planning and board actions, mixed into controllers |
| Pure computation | `lib/scrum/working_calendar.rb`, `gantt_critical_path.rb`, `gantt_rescheduler.rb`, `dependency_graph.rb`, `cron_expression.rb`, `csv_sanitizer.rb`, `board_flow_metrics.rb`, `lean_metrics.rb`, `xp_metrics.rb`, `wip_guard.rb`, `chart_options.rb`, `trend.rb`, `sprint_history.rb`, `scope_burndown.rb`, `readiness.rb`, `project_progress.rb`, `issues_timeline.rb`, `scope_lock.rb`, `version_burndown.rb`, `issue_history.rb`, `mcp_tools.rb`, `user_manual.rb`, `mcp_settings_xml.rb`, `secret.rb` | Scheduling, dependency layout, flow, Lean and XP metrics and parsing with no Rails state, so they are unit-testable in isolation |
| Controllers | `app/controllers/` | Thirty-four controllers: sprint board, backlog, board actions, reports, schedules, the WBS, Gantt, Kanban, multi-board Kanban (with the board flow page), Portfolio, the single Agile hub, the program board, the per-user saved board views, the methodology profile, the Definition of Done lines, the Definition of Done ticks, the Definition of Ready lines, the Definition of Ready ticks, retrospective actions, pairing sessions, the inbound build status, the Lean pages, the XP pages, the user manual window, the agile_sprints API, agile_data, the issues timeline and the delivered progress endpoint and the release burndown of a version and the issue agile history, the saved chart views, the MCP endpoint, the MCP token generator and the MCP settings XML export |
| Views | `app/views/` | Board, backlog, roadmap, epics, stats, retrospectives, reports, settings, help |
| Help text | `app/views/help/`, `config/locales/` | Markup only in the partials; every sentence is a `help_*` locale key, so a dialog is translated by editing the locale files and a test fails if prose is hardcoded again |
| Assets | `assets/` | One plugin stylesheet, the board script, and plugin-owned SVG charts (`charts.js`); no build step and no third-party libraries |
| Background work | `lib/scrum/*job.rb`, `lib/scrum/sidekiq_ticker.rb`, `lib/scrum/sprint_deadline.rb` | Report delivery, webhook delivery, the schedule tick, and the sprint due reminder / overdue action it runs |
| Rake tasks | `lib/tasks/` | `lint` (syntax, ERB, locale and API contract checks), `monthly_report`, `run_schedules`, `sprint_deadlines`, and the five `demo:*` tasks that configure the settings a demo needs, build the demo project, report it and undo both |
| Exports | `lib/scrum/pdf_export.rb`, `lib/scrum/csv_sanitizer.rb` | Shared PDF table builder and CSV cell hardening |

---

## 2. The patch layer

Redmine loads plugins **after** the initial Rails prepare pass. Registering the
patch list only in `config.to_prepare` would leave the first request — and the
whole test environment — unpatched. The plugin therefore calls
`Scrum::Patches.apply!` twice:

- once at plugin load (`init.rb`), and
- again from `Rails.application.config.to_prepare`, which runs on every class
  reload in development.

`apply!` skips any class that already includes the patch
(`target.ancestors.include?(patch)`), so repeated application is a no-op and the
order of the two calls does not matter.

### Patched classes

| Core class | Patch | Adds |
| --- | --- | --- |
| `Issue` | `IssuePatch` | `sprint` association, `pending_efforts`, `position`, `is_pbi?`/`is_task?`, story points, PBI status propagation, sprint/project consistency validation |
| `IssueStatus` | `IssueStatusPatch` | `task_statuses`, `pbi_statuses` (with the open-status fallback), `closed_status_ids` |
| `IssueQuery` | `IssueQueryPatch` | Sprint and position columns and filters |
| `IssuesController` | `IssuesControllerPatch` | Default sprint on create, pending-effort hooks |
| `Journal` | `JournalPatch` | Records sprint transitions |
| `Project` | `ProjectPatch` | Sprint/backlog associations, `scrum?`, per-sprint aggregates |
| `Query` | `QueryPatch` | Sprint sort/group support |
| `Tracker` | `TrackerPatch` | `is_pbi?` / `is_task?` from the configured tracker ids |
| `User` | `UserPatch` | Per-user Scrum preferences |
| `ApplicationController` | `SchedulerHook` | Page-load schedule tick with a stand-down rule |
| `ApplicationHelper` | `ApplicationHelperPatch` | Help partial lookup |
| `CalendarsController` | `CalendarsControllerPatch` | Sprint overlay on the calendar |
| `ProjectsHelper` | `ProjectsHelperPatch` | Sprint/backlog settings tabs |

---

## 3. Data model

Plugin-owned tables. Redmine columns the plugin adds are listed separately
because they live on core tables.

| Table | Purpose | Key columns |
| --- | --- | --- |
| `sprints` | Sprints **and** product backlogs (`is_product_backlog`) | `project_id`, `name`, `status`, start/end dates, `shared`, `sharing`, `scope_locked`, `due_reminder_sent_on`, `overdue_notified_on`, `sprint_goal` |
| `sprint_efforts` | Declared team effort per sprint and member | `sprint_id`, `user_id`, `effort` |
| `pending_efforts` | Remaining effort per issue per day | `issue_id`, `date`, `effort` |
| `sprint_retrospectives` | One row per sprint: went well / didn't / actions | `sprint_id` (unique) |
| `agile_retro_actions` | Tracked retrospective action items | `sprint_id`, `project_id`, `description`, `owner_id`, `due_date`, `done_on` |
| `agile_dor_items` | Definition of Ready lines per project | `project_id`, `label`, `position`, `required` |
| `agile_dor_checks` | Ticked readiness lines per issue | `issue_id`, `agile_dor_item_id`, `checked_by_id`, `checked_on` |
| `scrum_report_schedules` | Cron, scope, audience, delivery state, `lock_version` | `cron`, `timezone`, `scope_type`, `audience`, `next_run_at` |
| `scrum_report_deliveries` | One row per delivery attempt, newest 50 kept per schedule | `schedule_id`, `project_id`, `status_code` |
| `scrum_report_optouts` | Users who refused scheduled reports | `user_id` (unique) |
| `scrum_webhook_deliveries` | One row per webhook attempt, newest 200 kept | `url`, `success`, `payload` |
| `scrum_runner_heartbeats` | One row per scheduler tick, newest 200 kept | `ran_at`, `due_count`, `enqueued_count` |
| `scrum_scheduler_leases` | Singleton `id = 1` lease row | `owner`, `locked_until`, `last_tick_at` |
| `scrum_poker_votes` | Async Planning Poker votes, one per issue and user | `issue_id`, `user_id`, `story_points`, `revealed` |
| `agile_gantt_baselines` | Gantt schedule snapshots | `project_id`, `name`, `snapshot_json`, `created_by_id` |
| `scrum_blocker_alerts` | One escalation alert per issue per day | `issue_id`, `alerted_on` (unique together) |
| `scrum_boards` | Named Kanban boards per project | `project_id`, `name` (unique together), `position` |
| `scrum_board_columns` | Columns of a board with their own limit and policy | `scrum_board_id`, `status_id` (unique together), `wip_limit`, `policy` |
| `scrum_board_queries` | Saved board views, per user | `user_id`, `name` (unique together), `filters_json`, `color_rules_json` |
| `scrum_gantt_reschedules` | Dates a reschedule changed, for undo | `project_id`, `user_id`, `snapshot_json` |
| `scrum_portfolio_orders` | Manual portfolio card order | `project_id` (unique), `position` |
| `agile_demo_setting_snapshots` | Settings `demo:configure` overwrote, so `demo:unconfigure` can restore them | `previous_values`, `applied_values`, `created_custom_field_ids` (JSON text) |
| `agile_methodology_profiles` | Which methodology a project runs, and therefore which artefacts it shows | `project_id` (unique), `methodology` |
| `agile_pair_sessions` | XP pairing: driver, navigator, start and end | `issue_id`, `started_at`, `ended_at` |
| `agile_ci_statuses` | Newest build states reported for an issue (50 kept) | `issue_id`, `state`, `ref`, `reported_at` |
| `agile_dod_items` | Definition of Done lines of a project | `project_id`, `position`, `label`, `required` |
| `agile_dod_checks` | One tick per issue and line | `issue_id`, `agile_dod_item_id` (unique together), `checked_by_id` |
| `agile_lean_settings` | Per-project Lean settings | `project_id` (unique), `flow_efficiency_target` (default 40), `waste_custom_field_id` |

Columns added to Redmine tables:

| Table | Column | Purpose |
| --- | --- | --- |
| `issues` | `sprint_id` (indexed) | Sprint membership |
| `issues` | `position` (indexed) | Board and backlog ordering |
| `projects` | `product_backlog_id` | The project's product backlog |

### Invariants

- **Sprint and issue must share a project.** An issue may join a sprint of its
  own project, or a sprint of a parent project when that sprint is `shared`.
  Enforced by `Issue#sprint_belongs_to_issue_project`, validated only when
  `sprint_id` changes.
- **One retrospective per sprint.** Enforced by a unique index and a model
  validation.
- **One lease row.** `ScrumSchedulerLease` is a singleton; `ensure_lease!`
  recreates it if a restored database lost it.
- **Positions are per sprint and per backlog**, assigned on move and renumbered
  by the sort endpoints.
- **A blocked issue alerts at most once per day**, enforced by the unique
  `(issue_id, alerted_on)` index on `scrum_blocker_alerts`.
- **WBS rollups have one implementation**, `Scrum::WbsRollup`, shared by the
  project-level and sprint/backlog WBS screens.
- **A saved view belongs to one user.** `ScrumBoardQuery` is always read through
  `where(user_id: User.current.id)`, so a foreign id answers 404 rather than
  leaking another person's view.
- **A board column is unique per board and status**, enforced by the composite
  index; a board with no columns falls back to `IssueStatus.task_statuses` at
  read time, so no migration is needed to make a new board usable.
- **Portfolio order never touches `projects`.** It lives in
  `scrum_portfolio_orders`; unstored projects sort after the stored ones by name.
- **Scheduling is working-day arithmetic.** `Scrum::WorkingCalendar` is the only
  place weekends and `gantt_holiday_dates` are interpreted, so the critical path,
  the reschedule and the clock cannot disagree.
- **Expedite work is exempt from WIP counting**, decided by
  `Issue#scrum_counts_towards_wip?` and mirrored in JavaScript by
  `scrumCountsTowardsWip`, so the server-rendered badge and the live one agree.

---

## 4. Request flow

### Sprint board

1. `SprintsController#show` loads the sprint, applies `Issue.visible` for the
   current user, paginates the PBI set and builds one column per
   `IssueStatus.task_statuses`.
2. Column contents come from the workflow: `new_statuses_allowed_to` decides
   which drop targets are legal, so the board cannot bypass Redmine's rules.
3. Card actions are `POST`s handled by `ScrumController`, each of which resolves
   the issue, checks `editable?` or the matching permission, and re-renders the
   single card.

### Status columns

`IssueStatus.task_statuses` returns the configured statuses, **or every open
status when nothing is configured**. The fallback exists because the shipped
defaults are empty and `where(id: [])` returned nothing, which rendered a board
with zero columns on a fresh install. `IssueStatus.status_list_configured?`
drives the warning on the settings page.

### Spillover

`Sprint#spillover_incomplete_issues` resolves a target (next sprint, else the
product backlog), moves each unfinished PBI together with its unfinished tasks,
and journals every move. Closed tasks stay in the sprint that finished them.

---

## 4a. Analytics

Sprint statistics are computed in `lib/scrum/sprint_statistics.rb` and read from
issue timestamps and journals, never from estimated values.

| Metric | Implementation | Source of truth |
| --- | --- | --- |
| Burndown / burnup | `Sprint#burnup_by_day`, `pending_effort_series` | `pending_efforts`, `closed_on_for_burndown` |
| Velocity | `Sprint#story_points`, `closed_story_points` | PBIs and their story points |
| Cumulative flow | `Sprint#status_counts_by_day` | `journals` / `journal_details` status transitions |
| Cycle and lead time | `Sprint#cycle_time_stats` | created, first status change, `closed_on` |
| Throughput | `Sprint#throughput_by_day` | `closed_on`, grouped by working day |
| Control chart | `Sprint#cycle_time_series` | per-PBI cycle time in close order, with the mean |
| Flow efficiency | `Sprint#flow_efficiency` | cycle time ÷ lead time |

Working days come from `Sprint#sprint_working_days`, which honours Redmine's
non-working weekdays. Every metric is exposed in the sprint stats JSON, so a
client sees the same numbers the page renders.

---

## 5. Scheduler

Reports must run without an OS cron entry and without double delivery on a
multi-process server.

```
Sidekiq server process
  └─ Scrum::SidekiqTicker  (daemon thread, started on :startup)
        └─ every N seconds
              ├─ ScrumSchedulerLease.due?     ← interval gate
              ├─ ScrumSchedulerLease.claim!   ← conditional UPDATE, one winner
              ├─ Scrum::ScheduleRunner.run!
              │     ├─ ScrumReportSchedule.due
              │     ├─ claim_run!             ← per-schedule conditional UPDATE
              │     └─ ReportDeliveryJob × project × recipient group
              └─ release!
```

- **Lease.** A single row (`id = 1`) is claimed with
  `UPDATE … WHERE locked_until IS NULL OR locked_until < now`. Only the process
  that updates one row proceeds. The lease is released in an `ensure`.
- **Two clocks, never both.** `daemon_recent?` reports whether the Sidekiq daemon
  ticked in the last five minutes; while it did, the page-load hook
  (`SchedulerHook`) stands down.
- **Per-schedule claim.** `claim_run!` compares the `last_run_at` it read against
  the row and advances `next_run_at` only if it still matches, so overlapping
  ticks cannot deliver the same report twice.
- **Interval.** `scheduler_interval_seconds` (default 60, minimum 15) gates both
  the daemon sleep and `due?`.
- **Project list.** Loaded once per tick through
  `ScrumReportSchedule.with_cached_target_projects` rather than once per
  schedule.
- **After deploying, `sudo systemctl restart sidekiq` is required** — the thread
  starts on Sidekiq's `:startup` hook.
- **Blocker escalation** runs from the same tick at most every ten minutes
  (`Rails.cache` gate); `Scrum::BlockerEscalator` posts the webhook and,
  optionally, emails project members once per issue per day.
- **Sprint deadlines** run at the end of `SchedulerTickJob`, after the schedules:
  `Scrum::SprintDeadline.run!` mails the project members *sprint_due_reminder_days*
  before a sprint ends and, when a sprint passed its end date, either notifies the
  members or closes it with spillover (`sprint_overdue_action`). The two date
  columns `due_reminder_sent_on` and `overdue_notified_on` make each sprint handled
  once. The same call backs
  `redmine:plugins:Agile_Redmine_plugin:sprint_deadlines` for an OS scheduler.

`redmine:plugins:Agile_Redmine_plugin:run_schedules` remains available for an OS scheduler and
routes through the same lease and claim logic.

---

## 6. Exports

| Format | Builder | Notes |
| --- | --- | --- |
| CSV | Controllers + `Scrum::CsvSanitizer` | Every text cell passes through `CsvSanitizer.cell`; numbers are untouched so story points survive |
| PDF | `Scrum::PdfExport` | Built on Redmine's `ITCPDF`, one shared table builder; the board PDF keeps the board shape |

`CsvSanitizer` prefixes a cell with an apostrophe when it starts with `=`, `+`,
`-`, `@`, tab or carriage return, so a subject such as `=cmd|calc` is text in
Excel, Sheets and LibreOffice rather than a formula.

---

## 7. Internationalisation

- Fourteen locales in `config/locales/`, at exact key parity (902 keys each): seven
  complete (`en es fr de pt-BR ja zh`) and seven partial (`cs hu it ko pt ru zh-TW`)
  whose untranslated keys carry the English text; each partial file states its real
  translated count in a header comment. `test/unit/locale_completeness_test.rb`
  fails if any locale drifts or a stated count is wrong.
- No user-facing string is hardcoded in views or scripts; text reaches the browser
  through `data-*` attributes and `l()` / `I18n.t`.
- Help dialogs are markup only (`app/views/help/**`), every sentence a `help_*`
  locale key. The 123 help keys (all of them referenced by a view) are translated in all seven languages; there are
  no locale-specific help partials, and `scrum_docs_consistency_test.rb` fails if
  prose is hardcoded into a partial again.

---

## 8. Security boundaries

| Boundary | Rule |
| --- | --- |
| Permissions | Every controller action resolves to a permission in `init.rb`; `edit_pbi`, `update_pbi`, `update_task`, `poker_commit` additionally require `editable?`; poker actions reject non-PBI issues |
| Attribute assignment | Request attributes go through Redmine's `safe_attributes`, so a posted `issue[project_id]` is filtered by the user's rights |
| Sprint assignment | Checked explicitly (`assign_sprint!`) because it is written outside `safe_attributes` |
| Report audience | Selected users are filtered to project members; opt-outs cannot be overridden; a schedule only targets projects with the module enabled |
| Webhook egress | Scheme restricted to http/https; host resolved and refused if any address is private, loopback, link-local, CGNAT, multicast or reserved; connection pinned to the checked address; 3 s / 5 s timeouts; HMAC body signature |
| CSV | Formula prefixes neutralised |
| Time entries | Logged against the signed-in user unless `edit_time_entries` allows otherwise |
| Saved board views | Login required; every record scoped to `User.current`, so another user's view is a 404 on read, update and delete |
| Board and column editing | Mapped onto the existing `view_kanban` / `edit_kanban` permissions; a board is only looked up through `project.scrum_boards`, so a cross-project id is a 404 |
| Program board and Portfolio | Login only, and both filter every row through `Project.visible` and the user's project permissions |
| CI status inbound | `POST /agile/ci_status.json` skips the login check and the CSRF token and authenticates with the `ci_token` setting, compared byte by byte; an empty token rejects every call |
| Pairing sessions | Listing, starting and stopping need `log_pair_session`; the issue is loaded through `Issue.visible`, so another project's issue is a 404 |
| Methodology profile | Reading follows the project module; writing needs `manage_agile_methodology`. A profile only hides artefacts — it never hides data and never changes permissions, and a project without a profile keeps every artefact |
| Practice gate | `Scrum::PracticeGate` (in `ApplicationController`) answers 403 to the page and the JSON API for a practice the profile does not enable, on top of the permission check; a project without a profile keeps every practice |
| XP metrics | `Scrum::XpMetrics` is pure over the issues passed in: pairing totals come from `agile_pair_sessions` started in the range, the pass rate from `agile_ci_statuses` reported in the range, technical work from the spike/refactor tracker settings. XP and Lean presets differ: XP does not enable the Lean practices |
| XP access | `agile_xp#index`/`pairing` need the `pairing` practice and `agile_xp#ci_history` and `agile_ci_statuses#index` the `ci_status` practice, on top of `view_sprint_board` |
| Lean stage classification | A queue/working classification lives on the board column (`stage_type`), not on the issue status, so the same status can be a queue on one board and active work on another |
| Gantt reschedule | Requires `edit_agile_gantt`; every write goes through the issue's own save, so workflow and attribute guards still apply, and a refused save answers 422 instead of silently moving nothing |

See [SECURITY.md](SECURITY.md) for the full policy.

---

## 9. Testing

| Suite | Covers |
| --- | --- |
| `test/unit/` | Models, WBS rollup, the cron parser, scheduling (calendar, critical path, rescheduler), dependency-graph layout, flow metrics, class of service, portfolio ordering, saved views, the demo settings snapshot/restore plan, PDF and CSV helpers, permissions, locale parity, the settings tab structure, the OpenAPI contract (route + API-key coverage, both directions), document consistency (settings keys documented, manual TOC anchors, rake tasks documented, settings labels translated), regressions |
| `test/functional/` | Controllers, JSON contracts, admin and self-service report screens, the agile_sprints / agile_data / issues_timeline API, retrospective actions, Definition of Ready lines, the sprint review page, poker authorization, the Agile hub, program board, global board, multi-board Kanban, saved views, WBS filters, and the Gantt and Portfolio screens |
| `test/integration/` | Board round trips, the schedules page, the plugin settings page, and the Agile menu/hub rendering |
| `test/javascript/` | Board logic, chart helpers, settings-tab selection, global swimlanes, class-of-service WIP rule and colour-rule matching with `node --test` |
| `redmine:plugins:Agile_Redmine_plugin:lint` | `ruby -c` on every Ruby file, ERB compile on every template, YAML parse on every locale |

---

## 10. Adding a feature

1. Add the column in a `db/migrate/` file with a `scrum`-namespaced version;
   index anything you will filter on.
2. If core behaviour must change, add a patch in `lib/scrum/` and register it in
   `Scrum::Patches::PATCHES` — never edit Redmine.
3. Keep permissions in `init.rb`; a new action without a permission fails review.
4. Add every string to all seven locale files, or the parity test fails.
5. Register the route in `config/routes.rb` and the operation in
   `openapi/scrum.yml`; `test/unit/openapi_test.rb` pins the two together.
6. Export text through `CsvSanitizer` and tables through `PdfExport`.
7. Add the action to the controller's `accept_api_auth` list and document it in
   `openapi/scrum.yml`, or `test/unit/openapi_test.rb` fails.
