# Changelog

All notable changes to this plugin are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and the project adheres to [Semantic Versioning](https://semver.org/).

## 1.4.0 - 2026-12-15

Closes the gaps between agile tooling and a working agile process, and brings the
chart set and the REST API up to the reference documentation. Every new setting
defaults to the behaviour of 1.3.2, so an upgrade changes nothing until an
administrator asks for it.

### Added

#### WS1 — WIP limit policy
- **`wip_limit_policy`** (`warn` default / `block`) decides what an exceeded WIP
  limit does. `warn` keeps the historical behaviour; `block` refuses the move on the
  sprint board (`SprintBoardActions#change_issue_status`, API included) and on the
  Kanban board (`POST /projects/:id/kanban/move.json` answers 422). New
  `Scrum::WipGuard` counts per sprint or per project and never counts expedite
  items (`scrum_counts_towards_wip?`).
- Settings: the select sits next to the global WIP limit on the General tab; 4 new
  locale keys plus an updated WIP help text in all seven locales.

#### WS2 — Sprint scope lock
- **`sprints.scope_locked`** (migration `20261215090300`). Once a locked sprint has
  started (`scope_change_locked?`), `Issue` refuses a `sprint_id` change from a user
  without `manage_sprints`, with `error_sprint_scope_locked`; a manager keeps the
  right. `Scrum::ScopeLock.unlocked` is the thread-local bypass used by
  `Sprint#spillover_incomplete_issues`, so spillover and the automatic close still
  move work out. Before the start date the lock does not bite.
- UI: *Lock the sprint scope* checkbox on the sprint form, a **Scope locked** badge
  on the board, `scope_locked` in the sprint JSON, 4 locale keys x7.
- Demo: the two closed sprints are created locked; `demo:status` prints the locked
  count.

#### WS3 — Time-box enforcement
- **`sprint_due_reminder_days`** (default 1, 0 = off) and **`sprint_overdue_action`**
  (`notify` default / `close`). New `Scrum::SprintDeadline.run!(today)` sends one
  reminder before the end date and, once the end date has passed, either notifies the
  project members or closes the sprint through `Sprint#spillover_incomplete_issues`;
  `sprints.due_reminder_sent_on` / `overdue_notified_on` (migration `20261215090400`)
  make each sprint handled once.
- `Scrum::SchedulerTickJob#perform` runs the check after the report schedules, and
  `redmine:plugins:Agile_Redmine_plugin:sprint_deadlines` runs it from an OS scheduler.
  New `SprintMailer#sprint_deadline` with a mail view; 9 locale keys x7.
- Fixed the stale `plugins/scrum` path in `lib/tasks/scrum.rake` that broke
  `monthly_report` and `run_schedules` on an installation whose plugin folder is
  `Agile_Redmine_plugin`.

#### WS4 — Live board check
- **`board_poll_interval_seconds`** (default 0 = off, minimum 5) and
  `GET /sprints/:id/board_check.json` returning `{version, count}`; the version is the
  newest `issues.updated_on` plus the newest journal of the sprint's issues.
- `assets/javascripts/scrum.js`: `initBoardPolling()` polls on that interval, pauses
  while a dialog is open, the window is hidden or a field has focus, and reloads the
  page when the version changed; 2 locale keys x7; permission mapping
  (`view_sprint_board`, `sprints` practice) and `accept_api_auth`.

#### WS5 — XP build gate on close
- **`ci_gate_closing`** (boolean, off by default). `Scrum::XpMetrics.latest_state`,
  `build_green?`, `close_blocked?` and `close_blocked_message` read the newest
  `AgileCiStatus` of the issue. The gate is an `Issue` validation, so the sprint
  board, the Kanban board, the issue form and the API all refuse closing a PBI whose
  newest build is not `passed`, with `error_ci_not_passed` naming the last state; a
  PBI with no build report is never blocked and the gate only applies to projects
  that run the `ci_status` practice. 3 locale keys x7.

#### WS6 — Retrospective action items
- **`agile_retro_actions`** (migration `20261215090500`): `sprint_id`, `project_id`,
  `description`, `owner_id`, `due_date`, `done_on`, `created_by_id`. New
  `AgileRetroAction` (description required, `for_sprint`, `open_items`, `done_items`,
  `as_json`), `Sprint#retro_actions`, `Sprint#retro_action_stats`, cascade in
  `Scrum::ProjectPatch`.
- New `AgileRetroActionsController` (`index`, `create`, `update`, `destroy`) at
  `GET`/`POST /sprints/:sprint_id/retro_actions`, `PATCH`/`PUT`/`DELETE
  /retro_actions/:id`; reads `view_sprint_board`, writes `edit_sprint_board`; all four
  actions accept an API key. `GET` answers the actions plus `stats` (open/done/total).
- UI: **Action items** table on the retrospective page with an add row (description,
  owner, due date), a **Close**/**Reopen** link and **Delete**; the heading shows
  *n open, m done*. 10 locale keys x7.
- Demo: two actions per closed sprint (one done); `demo:status` prints the counts and
  `demo:remove` reports them. `openapi/scrum.yml` + `scrum.md` document the three new
  operations (83 at 1.3.2; the tree is at 96 at the end of this release).

#### WS7 — Definition of Ready
- **`agile_dor_items`** and **`agile_dor_checks`** (migrations `20261215090600`,
  `20261215090700`), models `AgileDorItem` / `AgileDorCheck`, new
  `Scrum::Readiness.unmet(issue)` / `ready?` / `message`.
- New `AgileDorItemsController` (`show`, `update`) and `AgileDorChecksController`
  (`update`) at `/projects/:project_id/agile_dor_items` and
  `/issues/:issue_id/dor_checks`; the settings tab **Definition of Ready** sits next
  to the Definition of Done tab, with its own help dialog; the issue page shows a
  **Definition of Ready** box with `n of m ticked`.
- `Issue` validation: a PBI cannot enter a real sprint while a required readiness
  line is unticked (`error_dor_not_ready`), overridable with `manage_sprints`;
  projects without lines stay ready. Cascade in `Scrum::ProjectPatch`. 11 locale keys
  x7.

#### WS8 — Sprint review page
- **`Sprint#review_summary`** returns completed and carried-over PBIs with their story
  points, the retrospective action counts and the build pass rate, derived only from
  the sprint's own rows. New `review` action at `GET /sprints/:id/review`
  (`view_sprint_board`, `sprints` practice) with `app/views/sprints/review.html.erb`,
  linked from the sprint menu; 4 locale keys x7.

#### WS9 — Chart parity
- New `Scrum::ChartOptions` (units `issues`/`hours`/`story_points`, interval
  `day`/`week`/`month`/`quarter`/`year`/`auto`, non-working days), `Scrum::Trend`
  (moving average, standard deviation, five-point band, bucket averages),
  `Scrum::SprintHistory` (day-by-day added/removed, estimate and story-point deltas
  from the journals) and `Scrum::ScopeBurndown` (remaining scope carried across
  sprints, added, done, estimated sprints left).
- New `Sprint` series: `Sprint.velocity_rows` (scope and done per sprint), `issues_burndown_by_day` (actual/total/ideal),
  `created_closed_by_day`, `tracker_counts_by_day`, `burnup_by_day` gains `created`
  and `ideal`, `pending_effort_series` gains `total`, and `cycle_time_series`
  accepts `status_ids` to measure from the first entry into chosen statuses. The
  stats JSON exposes the new series (`issues_burndown_by_day`,
  `created_closed_by_day`, `tracker_counts_by_day`, `velocity`, `scope_burndown`).
- UI: `app/views/common/_chart_options.html.erb`, `sprints/_chart_suite.html.erb`
  (velocity bars + four tiles, scope burndown table + tiles, issues burndown,
  created vs closed, tracker cumulative flow, trend lines, cycle time with the
  sigma band), `sprints/_sprint_history.html.erb` on the burndown page, burnup with
  created and ideal lines. 39 locale keys x7.

#### WS10 — REST API parity
- **`agile_sprints`** — new `AgileSprintsController` (`index`, `show`, `create`,
  `update`, `destroy`) at `/projects/:project_id/agile_sprints(/:id)`: filters
  (`name`, `status` open/active/closed, `from`/`to`, `include_shared`), paging,
  `422` on an unparseable date or unknown status, sums (`story_points`,
  `done_ratio`, `estimated_hours`/`spent_hours` behind `view_time_entries`),
  `include=issues`, `status` 0/1/2 and `sharing` 0–4 on create, 204 on update, and a
  delete that keeps the issues and only unlinks them. New `sprints.sharing`
  (migration `20261215090800`) with `shared` kept in step, `Sprint#agile_status`,
  and an overlap validation that is off while the new setting `allow_sprint_overlap`
  is on (default) so existing installations keep their behaviour.
- **`agile_data`** — `GET /issues/:issue_id/agile_data` returns `position`,
  `story_points` and `agile_sprint_id`; `Issue` accepts the nested
  `issue[agile_data_attributes][agile_sprint_id]` form on `PUT /issues/:id.json`.
- **`issues_timeline`** — new `Scrum::IssuesTimeline` and
  `AgileTimelineController#index` at `/agile/issues_timeline`: `issue_ids[]`,
  `fields[...]` (13 fields, `status_id` and `assigned_to_id` by default),
  `from`/`to`, `mode=events|durations`, paging, refs, initial/events/final, durations
  with `span`, `in_status`, `transitions` and `sprint_enters` (the contract gaps —
  `count_only`, `include[]`, real paging, assignee breakdowns, `sprint_member` — are
  closed later in this release, see *Contract and surface gaps closed*). `Issue` now journals every `sprint_id` change into the newest
  journal, which is a prerequisite for the sprint events (no backfill).
- OpenAPI and `scrum.md` document the seven new operations; 3 SECURITY rows;
  7 locale keys x7.

#### WS11 — Delivered progress metric
- New `Scrum::ProjectProgress.for(project, method:)` with four methods
  (`story_points` default when a story-point field is configured, `issue_count`,
  `estimate_hours`, `weighted_priority`), a **size-weighted** parent rollup over
  child projects plus own issues, and breakdowns by tracker, version, priority and
  status. Three settings: `project_progress_method`,
  `project_progress_include_subtasks` (off) and `project_progress_show_in_sidebar`
  (on).
- Surfaces: portfolio board card, project sidebar box, and
  `GET /projects/:project_id/progress.json` (new `AgileProgressController`); 6 locale
  keys x7. The third-party `redmine_project_progress` plugin is not vendored — the
  metric is our own and the docs tell the reader to pick one number.

#### Process gaps closed: goal, close rule, cadence, release burndown
- **Sprint goal** — new `sprints.sprint_goal` column (migration `20261215090900`),
  *Sprint goal* on the sprint form, shown on the board above the columns and on the
  sprint review page, and carried as `goal` by the `agile_sprints` API (read on
  show/index, written on create/update).
- **A sprint cannot be closed with open issues in it** — `Sprint` validates the
  transition to `closed` and answers `error_sprint_close_open_issues` naming the
  count. The close path spills over first (automatic mode, the deadline job), the
  manual path refuses and points at spillover, and `PUT /agile_sprints/:id.json`
  with `status: 2` answers 422. `Scrum::SprintDeadline` falls back to the overdue
  notice when the spillover could not empty the sprint, instead of closing it anyway.
- **Sprint cadence** — `auto_create_next_sprint` (off by default; setting on the
  General & Spillover tab): closing a sprint opens the successor with the following
  name, starting the next working day and lasting as long as the sprint that ended;
  never a second open sprint.
- **Release burndown** — new `Scrum::VersionBurndown` and
  `AgileVersionBurndownController`: remaining story points (or issue count) day by
  day against the ideal line to the version due date, at
  `GET /projects/:project_id/versions/:version_id/burndown(.json)` (permission
  `view_release_plan`, 404 for a version of another project), linked from the
  release plan. OpenAPI and the API guide document operation 96.

#### Contract and surface gaps closed
- **`issues_timeline` honours its contract**: `count_only=1` (total plus per-issue
  event counts), `include[]` section trimming for both modes (unknown sections and
  a section of the other mode answer 422, as does `include[]` with `count_only`),
  real `has_more`/`next_offset` from the total, an event cap that stops at an issue
  boundary and answers 422 ("narrow the window or the selection") when one issue
  alone exceeds it, `by_assignee` and `in_status_by_assignee` in durations mode,
  the assignee as an `{id, type}` object, and `sprint_member` (entered/left) when
  issues are selected by `fields[agile_sprint_id][values][]`, which now also
  matches issues that were in those sprints by journal history.
- **Board card selection and thumbnails**: cards carry `ids[]` checkboxes inside a
  `form[data-cm-url]` with a check-all box and Redmine's own context menu trigger,
  so the standard bulk actions work on the board; cards show the thumbnail of their
  newest image attachment. Inline quick notes were already there.
- **Issue agile history page** (`/issues/:issue_id/history`, `.csv`): every
  journaled change of status, assignee, sprint, done ratio, estimate and story
  points with date and author, plus the time spent in each status. Gated by
  `view_sprint_board` and `Issue.visible`; read-only. New `Scrum::IssueHistory` and
  `AgileIssueHistoryController`; linked from the issue's agile panel. No correction path: journal rows
  are Redmine's own audit record and are not rewritten — a change written without a
  journal (direct SQL, an import) stays invisible to the history and to the charts
  built from it, as the README and the manual say.
- **Delivered progress column**: `ProjectQuery` gains an `agile_progress` column
  (`Project#agile_progress`), so the metric is a column of the project list and of
  its CSV export. New `Scrum::ProjectQueryPatch`.
- **Version page summary**: the release burndown box at the bottom of Redmine's
  version page (`view_versions_show_bottom` hook) for projects running the agile
  module.
- Tests: `test/functional/agile_issue_history_test.rb`,
  `test/integration/version_page_test.rb`, timeline cases for `include`,
  `count_only`, paging, duration breakdowns and sprint values, the project list
  column in `test/unit/project_progress_test.rb`, the board selection markup in
  `test/functional/scrum_pages_test.rb`; the permission guard now also covers the
  agile_sprints, agile_data, agile_timeline, agile_progress, agile_retro_actions,
  agile_dor_*, agile_version_burndown, agile_issue_history and agile_manual
  controllers.

#### Board, chart and AI-access gaps closed
- **Card selection on every board**: the Kanban board and the global board now
  carry the same `ids[]` checkboxes, `form#…-board-form[data-cm-url]` wrapper, check-all
  box and context-menu trigger as the sprint board, so Redmine's bulk actions work
  there too. Sprint cards show the thumbnail of their newest image attachment.
- **Hide closed cards**: one checkbox on each board toolbar toggles a
  `scrum-hide-closed` body class (cards carry `data-closed`), remembered in the
  browser.
- **Saved chart views**: migration `20261215091000`, model `AgileChartQuery`,
  `AgileChartQueriesController` (`/agile_chart_queries`, personal, options JSON),
  apply/save/delete controls in the chart options form, 5 locale keys x7.
- **XML answers** on the three agile REST endpoints: `agile_sprints` (list, show,
  create), `agile_data` and `issues_timeline` answer `Accept: application/xml` as
  well as JSON.
- **Demo parity**: `demo:create` adds a planned sprint that overlaps the one in
  flight (only while `allow_sprint_overlap` is on) and `demo:status` prints the
  overlapping pair count next to the cadence line.
- **AI access (MCP)**: new *AI access (MCP)* box on the **Agile (global)** tab with
  an enable checkbox, the auto-generated endpoint address (`POST /agile_mcp`) and
  a generated access token (`mcp_enabled`, `mcp_token`; generated on the first save
  by `Scrum::SettingsControllerPatch`). New `AgileMcpController` (JSON-RPC 2.0:
  `initialize`, `tools/list`, `tools/call`, notifications, `ping`) and
  `Scrum::McpTools` with six read-only tools over existing code
  (`agile_project_progress`, `agile_sprint_list`, `agile_sprint_velocity`,
  `agile_release_burndown`, `agile_issue_history`, `agile_issue_timeline`), each
  scoped through `Project.visible`; bearer token compared in constant time; no
  vendor name anywhere — any MCP client connects by URL + token.
- Tests: `test/functional/agile_mcp_test.rb` (disabled, bad token, initialize,
  tools/list, tools/call, unknown tool, hidden project, notification, GET 405),
  `test/functional/agile_chart_queries_test.rb`, the selection markup case in
  `scrum_pages_test`, and the permission guard covering the two new controllers.

#### Translations: seven more locales
- New locale files `cs`, `hu`, `it`, `ko`, `pt`, `ru`, `zh-TW`, each carrying the
  full 917-key set. The boards, sprint, backlog, charts, settings labels and the
  new 1.4.0 features are translated (165/163/157/176/162/292/176 keys, counted from
  the files); the remaining keys carry the English text and fall back to English, so
  nothing is faked. Each file states its real translated count in a header comment.
- `test/unit/locale_completeness_test.rb` now checks all fourteen locales and fails
  if a partial locale's stated count drifts from the file (a key identical to
  English counts as untranslated); `test/unit/scrum_settings_tabs_test.rb` expects 14
  locale files.
- README and architecture document which seven are complete and which seven are
  partial.

#### Settings page, help dialog and manual for 1.4.0
- The four settings that shipped without a control now have one on the **General &
  Spillover** tab: *Allow overlapping sprint dates* (`allow_sprint_overlap`) and a
  **Delivered progress** box with *Progress measured by*
  (`project_progress_method`), *Include child issues*
  (`project_progress_include_subtasks`) and *Show progress in the project sidebar*
  (`project_progress_show_in_sidebar`), each with a help line. 8 locale keys x7.
- The settings help dialog (`help/scrum/_settings`) gained three sections: time-boxes
  and sprint dates, readiness and build gates, and delivered progress. 6 locale
  keys x7.
- USER_MANUAL: §6 notes the sprint-overlap rule, §21 lists every setting added in
  1.4.0 with its key, tab, default and effect.
- The **AI access (MCP)** box has a *Generate new token* button next to the token
  field: it asks `POST /agile_mcp/token` (admin only, `AgileMcpTokenController`,
  `Scrum::Setting.generate_mcp_token`) for a fresh 48-character token, fills the
  field and tells the administrator to click **Apply**, so the settings form is
  still the only thing that stores it. No new permission: `require_admin` guards
  the endpoint. 3 locale keys x14.

#### User manual dialog, working contents links and the MCP help
- **The User Manual opens as a dialog, like the *Help* dialog**: the Agile (global)
  tab's *User Manual* link now opens the shipped `USER_MANUAL.md` in the same
  jQuery UI dialog the *?* help uses, on the settings page itself, instead of a
  separate browser window (`window.open` is gone from the partial). The link keeps
  its `/agile/manual` href, so the manual still opens as a page without JavaScript.
  `app/views/agile_manual/_dialog.html.erb` renders the dialog and the new
  `lib/scrum/user_manual.rb` produces the HTML for both surfaces.
- **The manual's Contents links now work**: Redmine's CommonMark formatter draws
  headings without ids, so all 26 `#anchor` links in the manual's Contents jumped
  nowhere (`0` ids in the rendered document); `Scrum::UserManual` adds a GitHub-style
  id to every `h2` (27 ids, all 26 anchors resolve). The one relative file link
  (`README.md#configuration`, a 404 inside Redmine) is now plain text.
- **Settings help covers the newest settings**: the *?* dialog gained an **AI access
  (MCP)** section (off by default, generated address, read-only tools, Bearer token,
  *Generate new token* then Apply, 403/401) and a paragraph on *Create the next
  sprint when a sprint is closed*. 3 locale keys x 14 locales (en 913 keys);
  translated in es/fr/zh/de/pt-BR/ja, English text in the seven partial locales, and
  their header comments now state the real total (913) — the locale guard checks the
  total as well as the translated count.

#### MCP endpoint: XML export and encrypted token
- **Download settings as XML**: the **AI access (MCP)** box carries a
  *Download settings as XML* link, `GET /agile_mcp_settings/export` (admin only,
  `AgileMcpSettingsController`, `Scrum::McpSettingsXml`) sends
  `agile_mcp_settings.xml` — an `<agile-mcp version="1">` document with the endpoint,
  the tool list and the token — with `Cache-Control: no-store`. The token is in clear
  text on purpose: the file is the credential. Without a stored token the link
  redirects back with a message instead of sending an empty document. This is the
  hand-off Sensei's MCP servers screen imports. 4 locale keys x 14 locales (en 917
  keys), translated in es/fr/zh/de/pt-BR/ja and English text in the seven partial
  locales.
- **The MCP token is stored encrypted**: `Scrum::Secret` encrypts and signs it with a
  key derived from `secret_key_base` (`MessageEncryptor`); `Scrum::Setting.mcp_token`
  decrypts it, the settings save encrypts whatever the form posted in clear text
  (`protect_mcp_token!`), and a token stored before encryption is still read as it
  is, so an upgrade does not invalidate the endpoint.

### Tests
- New `test/unit/wip_guard_test.rb` (limit reached, warn policy, block policy, under
  the limit, expedite exemption) and a board-level test in
  `test/integration/scrum_board_flow_test.rb` proving a blocked move leaves the
  status untouched. New `test/unit/sprint_scope_lock_test.rb` (member refused in and
  out, manager allowed, unlocked bypass, not-started and unlocked sprints stay open).
  New `test/unit/sprint_deadline_test.rb` (reminder once, reminder off, overdue
  reported once, close action with spillover, mail subject). New
  `test/functional/sprints_board_check_test.rb` and
  `test/javascript/board_polling.test.js`. New `test/unit/ci_gate_test.rb` (gate
  off, failed build refused, passed build allowed, project without the practice).
  New `test/unit/agile_retro_action_test.rb` and
  `test/functional/agile_retro_actions_test.rb` (page create, blank refused, tick,
  reopen + delete over the API, index stats). New `test/unit/readiness_test.rb`
  and `test/functional/agile_dor_items_test.rb`, plus
  `test/functional/sprints_review_test.rb`. New `test/unit/chart_options_test.rb`,
  `test/unit/trend_test.rb`, `test/unit/sprint_history_test.rb` and
  `test/unit/scope_burndown_test.rb`. New `test/functional/agile_sprints_api_test.rb`,
  `test/functional/agile_data_test.rb`, `test/unit/issues_timeline_test.rb` and
  `test/functional/agile_timeline_test.rb`, plus `test/unit/project_progress_test.rb`.
- `test/unit/scrum_docs_consistency_test.rb` now also holds the README CI paragraph
  to the workflow: it reads `.github/workflows/ci.yml`, counts the jobs and the test
  files in the tree, and fails when the stated numbers drift (they had, at 3 jobs /
  60 Ruby files / 6 JavaScript files against 4 / 109 / 7).
  Its Stability row check now covers the locale count as well (14), so the row
  cannot claim a number of languages the `config/locales` folder does not hold, and
  the test's own header no longer says "seven languages".
- New `test/integration/scrum_settings_page_test.rb` renders the real plugin
  settings page, checks the four previously missing fields and their help dialog
  sections, and saves them through the page. New `test/unit/sprint_close_guard_test.rb` (close refused with an open issue,
  allowed once closed, allowed without issues, a closed sprint still editable),
  `test/unit/sprint_cadence_test.rb` (setting off, successor created, never a
  second open sprint), `test/unit/version_burndown_test.rb` (remaining drops on the
  close day, ideal line, issue-count unit, empty version) and
  `test/functional/agile_version_burndown_test.rb` (page, JSON, 404, 403), plus
  close-refusal and goal cases in `agile_sprints_api_test.rb`,
  `sprints_controller_test.rb` and `sprints_review_test.rb`.
- `test/unit/scrum_settings_tabs_test.rb` now also fails when a setting declared in
  `init.rb` has no field on the settings page: four 1.4.0 settings
  (`allow_sprint_overlap` and the three `project_progress_*` keys) were declared and
  documented but had no control, so an administrator could not change them.

- `test/integration/agile_menu_test.rb` asserts the admin-menu entry by its link and icon (`a[href="/agile"]` + `#icon--agile`) instead of the admin page's `#admin-menu` wrapper and the menu item's class, so it holds whether Redmine's own admin layout or a plugin that replaces it (for example a card-grid admin page) draws the page; a non-admin case pins that the `admin_menu` location stays administrators-only.

### Documentation
- README WIP bullet and settings table, USER_MANUAL section 19, the settings help
  dialog, architecture (lib row), SECURITY 1.4.0 surfaces, version 1.4.0 in the
  seven places.
- README CI section rewritten for four jobs and the real test counts (109 Ruby
  files, 7 JavaScript files), and the new rake job described.

### Fixed
- **The settings help no longer prints raw markup**: the *Before you start* list
  inserted the permissions link with a translated string but without `raw(...)`
  (every other help partial has it), so the dialog showed
  `<a href="/roles/permissions">Administration » Roles &amp; permissions » …</a>`
  as text. The sentence now renders the link.
- **The settings page no longer clips its help text**: two `<nobr>` tags in
  `settings/_scrum_settings.html.erb` (the doer and reviewer post-it colour rows)
  were opened and never closed, so `white-space: nowrap` inherited into every row
  below them and the AI-access hints were cut at the fieldset border instead of
  wrapping. The two tags are now `</nobr>`.
- **The AI access (MCP) box lines up with the rows above it**: as a nested
  fieldset its own horizontal padding pushed its label column 11px right of the
  outer one (measured 42..337 vs 53..348). A settings-scoped rule
  (`#settings .tabular.settings fieldset.agile-mcp-box { padding-inline: 0 }`)
  puts them on the same column; the fields, labels and hints now start where the
  rows above start.
- **`demo:create` no longer fails on a single-user installation**: the pairing
  sessions took the administrator as the fallback navigator, so on a database
  with no other active user the driver and the navigator were the same person
  and the `driver != navigator` rule rolled the whole demo back
  (`Validation failed: Navigator is invalid`). The navigator is now looked up
  without that fallback and the three sessions are skipped when no second
  active user exists; the `lean` summary line counts the sessions and build
  states instead of printing a hardcoded `3 pairing sessions, 2 build states`.

### CI
- New `rake-tasks` job in `.github/workflows/ci.yml`: migrates a clean SQLite
  database, loads Redmine's default data (trackers, statuses, roles, workflows —
  `demo:configure` refuses to run without them), then runs `sprint_deadlines` and
  the whole `demo:configure` / `demo:create` / `demo:status` / `demo:remove` /
  `demo:unconfigure` cycle, grepping each output so a task that silently does
  nothing fails the build. The three existing jobs already glob
  `test/**/*_test.rb` and `test/javascript/*.test.js`, so the new suites run
  without a list to maintain.

## [1.3.2] - 2026-12-15

XP becomes a real methodology with its own dashboard, and the XP practices are
enforced by the server instead of only hidden in the views.

### Changed
- **The XP preset is no longer "everything"**: it is the Scrum cadence plus the XP practices — `sprints, backlog, boards, wip_columns, flow_metrics, releases, retrospectives, pairing, ci_status` — so selecting XP now changes what the project shows. The Lean metrics are not part of XP; a project that wants both adds them as extra practices.
- **`pairing` and `ci_status` are enforced server-side**: `AgilePairSessionsController` requires the `pairing` practice and `POST /agile/ci_status.json` answers 403 when the issue's project does not enable `ci_status`, on top of the existing permission check. A project without a profile keeps every practice.
- **Pairing rules**: the driver and the navigator must be two different people, `ended_at` must be after `started_at`, and only one session may be active on an issue at a time.

### Added
- **User Manual button**: the Agile (global) settings tab opens the shipped `USER_MANUAL.md` in a popup through a new login-only `AgileManualController` at `/agile/manual`; the manual rendered is the file in the repository, so it cannot drift from the plugin.
- **XP backend**: `Scrum::XpMetrics` computes pairing totals (sessions, finished, running, minutes, per member drive/navigate counts, per pair), the build pass rate over the decided builds with the state counts, and the technical-work share of the spike and refactor trackers. New `AgileXpController` (`index`, `pairing`, `ci_history`) at `/projects/:project_id/xp`, `/xp/pairing` and `/xp/ci_history`, `GET /projects/:project_id/xp.json`, `/xp/pairing.json` and `/xp/ci_history.json`, and `GET /issues/:issue_id/ci_statuses.json` for one issue's build history. Read under `view_sprint_board`; no new project module and no new permission.
- **XP UI**: **XP** project menu entry and dashboard (pairing KPI, pairing minutes per member as a column chart, pairs table, build states with a column chart and pass rate, technical-work share), **Build history** page, a **build history list** of the last five states on the issue page, a **Start pairing** link on cards that opens the issue at the pairing panel, the full finished-session list on the issue (was capped at five), help dialogs for the XP dashboard and the Build history page, links from the project statistics page and the Kanban board to the XP dashboard, and a `scrum_column_chart` helper (inline SVG, no JS library).
- **Translations**: 15 new keys per language — XP dashboard and build history labels, help dialogs, the pairing link hint and `label_user_manual` — minus the two removed `agile_menu_icon` keys, so all seven locales hold 752 keys at parity.
- **Demo**: `demo:configure` maps a third tracker as the spike tracker and a fourth (when present) as the refactor tracker, and snapshots both settings for `demo:unconfigure`; `demo:create` adds a spike and a refactor issue in the open sprint and up to four trackers to the demo project; `demo:status` reports the technical-work issues and the configured trackers. README *What `demo:create` builds* documents the rows.

### Fixed
- **Demo custom fields were never attached to a tracker**: `Issue#available_custom_fields` intersects the project's fields with the tracker's, and `demo:configure` created **Story points** (and the new **Class of service** / **Blocked**) fields with `is_for_all` only, so no issue carried a single value — story points on the board were blank. The fields are now created for every tracker.
- **`demo:create` now seeds the newer settings-driven surfaces**: the project gets the Scrum preset plus the Lean and XP extras, the first open PBI is **Expedite**, the second **Fixed date** and one open task is **Blocked**, so the class-of-service chip, the WIP exemption and the blocked-days chip have data; `demo:configure` creates the **Class of service** list field and the **Blocked** boolean field and snapshots both; `demo:status` prints the practices, the blocked count and the non-standard class-of-service count; `demo:unconfigure` names the field it deletes instead of always calling it the story-points field.
- **The demo project had no members**: `demo:create` built a private project without a single `Member`, so the Members tab showed *No data*, `project.members.first` gave no assignee, the effort loop created nothing and a non-administrator could not open the demo at all. The task now adds the author as manager and up to three active users as developers, and `demo:status` / `demo:remove` report the member count.
- **`demo:create` wrote `SprintEffort` rows without a `date`**: `sprint_efforts.date` is not nullable and efforts are per day, not per sprint — the loop only stayed hidden because the project had no members. It now writes one row per member per working day of the sprint.
- **The Methodology settings tab printed its licence header as text**: the first line of the partial was `# Copyright ...` outside an ERB comment, so the copyright line showed above the methodology form; it is an ERB comment now.
- **`agile_menu_icon` was a switch that made the icon vanish**: the icon is part of the Agile entry and is now always rendered; the setting, its checkbox, its locale keys and the *icon can be disabled* menu test are gone.
- **`label_enable_global_board` said "Show Global Board in top menu"** although the switch only adds the Global board link to the Agile hub (`/agile`); the label reads *Show the Global board in the Agile hub* now, in all seven locales.
- **The Agile hub listed no Lean or XP link**: `/agile` now adds **Lean** when the project enables `flow_efficiency` and **XP** when it enables `pairing`, so both dashboards are reachable from the single Agile entry.
- **The settings help dialog described the removed icon option and the old board label**: the *General & Spillover*, *Sprint Board & Trackers* and *Charts & PBI Display* summaries now match the fieldsets, and the Agile (global) section describes the hub link and the User Manual button. Seven locales updated.
- **`demo:create` failed after committing again** for the same reason as before: the technical-work counter was assigned inside the transaction block, so the summary raised `NameError` on an already committed demo.
- **`scrum_column_chart` divided by zero** when no colours were passed (empty colour list indexed with `%`), which made the first XP dashboard render fail; the empty case now falls back to the shared chart palette.
- **Issue-page flow history looked up `IssueStatus` per row** (N+1); the statuses are loaded once per page.
- **CI history header used the non-existent `label_time` key** and would have shown *translation missing*; it uses the core `label_date`.
- **`agile_ci_statuses#index` answered 403 without the scrum module enabled** — the permission mapping is module-scoped, so the test enables the module (behaviour is correct, not a code change).

- New `test/functional/agile_manual_test.rb`; `agile_overview_test` checks the Lean and XP hub links against the methodology profile, `scrum_schedules_page_test` the User Manual link and the removed icon checkbox, `agile_menu_test` the always-present icon, plus `test/unit/xp_metrics_test.rb` and `test/functional/agile_xp_test.rb`; `agile_methodology_profile_test` pins XP ≠ all practices and XP plus Lean extras, `agile_pair_session_test` the new pairing rules, `agile_pair_sessions_test` and `agile_ci_statuses_test` the practice gates and the build-history endpoint, `issue_agile_panel_test` the build-history list, `openapi_test`/`scrum_permissions_test`/`scrum_docs_consistency_test`/`locale_completeness_test` the new operations, controller and keys.

### Documentation
- README (XP dashboard section, XP in the methodology tables, "not modelled" note, API rows and counts), USER_MANUAL section 23 rewritten (the XP dashboard, the pairing rules, build history, what is not modelled), architecture (`Scrum::XpMetrics`, twenty controllers, XP access row), SECURITY.md newer surfaces 1.3.2, scrum.md and openapi rows, CHANGELOG and RELEASE_NOTES. Version is 1.3.2.

## [1.3.1] - 2026-12-15

Lean becomes a real methodology instead of a copy of Kanban, and the methodology
profile is enforced by the server instead of only hiding the menu entries.

### Changed
- **The methodology profile is enforced, not only hidden**: a practice the profile does not enable now answers 403 to the page and to the JSON API. `Scrum::PracticeGate` (mixed into `ApplicationController`) guards `SprintsController` (`:sprints`), `ProductBacklogController` (`:backlog`), `ScrumController#stats` (`:sprints`) and `AgileKanbanBoardsController` (`:boards`, the flow page `:flow_metrics`). A project without a profile keeps every practice.
- **Preset plus extra practices**: `agile_methodology_profiles.extra_practices` (comma-separated, unknown names dropped on assignment) lets any preset be extended — Scrum plus the Lean metrics, Lean plus XP pairing — from the Methodology tab checkboxes and through `agile_methodology_profile[extra_practices][]` on the API. `PUT` replaces the profile, so an omitted extra list clears it.
- **Lean is no longer identical to Kanban**: the Lean preset is the Kanban board plus `flow_efficiency`, `wait_times`, `wip_age`, `rework` and `value_stream`.

### Added
- **Lean module — backend**: `Scrum::LeanMetrics` computes flow efficiency (active work over lead time, or cycle over lead when no stage is classified), wait/queue time share with the queue statuses that produce it, WIP age (average, max, five oldest), rework rate (backward stage moves), Little's Law forecast and the value stream (stage dwell and share). New `agile_lean_settings` table and `AgileLeanSetting` (per project: `flow_efficiency_target` default 40, `waste_custom_field_id`). New `stage_type` column on `scrum_board_columns` (`working` default, `waiting` = queue). New `AgileLeanController` — Lean dashboard, Value stream page, settings update — at `/projects/:project_id/lean`, `/projects/:project_id/lean/value_stream`, `GET`/`PUT /projects/:project_id/lean.json` and `GET /projects/:project_id/lean/value_stream.json`; read under `view_kanban`, settings under `manage_agile_methodology`, no new project module and no new permission.
- **Lean module — UI**: **Lean** project menu entry and dashboard (flow efficiency against target, wait share, WIP age, rework, forecast), **Value stream** page, **Project → Settings → Lean** tab (flow-efficiency target, waste reason field), board column editor **Stage type** select with a **Queue** badge in the column header, Lean panels on the board flow page (flow efficiency, wait time, WIP age, rework, forecast) and the same fields in the board flow JSON when the practices are enabled, age-in-status and blocked-days chips on cards, and an issue **flow history** panel (days per status, working or queue).
- **Demo tasks cover the newer artefacts**: `demo:create` marks the first board column as a queue stage, sets a Lean flow-efficiency target of 60 %, adds two Definition of Done lines and ticks them on a closed PBI, three pairing sessions and two build states, and moves each closed PBI through a working status so the Lean metrics have a queue span to measure; `demo:status` reports the Lean target, queue columns, methodology, DoD lines, pairing sessions and build states; `demo:remove` prints the same counts before `project.destroy` removes them. README *What `demo:create` builds* documents the new rows.
- **Translations**: 48 new keys per language — Lean labels, help dialogs for the Lean settings tab and the two Lean pages, stage types and metrics — in all seven locales (739 keys each at parity).

### Fixed
- **`demo:create` crashed after committing**: `project`, `sprints`, `pbi_count` and `task_count` were assigned inside the transaction block, so the summary lines after it raised `NameError` (leaving a committed demo project but a stack trace and no summary). The variables are declared before the transaction now.
- **Deleting an issue left its build states behind**: `Issue` had `has_many :agile_pair_sessions` and `:agile_dod_checks` with `dependent: :delete_all` but no `has_many :agile_ci_statuses`; added with a test.
- **Deleting a project left project-scoped plugin rows behind**: `agile_methodology_profiles`, `agile_lean_settings` and `agile_dod_items` have no foreign key and were not removed by `project.destroy`; `ProjectPatch` now deletes them, so `demo:remove` and ordinary project deletion leave no orphans.

### Tests
- New `test/unit/lean_metrics_test.rb`, `test/unit/agile_lean_setting_test.rb`, `test/functional/agile_lean_test.rb`, `test/integration/practice_gate_test.rb` and `test/integration/project_methodology_settings_test.rb` (403 by profile for page and JSON, 200 without a profile, boards and flow still reachable); `agile_methodology_profile_test` covers the Lean set and extra practices, `agile_kanban_boards_test` the column stage type and the Lean flow JSON, and the OpenAPI, permission, docs and locale guards are updated.

### Documentation
- README (Lean section, Choosing a methodology, Lean settings, board flow and API rows), USER_MANUAL section 25 *Lean flow* (FAQ becomes section 26), architecture (models, lib, controllers, tables), SECURITY.md newer surfaces, CHANGELOG and RELEASE_NOTES. Version is 1.3.1.

## [1.3.0] - 2026-12-14

Agile delivery over one installation: a working global board, lean flow metrics,
classes of service, server-side saved views with colour rules, multi-board Kanban,
a program board, and Gantt scheduling on a working-day calendar with a critical path.

### Changed
- **CI reports every failing test file**: the Ruby job previously ran the test files in a `for` loop under `set -e`, so it stopped at the first red file and the rest of the suite was never exercised — one push could only ever reveal one problem. It now runs every file, annotates each failure and fails the job once at the end; the JavaScript job also syntax-checks `assets/javascripts/*.js` with `node --check` before the tests.

### Added
- **XP, DoD and flow surfaces in the UI**: the card chips — *Spike* / *Refactor*, build state and a running *Pairing* chip — now render on the sprint board, product backlog and Kanban cards; the issue page carries the **Definition of Done** checklist (ticks save through `PATCH /issues/:issue_id/dod_checks`, guarded by `edit_issues` with no new permission), the **Pairing sessions** panel (start with a driver and a navigator, stop, list the last five sessions with their minutes) and the **Build status** panel (state, time, ref, *Build details* link); the issue form shows the DoD lines as a reminder; the Kanban board has a **Build state** filter and its **flow metrics** page now draws throughput, WIP, a cumulative flow diagram and a cycle-time chart with a p50–p85 band, and is linked from the boards list and from the board; the WBS and the product backlog have a **Work type** filter; the project statistics page has a **Technical work** table (spikes, refactorings, pairing sessions and minutes) and the statistics JSON a `technical_work` object.
- **Translations complete**: every UI label and all 123 `help_*` keys the help dialogs and settings help tabs render are now translated in German, French, Japanese, Brazilian Portuguese and Chinese — the help text came from the same wording as the hand-written Spanish twins, and Spanish was already complete. Words that stay identical in a language (Scrum, Kanban, Cron, Boards, Definition of Done) are the same word, not leftovers, and the locale parity test still holds at 691 keys in each of the seven files.
- **Board flow metrics**: `Scrum::BoardFlowMetrics` computes throughput, WIP and cycle time with p50 and p85 for any set of issues and date range, so a Kanban board without sprints is measurable: `GET /projects/:project_id/kanban_boards/:id/flow.json` and a board flow page, gated by `view_kanban`. **Definition of Done checklists**: per-project `agile_dod_items` and per-issue `agile_dod_checks`; with `dod_enforce` on, closing an issue with unticked required lines is refused, while a project without lines keeps the older all-children-closed rule. New project settings tab, permission `manage_dod_items`, and `GET`/`PUT /projects/:project_id/agile_dod_items.json`. Three API operations added (one for the board flow, two for the Definition of Done), bringing the document to 76 operations.
- **XP practices, first half**: two new settings — `spike_tracker_ids` and `refactor_tracker_ids` — mark technical work, with `Issue#is_spike?` / `is_refactor?`; `agile_pair_sessions` records who drove, who navigated and for how long (`POST /issues/:issue_id/pair_sessions.json`, `POST /issues/:issue_id/pair_sessions/:id/stop.json`, `GET` to list, permission `log_pair_session`); `agile_ci_statuses` stores the newest 50 build states per issue and `POST /agile/ci_status.json` accepts them from a pipeline authenticated by the new `ci_token` setting, compared in constant time. Four API operations added, documented in `openapi/scrum.yml`, README and `scrum.md`.
- **Methodology profile per project**: **Project → Settings → Methodology** records whether a project runs Scrum, Kanban, Scrumban, Lean or XP, and the plugin then shows only the artefacts that methodology needs — the Sprint and Product backlog menu entries and settings tabs disappear for a Kanban project. `AgileMethodologyProfile` keeps the practice map, a project without a profile keeps every artefact so existing installations lose nothing, and the profile never hides data or changes permissions. New permission `manage_agile_methodology`, new table `agile_methodology_profiles`, and two API operations (`GET` and `PUT /projects/:project_id/agile_methodology.json`).
- **Help dialogs now come from the locale files**: the help partials carried their sentences as hardcoded English with hand-written `.es` twins, so only two of the seven languages were covered and each pair could drift. Every sentence is now a `help_*` key (interpolating the settings, permissions and effort links), the Spanish text was moved into `es.yml` word for word and the 16 duplicated `.es` partials were deleted, so there is one source per language. German, French, Japanese, Brazilian Portuguese and Chinese now carry translated help text as well (see *Translations complete* above); translating them needs no code change. A new test fails the build if any help partial contains hardcoded prose again.
- **Document consistency test**: `test/unit/scrum_docs_consistency_test.rb` checks that every settings key declared in `init.rb` appears in README or USER_MANUAL, that the manual's table of contents points at its own headings, that every rake task is documented in README, and that every label the settings page renders is translated in all seven locales. It found one real drift on its first run: USER_MANUAL's TOC entry 18 pointed at `#18-portfolio`, an anchor that no longer exists because the heading became *Portfolio and the Agile hub*; the entry is corrected. README's *Running the tests* section listed 61 `ruby -Itest` lines covering only 25 of the plugin's 62 test files, the same block repeated several times; it now names the three plugin rake tasks, a single-file example and a directory loop, so the list cannot fall behind the suite again.
- **Demo settings are a separate, reversible step**: `demo:configure` sets the five installation-wide settings the demo needs — story points custom field, PBI trackers, task trackers, task statuses and PBI statuses — and stores every previous value in the new `agile_demo_setting_snapshots` table, because a blank setting makes the sprint board filter on empty tracker and status lists and render no PBIs or tasks at all. `demo:unconfigure` writes the snapshot back, keeps any key changed after configuring and reports it instead of reverting it, and deletes the **Story points** field only when `demo:configure` created it and no issue holds a value in it.
- **Demo tasks guard against an uninstalled plugin**: after `redmine:plugins:migrate NAME=Agile_Redmine_plugin VERSION=0` the tables are gone, so all five demo tasks now report which tables are missing and point at the migration task instead of raising a database error; README documents the uninstall/reinstall/demo sequence.
- **Plugin identity renamed to `Agile_Redmine_plugin`**: the directory, the registered plugin id, `Setting.plugin_Agile_Redmine_plugin`, `plugin_assets/Agile_Redmine_plugin`, the rake namespace `redmine:plugins:Agile_Redmine_plugin:*`, the CI paths and every repository URL now use `Agile_Redmine_plugin` / `Arean82/Agile_Redmine_plugin`, and the display name stays *Agile Redmine plugin*. Redmine keys plugin settings by id, so an existing install has to re-enter its settings after the rename, and `bundle exec rake redmine:plugins:migrate NAME=Agile_Redmine_plugin` is the identifier from now on. The project module name `scrum`, the `Scrum::` Ruby namespace and the permission names are unchanged.
- **Demo data tasks**: `redmine:plugins:Agile_Redmine_plugin:demo:create` builds a self-contained demo project (`agile-demo`) with every Agile module enabled, a product backlog, two closed sprints with real journal history and one open sprint, PBIs with child tasks, story points, efforts, a retrospective, `precedes` dependencies, a named Kanban board with WIP limits and policies, and a saved board view; `demo:status` reports what exists and `demo:remove` deletes exactly that project. The identifier is configurable with `DEMO_PROJECT`. README documents all five and the rollback caveat that `plugins:migrate VERSION=0` drops plugin tables and the demo project's contents, but not the project row itself, which lives in Redmine's own `projects` table.
- **Settings help made accurate**: the help dialog is titled *Agile plugin settings help* and now describes the four tabs as they are laid out - trackers, custom fields, WIP limits, column policies and Gantt holidays are on *General & Spillover*, while statuses, post-its, speed thresholds and project totals are on *Sprint Board & Trackers*. Two false statements were removed: that a WIP limit of zero disables a status warning (it falls back to the plugin-wide limit), and that the story-points field lives on the charts tab. README and USER_MANUAL regroup the same settings to match.
- **Portfolio ordering**: a dropped card also records its position, stored in `scrum_portfolio_orders` (plugin table, no change to Redmine's `projects`), and the board sorts by it with alphabetical fallback (`ScrumPortfolioOrder.record!`, `.sort_projects`). The update endpoint accepts an optional `position`.
- **Documentation and contract tests**: `openapi/scrum.yml` grew from 58 to 67 operations (multi-board, program board, saved views, Gantt preview/undo), the README counts and testing section match the code again, the settings help title and body corrected in all seven locales, and a new test fails when an action registered with `accept_api_auth` is missing from the document.
- **Gantt preview and undo**: `reschedule_preview` returns the changes a shift would make without writing anything; every applied shift records its previous dates in `scrum_gantt_reschedules` so `undo_reschedule` can restore them (dates only, no issue deletion).
- **Dependency graph**: `Scrum::DependencyGraph` lays the issues out in layers by longest dependency path and the dependency-check page draws it as SVG with arrows, alongside the existing matrix; the JSON payload carries `graph`. Cycles are laid out without hanging.
- **Program board** at `/agile/program`: epics across the open sprints with per-sprint `closed/total`, login-only and filtered to visible projects, with JSON.
- **Multiple Kanban boards per project**: `scrum_boards` and `scrum_board_columns` (migrations + `ScrumBoard` / `ScrumBoardColumn`), `AgileKanbanBoardsController` with board and column CRUD scoped to the project, per-column WIP limit and policy with fallbacks to the plugin-wide settings, a board that falls back to task statuses until columns are defined, drag-and-drop through the existing move endpoint, JSON for `index`/`show`, and tests for the model and every action.
- **Server-side saved board views with colour rules**: `scrum_board_queries` (migration + `ScrumBoardQuery`) stores a user's filters and colour rules, `ScrumBoardQueriesController` exposes index/create/update/destroy scoped to the record owner (404 for anyone else), and the global board's browser-local presets were replaced by them. Colour rules match class of service, priority, tracker or assignee, with the rule editor and matcher (`scrumColorFor`) tested.
- **Gantt scheduling**: `Scrum::WorkingCalendar` counts working days (Redmine's non-working weekdays plus the new `gantt_holiday_dates` setting, invalid entries ignored); `Scrum::GanttCriticalPath` runs a forward/backward pass over `precedes` and `blocks` relations and reports slack per issue, refusing to invent a path when the graph has a cycle; `Scrum::GanttRescheduler` pushes successors when an issue is moved so a dependency is never violated. Critical rows are drawn in orange with a legend, and the Gantt JSON exposes `critical_path` and `critical_path_cycle`.
- **Classes of service and column policies (Kanban canon)**: a configurable list custom field supplies the class of service; `expedite` gets a badge, sorts first on the sprint board and is exempt from WIP limits on the sprint board, Kanban and global board. Per-status column policies print on each column header. New settings `class_of_service_custom_field_id` and `column_policies` (`Sprint#scrum_class_of_service`, `#scrum_expedite?`, `#scrum_counts_towards_wip?`).
- **Lean flow metrics on the sprint stats page**: throughput per working day, a control chart of per-PBI cycle time with its mean, and flow efficiency (cycle ÷ lead time). `Sprint#throughput_by_day`, `#cycle_time_series` and `#flow_efficiency` are also in the stats JSON.
- **WBS filters and tree controls**: the standalone WBS page filters by Sprint and Tracker (combinable), keeps the descendants of a matching root, and its collapse/expand markers now work — they were inert spans before. The JSON endpoint reports the active filters.
- **Global board is a working board**: cards are draggable with workflow checks (allowed columns highlight, blocked columns stripe and refuse), cards move by keyboard (`←`/`→`), every column carries the per-status WIP limit with a red exceeded state, and assignee/priority swimlanes regroup the cards. The page was a read-only roll-up before.
- **Agile (global) settings tab**: the master switch, the global board toggle, the menu location, caption and icon now sit on their own fourth settings tab instead of the bottom of another tab, and the settings page no longer renders them below the plugin footer.
- **Settings help rewritten and translated**: the help dialog documents the four tabs, the Agile master switch and its consequences, per-status WIP limits and the Sidekiq requirement for schedules, and every string now goes through i18n in all seven locales.

### Fixed
- **Seven defects fixed in the new phases**: the Methodology settings tab rendered no Help link because `render_scrum_help` had no branch for it — a methodology help dialog now exists, and the DoD tab has a real help dialog instead of reusing field labels, both translated in all seven locales; the DoD settings form posted a blank `required[]` value for every new row, so a line added through the UI was saved as optional — the form now posts one `required_flags[index]` per row while the API's `required[]` list still works; clearing every DoD row left the old lines in place because the delete was guarded by `keep.any? || labels.empty?` — clearing all rows now removes them; `POST /agile/ci_status.json` raised 500 on an unparseable `reported_at` and stored any string as `url` — the time is parsed with a 422 response and the URL must start with `http://` or `https://`; `error_board_query_not_found` and `label_class_of_service` had no locale entry and rendered `translation missing` — both exist now; README stated 64 settings defaults while `init.rb` declares 67; the pairing model accepted a session without a driver or a navigator, and the manual claimed the XP artefacts were rendered when nothing did — both are corrected.
- **Nine defects fixed**: the settings help dialog is back — the lookup compared `params[:id]` against the old `:scrum` id, so the Help link disappeared from the plugin configuration page without any error, and a test now pins it; `demo:remove` deletes only the demo author's saved view instead of every view carrying the demo name; `demo:create` runs in one transaction, so a failure rolls back and reports why instead of leaving a half-built project that blocks the next run; the tips link names the real page (*Administration » Plugins » Agile Redmine plugin*) in all seven locales; `init.rb` describes what 1.3 actually ships instead of only sprints and burndown; an empty sprint board says why it is empty; the program board reports when it shows only the first 100 epics; and the document test brace-matches the settings block, whose first key sits on the `:default => {` line, so all 67 keys are checked instead of 66. The document test also recomputes the README stability row (API operations, Ruby test files, JavaScript test files) from the tree, because it claimed 60 test files while 62 existed. The API guard found two more defects right after that: `scrum.md` documented only 43 of the 67 operations and gave `PUT` for `update_pbi` and `update_task`, whose routes are `POST`. All 26 missing operations are documented now and the guide is compared to `openapi/scrum.yml` row by row, verbs included. It also found a ninth defect right after the CI run: four pages still loaded `charts.js` with `:plugin => 'scrum'`, so the chart script 404'd on the sprint stats, sprint burndown, product burndown and Scrum stats pages — the asset guard now fails the build on any stale `:plugin` id.
- **Test repairs after the CI run**: the Gantt rescheduler test asserts the plan stays consistent instead of assuming the rescheduler moved the successor, because Redmine's own `after_save :reschedule_following_issues` already cascades; the flow-metrics test writes its rows at database level, since `update_columns` on a record created in the same process persisted nothing and closing the issue made Redmine restamp `closed_on` to today, which put the PBI outside the sprint window; the program test saves the child before the epic's dates and asserts all three attributes the board query needs, and the schedules page test requests the renamed plugin id.

## [1.2.0] - 2026-12-13

Corrective release on top of 1.1.0: the defects found in production use are fixed
here, together with the settings page and help corrections that came with them.

### Fixed
- **Sprint capacity**: `Sprint#capacity_summary` and `#capacity_by_member` called a non-existent `sprint_efforts` association instead of the model's `efforts`, raising `NameError` on every sprint page with capacity data.
- **Planning Poker authorization**: `poker_vote`, `poker_reveal` and `poker_commit` now resolve the issue through the project and check visibility; `poker_commit` also requires the issue to be editable and every poker action rejects non-PBI issues. Previously the actions had no project context and were denied to every user.
- **Cross-project issue writes**: board status changes and WBS re-parent/create-child actions are now scoped to the project's visible issues, so an issue from another project cannot be moved or re-parented.
- **Portfolio drag and drop**: the status endpoint accepts the project identifier used by the page links, so moving a project card works.
- **Kanban test**: the page test asserted on text the template never rendered.
- **Blocker email visibility**: escalation emails are sent only to project members who can see the blocked issue, so private issues are not disclosed.
- **Duplicate board controls**: the sprint board rendered two `scrum-swimlane-select` elements and two change handlers; one select and one handler remain.

## [1.1.0] - 2026-12-13

The single Agile entry and hub, the completed REST API, plugin-owned charts, the
GPLv2 licence, and the WBS, Gantt, Kanban and Portfolio modules.

### Changed
- **REST API completed**: documented operations, every one accepting `X-Redmine-API-Key`. The WBS, Gantt, Kanban, Portfolio and Agile-hub controllers are API-capable, Poker is exposed, and new endpoints cover retrospectives, roadmap, epics, sprint statistics, PBI/task updates, backlog moves, bulk pending effort, time entries and release planning. `test/unit/openapi_test.rb` now fails if a documented operation does not accept an API key.
- **No third-party libraries**: the vendored chart bundles were replaced by plugin-owned SVG charts (`assets/javascripts/charts.js`); burndown, pie and bar charts render from that code, so the plugin bundles no third-party code.
- **Licence**: the plugin is licensed under the **GNU General Public License v2 or later**, matching Redmine. The text lives in `license.txt`; the README badge, the manual and the OpenAPI metadata agree with it.
- Tab switching reads `data-scrum-tab` instead of counting fieldsets by position; the old counter was thrown off by the nested fieldset on the first tab, which put the Sprint Board settings under *Charts & PBI Display*.
- `README.md` and `USER_MANUAL.md` document the four tabs and the global Agile settings as their own section.
- **Agile Gantt is its own module** (`agile_gantt`), no longer sharing Redmine's core `gantt` module. A migration enables *Agile Gantt* for projects that already had Gantt enabled; new projects enable it explicitly.
- **WIP limits are configurable per status** in the plugin settings, falling back to the global limit when a status is blank.
- **Blocker escalation is wired**: `blocker_escalated?` is now used by `Scrum::BlockerEscalator`, which posts a webhook and optionally emails project members once per issue per day (`blocker_escalation_days`, `blocker_escalation_email`).
- **Gantt baselines are readable**: selecting a baseline overlays its dates, and baselines can be deleted.
- **WBS re-parenting has a UI**: drag a row onto another row, or onto the top-level strip.
- **Capacity table on the product backlog**, with a per-member breakdown.
- **Dependency matrix** added next to the dependency list.
- WBS rollup logic moved to the shared `Scrum::WbsRollup`; completion is weighted by estimate.

### Added
- **Modular Project Modules (`scrum`, `wbs`, `agile_gantt`, `kanban`)**: each is an independent `project_module`, allowing a project to enable any combination standalone or coupled together.
- **Work Breakdown Structure (WBS)**: Hierarchical Epic → PBI → Task → Subtask tree with recursive rollups (Story Points, Estimated Hours, Pending Effort, Spent Time, % Done) and inline child creation (`AgileWbsController`, `Scrum::WbsActions`).
- **Agile Gantt**: Project-level timeline view (`AgileGanttController`) with EVM (`PV`, `EV`, `AC`, `CPI`, `SPI`), `AgileGanttBaseline` snapshots, rescheduling, and Sprint boundary overlays when `scrum` is enabled.
- **Agile Kanban**: Standalone per-project Kanban (`AgileKanbanController`, `project_module :kanban`) with modern card UI, WIP limit warnings, search, `My issues`, and swimlane grouping.
- **Portfolio Project Kanban**: Global project-status Kanban (`AgilePortfolioController`) with drag-and-drop status updates, gated by `enable_global_agile`.
- **WIP Limits & Swimlanes**: Per-status `wip_limits` setting and board warning in `SprintBoardActions#change_issue_status`, plus Sprint Board swimlane selector (PBI, Assignee, Priority, Category).
- **Capacity-Based Planning & Async Planning Poker**: `Sprint#capacity_summary` gauge on the Sprint Board, plus `scrum_poker_votes` migration/model and `poker_vote` / `poker_reveal` / `poker_commit` endpoints.
- **Blocker Aging**: `IssuePatch#blocked_days` tracking blocked duration from `JournalDetail` history.
- **Single Agile hub**: One configurable `Agile` menu entry (top, account, administration or hidden, with caption and native icon) opens an Agile hub listing the global board, portfolio and every project's Scrum/WBS/Gantt/Kanban pages.
- **Global Agile Settings**: Added the `Agile` settings section (`enable_global_agile`, `enable_global_board`, off by default) that controls the single configurable Agile menu and the global Board/Portfolio links.
- `test/unit/scrum_settings_tabs_test.rb` and `test/javascript/scrum_settings_tabs.test.js` pin the tab structure, the fieldset-to-tab mapping and the locale key.

### Tests
- `test/functional/api_agile_endpoints_test.rb` exercises the Kanban, WBS, Gantt, Agile-hub and Poker endpoints with a real API token.
- `test/unit/openapi_test.rb` asserts every documented operation accepts an API key (route + `accept_api_auth`).
- `test/javascript/charts.test.js` covers the plugin-owned chart code (line, gaps, pie, bar, empty data).
- `redmine:plugins:Agile_Redmine_plugin:lint` now syntax-checks `.rake` files and parses `openapi/scrum.yml` as well as the locales.
## [1.0.0] - 2026-12-10

### Changed
- **Requirement raised to Redmine 6.0, Ruby 3.3 and Rails 7.2.** Redmine 5 support
  removed; every `Redmine::VERSION` branch for 3.x/5.x deleted.
- Sprint analytics now compute real data instead of approximations: cumulative flow
  is built per working day from journal history, burnup plots scope against
  completion, and lead/cycle time are measured from timestamps.
- Board client behaviour moved from inline `<script>` blocks into
  `assets/javascripts/scrum.js`, bound through `data-*` attributes.
- Settings are read through `Scrum::Setting`; `webhook_url`, `dod_enforce`,
  `show_scope_creep` and `wip_limit` are now declared defaults.
- Burndown series are built once in `Sprint` and shared by the page and the JSON
  endpoint.
- Board header, global board, retrospective, epics and the Mid-Sprint badge are
  translated; 70 additional keys added to `es`, `fr` and `zh`.
- German, Brazilian Portuguese and Japanese locales added, complete for every key;
  seven locales are now at parity.
- Plugin patches are applied through `Scrum::Patches.apply!`, guarded per class so
  it is safe to re-run on every code reload.

### Added
- Board, product backlog and epics rollup are paginated instead of loading every
  PBI at once, and the JSON sprint list accepts `limit` / `offset`.
- Sprint statistics and retrospectives export CSV and PDF as well.
- The sprint board PDF is board-shaped: status columns, with tasks nested under
  their PBI, instead of a flat issue list.
- `openapi/scrum.yml` describes the then-current 19 API operations; a test pins it against the
  router so it cannot drift.
- `redmine:plugins:Agile_Redmine_plugin:lint` syntax-checks every Ruby file, compiles every ERB
  template and parses every locale file; a CI job runs it on each push.
- Rubocop runs in CI with a plugin-local `.rubocop.yml` over the `Lint` and
  `Security` departments. Fixing the 37 offences it found changed real behaviour in
  four places: nine `rescue Exception` clauses narrowed to `StandardError`, a
  `private` marker that never applied to the class methods it preceded, a constant
  declared after `private`, and `Integer(x) rescue nil` replaced by
  `Integer(x, exception: false)`.
- Administrators can create any number of report schedules in the browser:
  scope, audience, cron, timezone and optional PDF, with **Send now**.
  `redmine:plugins:Agile_Redmine_plugin:run_schedules` is the single entry point for the OS
  scheduler; deliveries run as ActiveJob jobs and are capped per run.
- A runner heartbeat table backs a visible warning on the admin screen when the
  scheduler has not ticked recently, and the page states whether the scheduler
  daemon is running or stopped.
- Scheduled mails attach the sprint PDF when the schedule asks for it.
- Failed deliveries are retried with polynomial backoff (5 attempts) and the
  outcome is written to `last_status`.
- Users can stop scheduled reports from **My account**, and administrators can do
  the same from the schedules page. The filter applies to every audience,
  including addresses typed by hand.
- The legacy `monthly_report` path refuses to run while schedules exist, so a site
  cannot send the same report twice.
- PDF export pads or truncates a ragged row to the header width instead of
  silently dropping cells.
- The admin list computes delivery counts in one pass instead of reloading members
  per schedule, and no longer multiplies a project-scoped schedule by every
  project on the site.
- CSV export honours `issues_export_limit`, and its header row is translated.
- The report mailer renders the summary it is given instead of querying sprints
  again, and renders in the recipient's language.
- Webhook delivery is queued as a job instead of an unmanaged thread.
- `run_schedules` takes the scheduler lease, and `last_status_code` gives
  monitoring a stable value.
- Webhooks can be signed: `X-Scrum-Signature: sha256=<HMAC of the body>` from a
  configurable secret.
- Schedules run without any OS cron entry. A background thread inside the Sidekiq
  server performs the tick (configurable interval, default 60 s), guarded by a
  database lease so two processes cannot deliver the same report. Deployments
  without Sidekiq fall back to an after-page-load tick. A **Run scheduler now**
  button triggers a run immediately.
- Sprint board and product backlog export CSV and PDF. The PDF is built on
  Redmine's `ITCPDF` (`Redmine::Export::PDF`), the same class core uses, so no
  gem is added; both formats honour `issues_export_limit`.
- Cards are keyboard operable: `←` / `→` move a focused card to the adjacent
  workflow-permitted status, columns and cards carry ARIA roles and labels, and
  moves are announced through a live region.
- The webhook connects to the address it validated, closing the DNS-rebinding
  window.
- `sprints#epics` preloads child tasks instead of querying per PBI.
- `redmine:plugins:Agile_Redmine_plugin:monthly_report` rake task: the monthly report mailer
  existed but nothing invoked it. The task sends one mail per active project with
  the Scrum module to the configured receivers.
- Board, statistics, roadmap and settings strings are translatable. Titles,
  column labels, prompts and the "note added" message come from the locale files
  instead of being hardcoded English in the views and in `scrum.js`.
- WIP limit per status column is configurable (`Administration > Plugins > Scrum`).
- Named, multiple view presets on the global board (save, load, delete).
- Retrospective content is stored in a dedicated `sprint_retrospectives` table
  instead of the shared plugin settings blob.
- REST contract tests for six documented endpoints, plus regression tests that pin
  every bug fixed in this release.
- Fixtures for sprints, sprint efforts and pending efforts.
- Client-side unit tests (`node --test`) covering drop-target validation and WIP
  thresholds.
- GitHub Actions workflow running the Ruby suite on Redmine 6.0 and 7.0 plus the
  JavaScript tests.
- Report delivery history: every attempt is stored per schedule and project, and
  the admin page shows the most recent three, so a failure stays visible after a
  later success.
- Webhook delivery log with a retry button, so a payload that failed while the
  receiver was down can be resent from the admin page without waiting for the
  next sprint event.
- A user picker for the `users` audience; the audience form previously offered
  only roles, which made that audience unconfigurable.
- Pagination on the report schedules admin page.
- Optimistic locking on report schedules, so two administrators editing the same
  schedule no longer overwrite each other silently.
- `architecture.md`: the plugin's layers, data model, invariants, scheduler
  design, security boundaries and the procedure for adding a feature.

### Fixed
- The sprint board rendered **zero columns** when no board statuses were mapped,
  which is the shipped default: `IssueStatus.task_statuses` was
  `where(id: [])`. An empty mapping now falls back to every open status, and the
  settings page says when the fallback is in use.
- **Spillover moved only the PBIs.** Open tasks were left behind in the sprint
  that had just closed. Tasks now follow their PBI; closed tasks stay where they
  were finished. The API reports `moved_tasks_count` as well as `moved_count`.
- The sprint list API passed `limit` and `offset` straight to SQL: `?limit=-1`
  produced `LIMIT -1`, rejected by PostgreSQL, and a huge value loaded the whole
  table. `limit` is clamped to 1–100 (default 25) and `offset` to ≥ 0.
- The next sprint name was derived with a pattern match. It is now built from
  string operations, with identical prefix/suffix behaviour.
- `project_selector_tree` ran one query per child project on every PBI form
  render; it now uses a single nested-set query.
- An over-long opt-out reason reached the `varchar(255)` column and raised; it is
  truncated on write.
- The scheduler loaded the project list once per schedule per tick; it is now
  loaded once per tick.
- A `users`-audience schedule aborted the whole runner tick: `locale_for` looked
  the recipient up with `User.find_by(:mail => …)`, but Redmine 7 keeps addresses
  in `email_addresses` and the `users` table has no `mail` column, so the query
  raised `PG::UndefinedColumn`. It now uses `User.find_by_mail`.
- `?type=sps` on `sprints#burndown_data` raised `NoMethodError`: inside
  `module Scrum`, a bare `Setting` resolves to `Scrum::Setting`, which has no
  `non_working_week_days`. It is now `::Setting`.
- Cron day-of-week `7` validated but never matched, because `Date#wday` only
  returns 0..6. `0 9 * * 7` was accepted and then never fired; 7 is now folded
  to 0 so it means Sunday.
- The schedules admin page loaded every project's members once per row; members
  are now preloaded once per project for the whole page.
- `change_assigned_to` called `User.find` with an arbitrary id, so a deleted user
  returned 500 instead of leaving the issue unassigned.
- `change_pending_efforts` raised `RecordNotFound` before its own nil guard could
  run, so a stale id returned 500 instead of a clear error.
- The scheduler lease floored the tick interval at 60 seconds while the setting
  and the Sidekiq daemon both allowed 15, so a configured 15-second interval
  silently ran at a minute.
- `sprints#epics` crashed with `AssociationNotFoundError` on `:children`:
  `Issue#children` is a method on the nested set, not an association.
- `Sprint#pbis` and `Sprint#tasks` filtered visibility with
  `select { |issue| issue.visible? }`, running one query per issue; they now use
  the `Issue.visible` scope.
- Sprint-completion email failures were swallowed twice, leaving a broken mailer
  silent; both the enqueue and the inline fallback now log the error.
- The webhook ran inside the sprint-close request; delivery moved to a worker
  thread that logs its own failures.
- `product_backlog#sort` raised without the `pbi` order parameter and renumbered
  PBIs that were not in the submitted order.
- Duplicate `private` declaration in the sprint board actions module.
- `fr` was missing four keys and `zh` fourteen; every locale now defines the same
  key set, and a test enforces the parity.
- `render_api_error` does not exist in Redmine 7, so every API error path returned
  HTTP 500 instead of 422. All call sites use `render_api_errors`.
- `GET /issues/:id/tasks.json` was nested under `resources :projects` and required a
  `project_id`, so the documented URL never matched.
- `authorize` ran before `find_issue` for `pbi_tasks`, leaving `@project` nil and
  denying every user.
- `user_stats` and `burndown_data` never loaded their sprint or project and were
  denied to every user.
- `quick_note` had no project loaded, so the global authorization check denied it.
- `Sprint#spillover_target_destination` called `project.product_backlog`, an
  association that no longer exists.
- Eight actions had no permission mapping and returned 403 for every non-admin:
  `retrospective`, `save_retrospective`, `roadmap`, `epics`, `user_stats`,
  `burndown_data`, `pbi_tasks`, `quick_note`.
- `quick_note` was declared after `private` and was unreachable.
- Double render in `sprints#show` and `product_backlog#show` when the target was a
  product backlog.
- `project_settings_tabs` returned `nil` for users without `manage_sprints`,
  breaking the project settings page.
- `Sprint has_many :issues, dependent: :destroy` destroyed issues when a sprint was
  deleted; it now nullifies. `pending_efforts` cleans up with its issue.
- Time entries could be logged under any user id supplied in the form; the user is
  now taken from the session unless the role may log time for others.
- Product backlog PBI creation bypassed `safe_attributes` and journaling.
- The sprint webhook ran in an unmonitored thread with no timeout; it now uses a
  client with timeouts, scheme validation and private-address blocking.
- Capacity warning double counted a PBI and its child tasks.
- Dead CSS/JS hook targeted classes the board never emits; quick controls now
  attach to the real cards.
- `sort` parsed request keys with a pattern match; it now uses string operations.
- Five missing translation keys produced "translation missing" in the UI.
- Licence text was inconsistent between the file headers and `license.txt`. It is
  now stated in one place: `license.txt`, referenced from the README.
- GitHub Actions wrote its database configuration by patching Redmine's MySQL
  `database.yml.example`, which left `encoding: utf8mb4` in the file and aborted
  `db:migrate` on PostgreSQL. The workflow now writes a self-contained
  PostgreSQL configuration, and the service health check names the database user.

### Security
- A report schedule with a `users` audience could mail project sprint data to a
  user who is not a member of the project. Selected users are now filtered to
  members of the targeted projects at delivery time, and the schedules page
  states how many selected users were skipped.
- A report schedule can only target a project with the Scrum module enabled;
  any other project is rejected by validation instead of delivering an empty
  report on every run.
- The PBI and task create actions assigned the sprint directly, bypassing the
  `safe_attributes :sprint_id` guard that requires `edit_issues`. The assignment
  now requires `add_issues` on the sprint's project.
- `ScrumController` assigned `issue[project_id]` straight from the request before
  saving, so a member of one project could create an issue in any other project,
  with an arbitrary status, priority and assignee. Attributes now go through
  Redmine's `safe_attributes`, and `update_pbi` / `update_task` require
  `editable?`.
- An issue could be attached to another project's sprint by posting `sprint_id`.
  A validation now requires the sprint to belong to the issue's project, or to a
  parent project that shares it.
- CSV exports wrote subject and name text verbatim, so a subject such as
  `=cmd|calc` ran as a formula in Excel, Sheets or LibreOffice. Cells beginning
  with `=`, `+`, `-`, `@`, a tab or a carriage return are now prefixed with an
  apostrophe; numbers are left untouched.
- The webhook address guard parsed only IP literals, so a hostname such as
  `internal.example.com` passed the check and `0.0.0.0` was not covered at all.
- The webhook address guard resolved nothing: it only parsed IP literals, so a
  hostname such as `internal.example.com` passed the check, and `0.0.0.0` was
  not covered. The host is now resolved before the request and refused if any
  resolved address is loopback, link-local, private, carrier-grade NAT,
  multicast or reserved, for IPv4 and IPv6.
- `quick_note` renders JSON but was not registered for API authentication, so an
  API key was rejected. It is now in `accept_api_auth`.

### Documentation
- `README.md` rewritten as a production reference: table of contents, feature
  inventory, requirements matrix, installation and upgrade procedures, the full
  50-key configuration reference, the 17-permission matrix, the complete REST
  endpoint list and a troubleshooting table.
- `USER_MANUAL.md` expanded into an end-user guide covering first steps,
  concepts, product backlog, sprint board, global board, sprint lifecycle,
  spillover, retrospectives, epics, roadmap, analytics, quick notes, keyboard
  shortcuts, permissions and an FAQ.
- `SECURITY.md` added: supported versions, private reporting channels and
  response targets, the authorization and API authentication model, webhook
  egress rules, time-entry attribution and a hardening checklist.

### Removed
- Eleven `.ori`/`.bak` scratch files, two unused `.api.rsb` templates and the
  legacy `IssueQueryPatchLegacy` patch.

## [0.24.0] and earlier

See the repository history before this changelog was introduced.
