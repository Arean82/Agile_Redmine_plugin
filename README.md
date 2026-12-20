# Agile Redmine plugin

**Methodology-neutral agile delivery for Redmine: Scrum, Kanban, Scrumban, Lean and XP on one plugin — pick a methodology per project and the screens follow.**

[![Version](https://img.shields.io/badge/version-1.4.0-green.svg)](https://github.com/Arean82/Agile_Redmine_plugin/releases)
[![Redmine](https://img.shields.io/badge/redmine->=6.0-blue?logo=redmine&logoColor=%23B32024&labelColor=f0f0f0&link=https%3A%2F%2Fwww.redmine.org)](https://www.redmine.org)
[![Ruby](https://img.shields.io/badge/ruby->=3.3-red?logo=ruby&logoColor=white)](https://www.ruby-lang.org)
[![License: GPLv2](https://img.shields.io/badge/License-GPLv2-blue.svg)](license.txt)
[![CI](https://github.com/Arean82/Agile_Redmine_plugin/actions/workflows/ci.yml/badge.svg)](https://github.com/Arean82/Agile_Redmine_plugin/actions/workflows/ci.yml)

*Maintained and developed by **Arean Narrayan** (<arean@synorastudio.in>)*

| | |
| --- | --- |
| **Compatibility** | Redmine 6.0 – 7.x · Ruby 3.3+ · Rails 7.2+ · MySQL, PostgreSQL, SQLite |
| **Licence** | GNU General Public License v2 or later |
| **Stability** | 1.4.0 — 96 documented API operations, 112 Ruby test files, 7 JavaScript test files, 14 locales |

---

## Table of contents

- [Overview](#overview)
- [Choosing a methodology](#choosing-a-methodology)
- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Upgrading](#upgrading)
- [Demo data](#demo-data)
- [Configuration](#configuration)
- [Permissions](#permissions)
- [REST API](#rest-api)
- [Running the tests](#running-the-tests)
- [Troubleshooting](#troubleshooting)
- [Security](#security)
- [Documentation](#documentation)
- [Support](#support)
- [Authors & Maintainers](#authors--maintainers)
- [License](#license)

---

## Overview

The **Agile Redmine plugin** turns a Redmine project into a working Agile
workspace — and it is not tied to one methodology. A project picks **Scrum,
Kanban, Scrumban, Lean or XP** and the plugin then offers the artefacts that
methodology actually uses: sprints and the product backlog, Kanban boards with
WIP limits and flow metrics, retrospectives, XP pairing and build status,
Definition of Done checklists.

Product backlog, sprint planning, a live sprint board, spillover,
retrospectives, roadmaps and executive analytics all run on top of native
Redmine issues — no parallel data store, no separate user directory, no
duplicated permissions.

Issues stay issues. Journals stay journals. Workflows stay the workflows your
team already configured. The plugin adds the Agile layer and leaves Redmine's
model intact, which means existing reports, filters, time tracking and
notification rules keep working.

Compatible with **Redmine 6.x and 7.x** on **Ruby 3.3+** and **Rails 7.2+**.

---

## Choosing a methodology

A project without a profile keeps **every** artefact, which is the behaviour of
every earlier version. To narrow it, open **Project → Settings → Methodology**
(permission `manage_agile_methodology`), pick a methodology and save; the tab
also shows the full matrix of which methodology enables what, and the artefacts
active for the project at that moment.

| Methodology | What the project then offers |
| --- | --- |
| *Not set* (default) | Everything below at once |
| Scrum | Sprints, product backlog, boards, WIP limits and column policies, flow metrics, release plan, retrospectives |
| Kanban | Boards, WIP limits and column policies, flow metrics |
| Scrumban | Sprints, product backlog, boards, WIP limits and column policies, flow metrics, release plan |
| Lean | Boards, WIP limits and column policies, flow metrics, plus flow efficiency, wait time, WIP age, rework and the value stream |
| XP | Everything in Scrum, plus pairing sessions, build status and the XP dashboard. It does **not** turn on the Lean metrics — add them as extra practices if the team wants them |

What the profile gates: the **Sprint**, **Product backlog** and **Kanban** project
menu entries, the **Sprints** and **Product backlogs** project settings tabs, the
**XP panels** on an issue (pairing, build status), the **build-state filter** on a
Kanban board, the **XP** project menu entry and dashboard, and the **chips** on
cards (work type, build state, running pairing).
WBS and Agile Gantt are **not** governed by the profile — they follow their own
project modules. The profile never deletes issues, sprints or boards, never toggles
a Redmine module and never changes permissions; clearing the field restores every
artefact. The same profile is available over the API at
`GET`/`PUT /projects/:project_id/agile_methodology.json`.

---

## Features

### Methodology-neutral delivery

Sprints, boards, WIP limits, flow metrics, WBS and Gantt are independent artefacts:
a project picks Scrum, Kanban, Scrumban, Lean or XP under **Project → Settings →
Methodology** and sees only what that methodology needs. XP adds spike/refactor
trackers, pairing sessions and a build-status signal.


### Sprint board

- **Column-per-status board** built from the issue statuses you map to tasks. If
  you map none, the board falls back to every open status, so it is usable on a
  fresh install without configuring anything first.
- **Workflow-aware drag and drop** — dropping a card highlights only the
  transitions the issue's workflow actually permits, so the board cannot be used
  to bypass Redmine's workflow rules.
- **Live board check** — optional polling (`board_poll_interval_seconds`): the board
  compares a server version string and reloads when another window moved a card,
  pausing while a dialog is open or a field has focus.
- **WIP limits** with live per-column counters and amber/red warnings; the limit
  is set once per installation and the policy decides whether an exceeded limit
  warns (`warn`, default) or refuses the move (`block`); expedite items are never
  counted.
- **Collapsible columns**, including automatic grouping of `Prefix: Name`
  statuses (for example `Dev: Review`, `Dev: Test`) under a shared parent header.
- **Swimlanes** by PBI, assignee, tracker or priority.
- **Card colouring** by tracker, priority or project.
- **Compact card mode** for dense boards.
- **Live search**, assignee filter, *My Tasks* toggle, and due-date filters
  (overdue, today, this week).
- **Pagination** on the board and the product backlog, so a large project does
  not serialise every issue into one response.
- **Keyboard operation**: cards are focusable, and `←` / `→` move a card to the
  adjacent workflow-permitted status. Board columns and cards carry ARIA roles
  and labels, and moves are announced through a live region.
- **CSV and PDF export** of the sprint board, the product backlog, the sprint
  statistics and the retrospective. The board PDF keeps the board's shape — one
  block per status column, tasks nested under their PBI — instead of a flat list. PDF is produced with Redmine's own `ITCPDF`
  (`rbpdf`), the same base class core uses for issue, Gantt and wiki PDFs, so no
  extra gem is involved.
- **Pagination** on the epics rollup, and `limit` / `offset` on the JSON sprint
  list.
- **Inline create and edit** for tasks and PBIs through AJAX modals, with
  attribute inheritance from the parent PBI.

### Product backlog

- Ordered backlog of PBIs with drag-and-drop reordering.
- Optional journal entry on every position change, so reordering is auditable.
- Optional dependency check before a PBI is moved.
- Product burndown across the last *N* sprints.
- Release plan view across sprints.
- Per-PBI display toggles: position, category, version, author, assignee, last
  update.

### Sprint lifecycle

- Sprint CRUD with compulsory start and end dates and uniqueness of name per
  project.
- **Configurable spillover** — *manual* (one click on the board) or *automatic*
  (on sprint close), targeting either the next sprint or the product backlog.
  Unfinished PBIs move together with their unfinished tasks; closed tasks stay
  behind in the sprint they were finished in. Every move is journalled.
- **Capacity planning** — committed effort is compared with the team's declared
  effort, with a warning when a sprint is over-allocated.
- **Definition of Done enforcement** — optionally block closing a PBI while it
  still has open child tasks.
- **Auto-close** — optionally close a PBI when its last task closes.
- **Sprint goal** — *Sprint goal* on the sprint form (`sprints.sprint_goal`) is
  shown on the board above the columns, on the sprint review page, and as `goal`
  in `GET /projects/:project_id/agile_sprints(.json)` and the create/update calls.
- **A sprint cannot be closed with open work in it** — the model refuses the
  close with an error naming how many issues are still open, so the work leaves
  first: manual spillover from the board, automatic spillover before the save, the
  deadline job, or the `agile_sprints` API (which answers 422).
- **Sprint cadence** — *Create the next sprint when a sprint is closed* (off by
  default, `auto_create_next_sprint`): closing a sprint opens the next one with the
  following name, starting the next working day and lasting as long as the sprint
  that ended; it never creates a second open sprint.
- **Time-box enforcement** — one reminder mail before the end date
  (`sprint_due_reminder_days`) and, once the end date has passed, either a
  notification or an automatic close with spillover (`sprint_overdue_action`);
  each sprint is handled once and a rake task
  (`redmine:plugins:Agile_Redmine_plugin:sprint_deadlines`) runs the same check
  from an OS scheduler.
- **Scope lock** — tick *Lock the sprint scope* on a sprint; once the sprint has
  started, only a user who may manage sprints can move work in or out, and
  spillover still works. Before the start date the scope stays open.
- **Scope creep indicator** — flags PBIs added after the sprint start date.
- **Tracked retrospective action items** — each action is a row with an owner, a
  due date and a done date, added, ticked and deleted on the retrospective page or
  over `GET`/`POST /sprints/:id/retro_actions.json` and `PATCH /retro_actions/:id.json`;
  the sprint shows *n open / m done*.
- **Retrospectives** — *What went well*, *What didn't go well* and *Action items*
  stored in a dedicated table.
- **Epic → PBI → task rollup** with story-point progress per hierarchy level.
- **Sprint roadmap** across the project's sprints.
- **Sprint review** — `/sprints/:id/review` collects, from the sprint's own data,
  what finished (count and story points), what carried over, the improvement loop
  (retrospective actions open/done) and the build pass rate, linked from the sprint
  menu.

### Analytics

All charts are drawn by the plugin's own SVG code (`assets/javascripts/charts.js`) and
built from journal history, not estimates:

- Sprint **burndown** by hours and by story points.
- Sprint **burnup** — completed scope against total scope.
- **Cumulative flow diagram** built per working day from status transitions.
- **Velocity** across the last six sprints.
- **Lead time and cycle time** measured from real timestamps, with a rolling
  average and a standard-deviation band once five issues are closed and an optional
  **cycle statuses** filter (measure only from the first entry into the chosen
  statuses instead of from creation).
- **Sprint history** — day by day what changed: issues added or removed, estimated
  hours and story points raised or lowered, built from the journals.
- **Sprints velocity** — scope against done per sprint, with the tiles *Avg scope*,
  *Avg done*, *Last sprint done* and *Completion*; open sprints appear once started.
- **Scope burndown** — remaining scope carried from sprint to sprint, work added,
  work done, and *Estimated sprints left* (remaining scope over the average done).
- **Issues burndown** by count (actual, total, ideal), **created vs closed**,
  **tracker cumulative flow** (closed items included) and **trend lines** (created
  and closed averages per bucket).
- **Release burndown** — one version's remaining story points (or issue count)
  day by day against the ideal line to the version due date, at
  `/projects/:project_id/versions/:version_id/burndown` and as JSON, linked from
  the release plan, and summarised in a box at the bottom of Redmine's own
  version page (`view_versions_show_bottom` hook).
- **Chart options** — every sprint chart takes `unit` (`issues`, `hours`,
  `story_points`) and `interval` (`day`, `week`, `month`, `quarter`, `year`,
  `auto`); non-working days from the Redmine setting are shown next to the form.
- **Saved chart views** — the chart options form also stores a named combination
  of unit, interval and cycle statuses per user (`agile_chart_queries`, one click
  to apply it again). JSON surface: `/agile_chart_queries`.
- The three REST endpoints that speak agile data (`agile_sprints`, `agile_data`,
  `issues_timeline`) answer JSON and XML.
- **Flow metrics** — throughput per working day, a control chart of per-PBI cycle
  time with its mean, and flow efficiency (cycle ÷ lead time), all measured from
  issue timestamps and exposed in the stats JSON.
- Cross-project **global board** at `/scrum/board`: drag-and-drop status changes
  with workflow checks, keyboard move, per-status WIP limits and assignee/priority
  swimlanes, plus **saved views stored on the server** (per user, so they follow
  the account) with **colour rules** that highlight cards by class of service,
  priority, tracker or assignee.
- Project statistics page at `/projects/:project_id/scrum/stats`.
- **Card selection and the standard context menu** — on the sprint board, the
  Kanban board and the global board every card carries a checkbox (`ids[]`) and
  the board is wrapped in the form Redmine's context menu expects, so cards are
  selected (click, Ctrl/Shift-click or the *check all* box) and acted on with the
  ordinary *Bulk edit*, status, assignee, priority and delete actions; sprint
  cards show the thumbnail of their newest image attachment.
- **Hide closed cards** — one checkbox on every board toolbar adds
  `scrum-hide-closed` to the body and hides cards whose status is closed; the
  choice is kept in the browser so a reload keeps it.
- **Issue agile history** — `/issues/:issue_id/history` lists every journaled
  change of the issue's status, assignee, sprint, done ratio, estimate and story
  points with its date and author, plus the time spent in each status; CSV export
  at the same path with `.csv`. The issue page links it, and it needs
  `view_sprint_board` on the issue's project. Read-only by design: journals are
  Redmine's record, so there is no correction path for a change written without a
  journal.

### Delivered progress

A **Delivered progress** metric answers how much of a project is done, weighted the
agile way instead of by status count: `project_progress_method` chooses
`story_points` (closed story points over total, the default when a story-point field
is configured), `issue_count`, `estimate_hours` or `weighted_priority`. A parent
project is the **size-weighted average** of its children plus its own issues, so a
large subproject weighs more than a small one. The number is on the portfolio board
card, in the project sidebar (switchable with `project_progress_show_in_sidebar`),
at `GET /projects/:project_id/progress.json`, with breakdowns by tracker,
version, priority and status, and as the **Delivered progress** column of the
project list (and of its CSV export), which `ProjectQuery` offers next to the
other columns.

### Agile modules (WBS, Gantt, Kanban, Portfolio)

WBS, Agile Gantt, Kanban and the portfolio board are independent project
modules, so a project can enable any combination without enabling Sprints.

- **WBS** — an Epic → PBI → task tree with rolled-up story points, estimated
  hours, pending effort, spent time and completion. Issues can be created under
  a node and dragged to a new parent (or to the top level).
  Filter it by Sprint, Tracker and work type (spikes or refactorings, once those
  trackers are mapped), collapse or expand subtrees, and re-parent by dragging;
  the filters keep every descendant of a matching root.
- **Agile Gantt** — dated bars on a working-day calendar (weekends plus configured
  holidays), **critical path** over the issue dependency graph, EVM (`PV`, `EV`,
  `AC`, `CPI`, `SPI`), sprint overlays when Scrum is also enabled, baselines with
  snapshot comparison, and rescheduling that **pushes dependent issues** so a
  successor never starts before its predecessor finishes.
- **Kanban** — a standalone status board with drag and drop, WIP counters,
  search, *My issues*, swimlanes by assignee or priority, and a new-issue
  shortcut. A project can also run **several named boards**
  (`/projects/:project_id/kanban_boards`), each with its own columns, per-column
  WIP limits and policy text, a **flow metrics** page (throughput, WIP, a
  cumulative flow diagram, a control chart with a p50–p85 band and the matching
  tables) and, when the project profile enables build status, a **build-state
  filter**.
- **Portfolio** — a project-status board for programme-level visibility, with
  drag and drop for administrators; the drop position is stored
  (`scrum_portfolio_orders`) so the board keeps the order you arranged. Enabled by
  the global Agile settings.
- **Program board** — `/agile/program` lays epics against the open sprints and
  shows each epic's progress per sprint, for planning above a single sprint.
- **Lean** — a project that runs Lean gets its own **Lean** page and a **Value
  stream** page, plus Lean panels on the board flow page: flow efficiency against
  a per-project target, wait/queue time share, WIP age (average, max and the
  oldest items), rework rate (backward stage moves) and a Little's Law forecast.
  A board column carries a **stage type** (Working or Queue) so waiting time is
  classified per stage; the Lean settings tab holds the flow-efficiency target and
  an optional waste reason field. Cards show the age in status and the blocked
  days, and the issue page shows the issue's flow history (days per status).
- **One Agile menu** — a single configurable entry, always drawn with the plugin
  icon, opens an Agile hub that lists every global board and every project's
  Scrum, WBS, Gantt and Kanban links plus the Lean and XP dashboards the project's
  methodology enables. The *Agile (global)* settings tab also carries a **User
  Manual** link that opens the shipped `USER_MANUAL.md` in a dialog on the page, the
  same way the *Help* dialog opens; `/agile/manual` renders the same manual on its
  own page for browsers without JavaScript.

### XP practices

Three XP artefacts are drawn where the work is, and all three are also available
over the API:

- **Spikes and refactorings** — map **Spike trackers** and **Refactor trackers**
  on the *General & Spillover* settings tab; issues on those trackers then carry
  a *Spike* / *Refactor* chip on the sprint board, the product backlog and the
  Kanban board, can be filtered in the WBS and the product backlog by work type,
  and appear as a **technical work** slice (count, closed count, story points,
  pairing time) on the project statistics page and its JSON.
- **Pairing sessions** — the issue page starts and stops a session with the
  driver and navigator named, lists the finished sessions with their minutes and
  shows a *Pairing* chip on the card while one is running. Starting needs
  `log_pair_session`. The same data is at `GET`/`POST
  /issues/:issue_id/pair_sessions.json` and `POST
  /issues/:issue_id/pair_sessions/:id/stop.json`.
- **Build gate on close** — *Require a passed build to close a PBI* (off by
  default) refuses closing a PBI in a project that runs the `ci_status` practice
  while the newest reported build is not `passed`; the error names the last state.
  It applies on the board, the issue form and the API, and only when a build has
  been reported at all.
- **Build status** — a pipeline posts `issue_id`, `state`, `token` and optionally
  `ref`, `url`, `reported_at` to `POST /agile/ci_status.json`; the newest 50
  results are kept. The issue page shows the newest state, its time, ref and a
  link to the build details (`http://` / `https://` only), the cards show the
  same state as a chip, and the Kanban board filters by it.

#### The XP dashboard

With the XP profile (or with `pairing` / `ci_status` added as extra practices) the
project menu has an **XP** entry, `/projects/:project_id/xp`, showing for a date
range: pairing sessions and minutes, pairing minutes per member (bar chart), the
pairs that worked together, build states with the **pass rate** (passed over the
passed + failed builds), and the share of technical work (spike + refactor issues
against all issues). **Build history**, `/projects/:project_id/xp/ci_history`, lists
the newest build states reported in the range. The same numbers are at
`GET /projects/:project_id/xp.json` and `GET /projects/:project_id/xp/pairing.json`;
an issue's own build history is `GET /issues/:issue_id/ci_statuses.json` and shows
on the issue page under the newest state.

What the plugin does **not** model, by design: test-first programming (Redmine has
no test data), whole team / on-site customer, coding standards, metaphor and the
40-hour week. Sustainable pace could be derived from time entries but is not
reported.

### Definition of Ready

**Project → Settings → Definition of Ready** holds the criteria a PBI must meet
before it may enter a sprint, one line per row with an optional **Required** flag.
A required line blocks pulling the PBI into a sprint until it is ticked on the
issue, where a **Definition of Ready** box with the progress (`n of m ticked`) is
shown; a user who may manage sprints can override, and a project without lines is
always ready. Lines are also at `GET`/`PUT /projects/:project_id/agile_dor_items.json`.

### Definition of Done on the issue

**Project → Settings → Definition of Done** (permission `manage_dod_items`) lists
the lines an issue must satisfy before it can be closed — one label per row, each
with a **Required** flag. The list is replaced as a whole the same way the API
replaces it at `GET`/`PUT /projects/:project_id/agile_dod_items.json`. With the
`dod_enforce` setting on, closing an issue whose project has items requires every
**required** line to be ticked; optional lines never block, and a project with no
items keeps the older rule (all child tasks closed).

The issue page carries the project's Definition of Done lines as a checklist, a
`done / total` counter and, on the issue form, a read-only reminder of the lines.
Anyone allowed to edit the issue can tick a line — ticking is an issue edit, so it
needs `edit_issues` and uses no extra permission. With `dod_enforce` on, closing
the issue is refused while a **required** line is unticked. Without JavaScript
the checklist posts on Save.

### Notifications

- Sprint-completion email reports (`notify_on_sprint_completed`).
- **Monthly report** delivered by the plugin's own rake task
  (`redmine:plugins:Agile_Redmine_plugin:monthly_report`).
- JSON **webhook** on sprint events with timeouts, scheme validation and
  private-address blocking.

### Internationalisation

Fourteen locale files ship at exact key parity, enforced by a test: every key
exists in all of them.

| Locales | Coverage |
| --- | --- |
| `en`, `es`, `fr`, `de`, `pt-BR`, `ja`, `zh` | **complete** — every key translated |
| `cs`, `hu`, `it`, `ko`, `pt`, `ru`, `zh-TW` | **partial** — the boards, sprint, backlog, charts and settings labels are translated; the remaining keys carry the English text, so Redmine simply shows English for them |

A partial locale says in its header comment how many keys are really translated
(`# Partially translated: N of 917 keys …`), and `test/unit/locale_completeness_test.rb`
fails if that number drifts from the file. Nothing is machine-copied to fake
coverage: a key identical to the English text counts as untranslated.

Help-dialog prose lives in the locale files as `help_*` keys; it is translated in
the seven complete locales and falls back to English in the others. A test fails
the build if any help partial carries hardcoded prose again.

---

## Requirements

| Component | Minimum | Notes |
| --- | --- | --- |
| Redmine | 6.0 | Enforced by `requires_redmine :version_or_higher => '6.0.0'` |
| Ruby | 3.3 | |
| Rails | 7.2 | Bundled with Redmine 6+ |
| Database | any Redmine-supported database | PostgreSQL, MySQL and SQLite all work |
| Node.js | 18 | Only for the client-side unit tests; not needed at runtime |

Developed and tested against **Redmine 7.0.3 / Rails 8.1.4 / Ruby 4.0.9**.

---

## Installation

1. Clone the plugin into your Redmine `plugins/` directory:

   ```bash
   cd $REDMINE_HOME     # your Redmine home directory (or cd /path/to/redmine )
   git clone https://github.com/Arean82/Agile_Redmine_plugin.git plugins/Agile_Redmine_plugin
   ```

2. Run the plugin migrations:

   ```bash
   cd $REDMINE_HOME     # your Redmine home directory (or cd /path/to/redmine )
   bundle exec rake redmine:plugins:migrate RAILS_ENV=production
   ```

3. Restart Redmine (application server, and your process manager if you run
   Passenger or Puma under one).

4. Enable the modules each project needs under **Project → Settings →
   Modules**: **Scrum**, **WBS**, **Agile Gantt**, **Kanban**. The portfolio
   board is global and is switched on under the plugin's **Agile** setting.

5. Configure the plugin: **Administration → Plugins → Agile Redmine plugin →
   Configure**.

No assets need precompiling — the plugin ships its CSS and JavaScript as
standard Redmine plugin assets.

---

## Upgrading

```bash
cd $REDMINE_HOME/plugins/Agile_Redmine_plugin
git pull
cd $REDMINE_HOME     # your Redmine home directory (or cd /path/to/redmine )
bundle exec rake redmine:plugins:migrate RAILS_ENV=production
```

Then restart Redmine. Read [CHANGELOG.md](CHANGELOG.md) first: breaking changes
and required configuration steps are listed per release.

### Upgrading from the `scrum` plugin id

The plugin id, its directory and its rake namespace are now
`Agile_Redmine_plugin` (the display name is *Agile Redmine plugin*). Redmine
keys plugin settings by id, so a plugin previously installed as `scrum` must be
moved and reconfigured:

```bash
cd $REDMINE_HOME/plugins
mv scrum Agile_Redmine_plugin
rm -rf $REDMINE_HOME/public/plugin_assets/scrum   # stale asset copy
cd $REDMINE_HOME
bundle exec rake redmine:plugins:migrate NAME=Agile_Redmine_plugin RAILS_ENV=production
```

The plugin's tables are unchanged, so no data migration is needed. Two things
do not carry over: the settings store (re-enter them on the **Agile Redmine
plugin** configuration page), and every rake invocation
(`NAME=scrum` → `NAME=Agile_Redmine_plugin`, `redmine:plugins:scrum:*` →
`redmine:plugins:Agile_Redmine_plugin:*`). Project modules, permissions and
routes keep their existing names.

To roll the plugin migrations back:

```bash
bundle exec rake redmine:plugins:migrate NAME=Agile_Redmine_plugin VERSION=0 RAILS_ENV=production
```

Rolling back drops the plugin's tables. It does **not** remove the plugin's rows
from Redmine's `settings` table, nor any issue or project data you created while
the plugin was enabled — delete or archive those yourself first.

---

## Demo data

The plugin ships five rake tasks: three build, inspect and remove a **self-contained
demo project**, and two configure and restore the **plugin settings** the demo needs.
Everything the project tasks create lives inside one project; they never write a
global setting. The settings tasks do write them, and they always snapshot the
previous values first so `demo:unconfigure` can put them back.

### Prerequisites

- the plugin installed and its migrations applied (see [Installation](#installation));
- at least one **administrator** account, because the demo writes issues, journals
  and relations;
- one **tracker** and one **open issue status**, because `demo:configure` needs a PBI
  tracker, a task tracker and the board statuses;
- a working Redmine scheduler is *not* required — the demo never enqueues a job.

All five demo tasks check this themselves: if the plugin's tables are missing —
for example after a `VERSION=0` rollback — they print which tables are absent and
tell you to run the migration task, instead of failing with a database error.

### Commands

| Task | Purpose | Safe to repeat |
| --- | --- | --- |
| `…:demo:configure` | Set the plugin settings the demo needs (seven keys when a third and fourth tracker exist), snapshotting the previous values | No — refused while a snapshot exists |
| `…:demo:create` | Build the demo project | No — refused while the demo project exists |
| `…:demo:status` | Report what the demo currently contains, including whether the settings are configured | Yes — read-only |
| `…:demo:unconfigure` | Restore the plugin settings, deleting the custom fields the demo created | Yes — reports “nothing to restore” when absent |
| `…:demo:remove` | Delete exactly the demo project and its saved view | Yes — reports “nothing to remove” when absent |

```bash
# 1. configure the plugin settings (story points field, PBI/task trackers, statuses)
bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:configure RAILS_ENV=production

# 2. build the project
bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:create RAILS_ENV=production

# verify what exists
bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:status RAILS_ENV=production

# undo, in reverse order
bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:remove RAILS_ENV=production
bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:unconfigure RAILS_ENV=production
```

### Why settings are a separate task

The settings — story points custom field, PBI trackers, task trackers, task
statuses, PBI statuses, and the spike and refactor trackers when the installation
has a third and fourth tracker — are stored **once for the whole installation**,
not per project. With them blank the sprint board filters on empty tracker and status lists
and renders no PBIs and no tasks at all, which is why a demo project alone can look
empty.

`demo:create` therefore refuses to touch them, and `demo:configure` does it
explicitly:

- it records the previous value of every key it overwrites, in
  `agile_demo_setting_snapshots`;
- it creates the custom fields the plugin reads only when they are missing — an
  integer **Story points** field, a list **Class of service** field (options
  *Expedite*, *Standard*, *Fixed date*, *Intangible*) and a boolean **Blocked**
  field — and attaches each one to **all trackers**, because a field that is not
  attached to an issue's tracker is invisible to that issue;
- `demo:unconfigure` writes the snapshot back, and **keeps** any key you changed
  after configuring — it reports those keys instead of silently reverting them;
- the custom field is deleted only if the demo created it and no issue holds a value
  in it.

What `demo:configure` chooses: the first tracker by sort order for PBIs, the second
(else the first) for tasks, every open issue status for both status sets, the
**Story points** field for points, the **Class of service** list field and the
**Blocked** boolean field.


### What `demo:create` builds

| Area | Contents |
| --- | --- |
| **Project** | `agile-demo` (*Agile Demo*), private, with the modules **Scrum**, **WBS**, **Agile Gantt** and **Kanban** enabled |
| **Members** | the administrator who ran the task as **Manager** and up to three other active users as **Developer**, so the Members tab, the assignee and the efforts are not empty |
| **Sprints** | one product backlog, **two closed** sprints and **one open** sprint, all dated relative to today |
| **Work items** | 3 PBIs per sprint with 2 child tasks each, plus 8 product-backlog PBIs |
| **Methodology** | the **Scrum** preset plus the Lean and XP extras (`flow_efficiency`, `wait_times`, `wip_age`, `rework`, `value_stream`, `pairing`, `ci_status`), so the Methodology tab is filled and every Lean and XP dashboard stays reachable |
| **Story points** | written to the custom field selected by `demo:configure`; skipped silently when no field is configured |
| **Class of service and blocked** | the first open PBI is **Expedite**, the second **Fixed date**, and one open task is marked **Blocked**, so the expedite chip, the WIP exemption and the blocked-days chip have data |
| **History** | closed items are closed **through a journal** and backdated inside their sprint window, so burndown, cumulative flow and cycle time have real data rather than a status closed from birth; each closed PBI passes through a working status first, so the Lean metrics see a queue span and a working span |
| **Efforts** | one `SprintEffort` per member per **working day** of each sprint (6 hours, weekends skipped), because efforts are stored per day; `PendingEffort` rows for open tasks so capacity and effort charts render |
| **Retrospectives** | filled in on both closed sprints |
| **Dependencies** | a `precedes` chain in the open sprint, so the Gantt **critical path** and the dependency graph have edges to draw |
| **Kanban** | a board named *Demo delivery board* with four columns, WIP limits, one column policy and the first column marked as a **queue** stage (`stage_type: waiting`) |
| **Lean** | `AgileLeanSetting` with a flow-efficiency target of 60 %; the queue column above plus the journal stops make the Lean dashboard show flow efficiency, wait time and the value stream instead of zeros |
| **Definition of Done** | two lines (*Tests pass* required, *Code reviewed* optional), both ticked on the first closed PBI |
| **XP practices** | three pairing sessions on an open PBI (one running, two finished) — skipped when the installation has no second active user, because a session needs two different people — two build states (one passed, one failed) with a build URL, and — once `demo:configure` has mapped a third and fourth tracker — one spike and one refactor issue in the open sprint |
| **Saved view** | a global-board view *Demo: expedite first* with a colour rule |

Open `/projects/agile-demo` after the task completes: the backlog, board, WBS,
Gantt, Kanban, Lean, XP, project settings and the Members tab all have content.

### Reinstalling after an uninstall

A rollback with `VERSION=0` drops the plugin's tables and everything in them — but
**not** the demo project itself, because `projects` is a core Redmine table. What
survives is an empty project row: its sprints, PBIs, tasks, board and saved view were
all stored in the dropped tables. Delete it before rebuilding, otherwise
`demo:create` refuses a project that already exists:

```bash
cd $REDMINE_HOME
bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:status RAILS_ENV=production   # reports the leftover
```

After the migration below, `demo:remove` deletes the leftover project; before the
migration it cannot, because it needs the plugin tables to count what it removes.
To get back to a working demo:

```bash
cd $REDMINE_HOME
# 1. recreate the plugin tables
bundle exec rake redmine:plugins:migrate RAILS_ENV=production
# 2. delete the leftover demo project, if any
bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:remove RAILS_ENV=production
# 3. configure the settings again - the old setting row was keyed by the previous
#    plugin id, so the renamed plugin starts with defaults only
bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:configure RAILS_ENV=production
# 4. rebuild the demo
bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:create RAILS_ENV=production
```

Removing the demo project on its own does **not** drop tables; use
`demo:remove` for that and keep the plugin installed.

### Customising the demo

| Variable | Default | Effect |
| --- | --- | --- |
| `DEMO_PROJECT` | `agile-demo` | Project identifier the task creates and removes |
| `DEMO_PROJECT_NAME` | `Agile Demo` | Project name shown in the UI |

```bash
DEMO_PROJECT=demo2 DEMO_PROJECT_NAME="Demo two" \
  bundle exec rake redmine:plugins:Agile_Redmine_plugin:demo:create RAILS_ENV=production
```

### Safety guarantees

- `demo:remove` resolves the project by the identifier in `DEMO_PROJECT` and
  deletes **only** that project, its issues, sprints, boards, efforts,
  retrospectives and relations, plus the single saved view named above. It never
  removes a project it did not create.
- `demo:create` refuses to run while that identifier exists, so it cannot
  duplicate data or overwrite a real project.
- The demo writes no global settings and changes no existing user account.
- Removal is permanent: it does not archive. Take a database backup first if the
  instance is not disposable.

---

## Configuration

Settings live under **Administration → Plugins → Agile Redmine plugin → Configure**, split into
four tabs: **General & Spillover**, **Sprint Board & Trackers**, **Charts & PBI
Display** and **Agile (global)**. All four are installation-wide: the values apply
to every project that uses the plugin. 67 defaults are declared in `init.rb`; every
value below is read through `Scrum::Setting`.

### Methodology profile (per project, not in the plugin settings)

**Project → Settings → Methodology** (permission `manage_agile_methodology`) picks the
methodology the project runs, and the plugin then shows only the artefacts that
methodology needs. It never hides data and never changes permissions.

| Methodology | Enabled artefacts |
| --- | --- |
| *Not set* | Everything — the behaviour of every earlier version, and the default |
| Scrum | Sprints, product backlog, boards, WIP limits and column policies, flow metrics, release plan, retrospectives |
| Kanban | Boards, WIP limits and column policies, flow metrics |
| Scrumban | Sprints, product backlog, boards, WIP limits and column policies, flow metrics, release plan |
| Lean | Boards, WIP limits and column policies, flow metrics, plus flow efficiency, wait time, WIP age, rework and the value stream |
| XP | Everything in Scrum, plus pairing sessions, build status and the XP dashboard (not the Lean metrics; add those as extra practices) |

What the profile gates: the **Sprint**, **Product backlog** and **Kanban** project
menu entries, the **Sprints** and **Product backlogs** project settings tabs, the XP
panels on an issue (pairing, build status), the **build-state filter** on a Kanban
board, the **XP** project menu entry and dashboard, and the chips on cards (work
type, build state, running pairing). WBS and
Agile Gantt are independent project modules and are not governed by the profile. It
never hides data, never toggles a Redmine module and never changes permissions. The
same data is available over the API at
`GET`/`PUT /projects/:project_id/agile_methodology.json`.

### Lean settings (per project, not in the plugin settings)

**Project → Settings → Lean** (shown when the project's methodology enables the
Lean practices) holds the **flow-efficiency target** (percent) and an optional
**waste reason field** (a list custom field). The wait/queue classification is
not a global setting: each board column carries a **stage type** — *Working* or
*Queue* — set in the column editor on the Kanban board, so the same status can be
a queue on one board and active work on another. The same settings are available
at `GET`/`PUT /projects/:project_id/lean.json`.

### General & Spillover

Everything the plugin reads to decide *what work is what*, plus delivery and the
new-sprint defaults.

| Setting | Default | Purpose |
| --- | --- | --- |
| `render_plugin_tips` | on | Show inline help tips |
| `spillover_mode` | `manual` | `manual` or `automatic` on sprint close |
| `spillover_target` | `next_sprint` | `next_sprint` or `backlog` |
| `notify_on_sprint_completed` | off | Email the sprint report on close |
| `monthly_report_enabled` | off | Enable the monthly report mailer |
| `monthly_report_receivers` | empty | Recipient list for monthly reports |
| `webhook_url` | empty | JSON endpoint notified on sprint events |
| `webhook_secret` | empty | Shared secret sent with webhook calls |
| `ci_token` | empty | Shared secret a pipeline sends as `token` to `POST /agile/ci_status.json`; empty disables the endpoint |
| `ci_gate_closing` | off | Refuse closing a PBI while the newest reported build is not `passed` (projects that run the `ci_status` practice only) |
| `spike_tracker_ids` | empty | Trackers treated as spikes (XP technical work) |
| `refactor_tracker_ids` | empty | Trackers treated as refactoring (XP technical work) |
| `dod_enforce` | off | Require all child tasks closed, and every required Definition of Done line ticked, before closing a PBI |
| `show_scope_creep` | off | Flag PBIs created after the sprint start |
| `max_report_deliveries` | `500` | Cap on deliveries kept per run |
| `scheduler_interval_seconds` | `60` | How often the scheduler ticks |
| `class_of_service_custom_field_id` | none | List custom field read as the class of service; `expedite` gets its own lane and skips WIP limits |
| `wip_limit` | `6` | Default WIP limit used when a status has no override |
| `wip_limits` | empty | Per-status WIP limits, keyed by status id |
| `wip_limit_policy` | `warn` | `warn` shows the warning and moves the card; `block` refuses a move into a column that is at its limit |
| `column_policies` | empty | Policy text printed on each board column header, keyed by status id |
| `gantt_holiday_dates` | empty | Dates the Gantt skips on top of Redmine's non-working weekdays, as `YYYY-MM-DD` entries |
| `story_points_custom_field_id` | none | Custom field holding story points |
| `blocked_custom_field_id` | none | Custom field marking a blocked PBI |
| `simple_pbi_custom_field_id` | none | Custom field switching a PBI to the simple view |
| `blocker_escalation_days` | `3` | Blocked days before an escalation alert; `0` disables it |
| `blocker_escalation_email` | off | Also email project members on escalation |
| `pbi_tracker_ids` | empty | Trackers that behave as PBIs |
| `task_tracker_ids` | empty | Trackers that behave as tasks |
| `auto_update_pbi_status` | on | Propagate task status changes to the parent PBI |
| `closed_pbi_status_id` | none | Status applied when a PBI auto-closes |
| `pbi_is_closed_if_tasks_are_closed` | off | Close the PBI when its last task closes |
| `use_remaining_story_points` | off | Track remaining story points explicitly |
| `default_sprint_name` | `Sprint 1` | Name pre-filled in the new-sprint form |
| `default_sprint_days` | `10` | Default sprint length in days |
| `default_sprint_shared` | on | New sprints shared by default |
| `auto_create_next_sprint` | off | Closing a sprint opens the next one: next name, next working day, same length; never a second open sprint |
| `sprint_due_reminder_days` | `1` | Days before the sprint end date a reminder mail goes out; `0` switches it off |
| `board_poll_interval_seconds` | `0` | Board refresh check in seconds; `0` off, minimum 5. The board asks the server for its version and reloads when it changed |
| `sprint_overdue_action` | `notify` | What the background job does when a sprint passed its end date: `notify` the project members, or `close` it with spillover |
| `allow_sprint_overlap` | on | When on (default) sprint dates may overlap; switch it off to refuse overlapping sprints in a project |
| `project_progress_method` | `story_points` | How project progress is measured: `story_points`, `issue_count`, `estimate_hours` or `weighted_priority` |
| `project_progress_include_subtasks` | off | Count child issues as well as top-level issues |
| `project_progress_show_in_sidebar` | on | Show the progress box in the project sidebar |
| `mcp_enabled` | off | Expose the plugin's read-only MCP endpoint (`POST /agile_mcp`) for AI clients |
| `mcp_token` | generated | Bearer token of the MCP endpoint, stored encrypted; generated on first enable, replaced by the *Generate new token* button, blank disables the endpoint |

### Sprint Board & Trackers

The look of the board and everything it displays.

| Setting | Default | Purpose |
| --- | --- | --- |
| `task_status_ids` | empty | Statuses shown as board columns |
| `pbi_status_ids` | empty | Statuses that count as PBI statuses |
| `postit_size` | `medium` | Card size |
| `random_posit_rotation` | off | Rotate cards slightly |
| `doer_color` / `reviewer_color` | — | Card colours per role |
| `doer_reviewer_postit_user_field_id` | none | User field naming the doer/reviewer |
| `inherit_pbi_attributes` | on | New tasks inherit attributes from their PBI |
| `clear_new_tasks_assignee` | on | Leave new tasks unassigned |
| `verification_activity_ids` | empty | Time-entry activities treated as verification |
| `lowest_speed` / `low_speed` / `high_speed` | `70` / `80` / `140` | Velocity icon thresholds |
| `render_pbis_speed` / `render_tasks_speed` | on | Show speed icons |
| `show_project_totals_on_sprint` | off | Show project totals on the board |
| per-tracker fields | — | Which core and custom fields appear on cards |

Leaving `task_status_ids` or `pbi_status_ids` empty is a supported state: the
board then shows every **open** status, and the settings page warns that it is
running on the fallback.

### Charts & PBI Display

| Setting | Default | Purpose |
| --- | --- | --- |
| `sprint_burndown_day_zero` | on | Plot day zero on the burndown |
| `product_burndown_sprints` | `4` | Sprints shown in the product burndown |
| `product_burndown_extra_sprints` | `3` | Extra sprints projected |
| `create_journal_on_pbi_position_change` | off | Journal every reorder |
| `check_dependencies_on_pbi_sorting` | off | Verify dependencies before reordering |
| `render_position_on_pbi` | off | Show backlog position |
| `render_category_on_pbi` | on | Show category |
| `render_version_on_pbi` | on | Show target version |
| `render_author_on_pbi` | on | Show author |
| `render_assigned_to_on_pbi` | off | Show assignee |
| `render_updated_on_pbi` | off | Show last update |
| `show_project_totals_on_backlog` | off | Show project totals on the backlog |

### Agile (global)

Not project scoped: these settings control the single Agile entry and the global
boards it reaches.

| Setting | Default | Purpose |
| --- | --- | --- |
| `enable_global_agile` | off | Master switch. Off means no Agile entry in any menu and the Agile Portfolio returns 403 |
| `enable_global_board` | off | Show the Global board link inside the Agile hub (`/agile`) |
| `agile_menu_location` | `top_menu` | Where the single Agile entry is shown: `top_menu`, `account_menu`, `admin_menu` (administrators only) or `none` |
| `agile_menu_caption` | empty | Custom caption for the Agile entry; empty uses the translation |

---

### Scheduled reports

**Administration → Plugins → Agile Redmine plugin → Configure → Scheduled reports** manages any
number of report schedules. Each row defines scope (all projects or one), audience
(all project members, members with given roles, selected users, or raw email
addresses), frequency (five-field cron plus a timezone) and whether the PDF is
attached.

**No cron job is required.** The tick runs as a background thread inside the
Sidekiq service:

- Only the Sidekiq **server** starts the thread, so web workers never run it.
- The interval is configurable (**Scheduler interval**, default 60 s, minimum
  15 s) and the same value gates the page-load hook.
- A single lease row is claimed with a conditional `UPDATE`, so two Sidekiq
  processes still cannot deliver the same report twice.
- On a deployment **without** Sidekiq, an after-page-load hook ticks at most once
  a minute instead. The hook stands down automatically while the daemon is
  ticking, so there is only ever one clock.
- **Run scheduler now** on the page runs the tick immediately.
- Scheduled mails **attach the sprint PDF** when the schedule asks for it.
- A failing delivery is **retried with backoff** (5 attempts); the outcome is
  recorded as a stable `last_status_code` plus a human detail.
- Every delivery attempt is kept in **history** (newest three shown per schedule),
  so a failure is not erased by a later success.
- The list is **paginated**, and two administrators editing the same schedule get
  a **conflict message** instead of silently overwriting each other.
- A **webhook delivery log** on the same page records every webhook attempt with
  its payload, and a **Retry** button resends it.
- Users **opt out themselves** from **My account → Scrum reports**, and an
  administrator can also add or remove them on the schedules page. An opt-out
  applies to every audience, including typed email addresses.
- A **selected user only receives reports for projects they belong to**. Users
  picked for a project-scoped schedule who are not members are skipped, and the
  schedules page says how many were skipped — project data is never mailed to a
  non-member by mistake.
- A schedule can only target a project that has the **Scrum module enabled**;
  the form rejects any other project instead of delivering empty reports.

Because the thread lives in Sidekiq, the plugin **must be restarted** after an
upgrade for it to start:

```bash
sudo systemctl restart sidekiq
```

The admin screen shows the last runner heartbeat and warns when nothing has
ticked for 15 minutes.

An OS scheduler remains available for sites that prefer it, and is the right
answer on a host with no Sidekiq:

```bash
*/5 * * * * cd /path/to/redmine && RAILS_ENV=production bundle exec rake redmine:plugins:Agile_Redmine_plugin:run_schedules
```

### Monthly report

The report is generated by a rake task, so nothing runs unless you schedule it:

```bash
bundle exec rake redmine:plugins:Agile_Redmine_plugin:monthly_report RAILS_ENV=production
bundle exec rake redmine:plugins:Agile_Redmine_plugin:sprint_deadlines RAILS_ENV=production
```

It sends one mail per active project with the Scrum module, to the addresses in
**Monthly report receivers**, and only when **Monthly report** is enabled.

## Permissions

The plugin registers 23 permissions. Grant them **per role** in
**Administration → Roles and permissions**, and enable the **Scrum** module per
project.

| Permission | Scope | Grants |
| --- | --- | --- |
| `manage_sprints` | project | Create, edit, delete sprints; edit effort; run spillover |
| `view_sprint_board` | project | Sprint board, retrospective, roadmap, epics, PBI task list |
| `edit_sprint_board` | project | Move cards, story points, pending effort, assignee, create and edit PBIs and tasks, quick notes |
| `sort_sprint_board` | project | Reorder cards |
| `view_sprint_burndown` | project | Sprint burndown page and JSON series |
| `view_sprint_stats` | project | Sprint statistics and per-member statistics |
| `view_sprint_stats_by_member` | project | Per-member breakdown |
| `view_product_backlog` | project | Product backlog, dependency check |
| `edit_product_backlog` | project | Create and edit PBIs from the backlog |
| `sort_product_backlog` | project | Reorder the backlog, move PBIs |
| `view_product_backlog_burndown` | project | Product burndown |
| `view_release_plan` | project | Release plan |
| `view_scrum_stats` | global | Cross-project statistics |
| `view_pending_effort` | project | See pending effort |
| `edit_pending_effort` | project | Change pending effort and story points |
| `view_remaining_story_points` | project | See remaining story points |
| `edit_remaining_story_points` | project | Change remaining story points |
| `view_wbs` | project | See the WBS tree |
| `edit_wbs` | project | Create children and reparent WBS issues |
| `view_agile_gantt` | project | See the Agile Gantt and its data |
| `edit_agile_gantt` | project | Reschedule issues and manage baselines |
| `view_kanban` | project | See the project Kanban board |
| `edit_kanban` | project | Move Kanban cards |

---

## REST API

Enable **Administration → Settings → API → Enable REST web service**. Authenticate
with `X-Redmine-API-Key: <key>` or HTTP Basic. Requests are authorized against
the same permissions as the web interface.

67 operations are exposed across sprints, PBIs and tasks, the product backlog,
analytics, retrospectives, WBS, Gantt, Kanban (including multi-board), the Agile
hub, program board, Portfolio, Poker and saved board views. Every operation
documented in `openapi/scrum.yml` accepts an API key — a test enforces it, so the
document cannot advertise an endpoint a client cannot call.

### Agile boards and views

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/agile.json` | Agile hub: global boards and projects with Agile modules |
| `GET` | `/agile/portfolio.json` | Portfolio grouped by project status |
| `POST` | `/agile/portfolio/update_status.json` | Move a project between portfolio columns (admin, global Agile on); stores the drop `position` when sent |
| `GET` | `/projects/:project_id/agile_dor_items.json` | Definition of Ready lines of the project |
| `PUT` | `/projects/:project_id/agile_dor_items.json` | Replace the Definition of Ready lines (`labels[]`, `required[]`) |
| `GET` | `/projects/:project_id/progress.json` | Delivered progress with `method`, `weighting`, `percentage`, counts and breakdowns |
| `GET` | `/projects/:project_id/versions/:version_id/burndown.json` | Release burndown of a version: `days`, `remaining`, `ideal`, `total`, `closed` (`unit=issues` switches from story points) |
| `GET` | `/projects/:project_id/agile_dod_items.json` | Definition of Done lines of the project |
| `PUT` | `/projects/:project_id/agile_dod_items.json` | Replace the Definition of Done lines (`labels[]`, `required[]`) |
| `GET` | `/projects/:project_id/agile_methodology.json` | Methodology profile of the project and the artefacts it enables |
| `PUT` | `/projects/:project_id/agile_methodology.json` | Set or clear the methodology profile (`agile_methodology_profile[methodology]`, blank clears it) |
| `GET` | `/issues/:issue_id/pair_sessions.json` | Pairing sessions of an issue |
| `POST` | `/issues/:issue_id/pair_sessions.json` | Start a pairing session (`driver_id`, `navigator_id`, `started_at`) |
| `POST` | `/issues/:issue_id/pair_sessions/:id/stop.json` | Stop a pairing session (`ended_at`) |
| `POST` | `/agile/ci_status.json` | Report a build state (`issue_id`, `state`, `token`, `ref`, `url`) |
| `GET` | `/projects/:project_id/lean.json` | Lean flow metrics: flow efficiency, wait time, WIP age, rework, forecast, value stream |
| `PUT` | `/projects/:project_id/lean.json` | Update the per-project Lean settings (`flow_efficiency_target`, `waste_custom_field_id`) |
| `GET` | `/projects/:project_id/lean/value_stream.json` | Value stream of the project board: stage dwell time and share |
| `GET` | `/projects/:project_id/xp.json` | XP dashboard metrics: pairing, build pass rate, technical work share |
| `GET` | `/projects/:project_id/xp/pairing.json` | Pairing totals per member and per pair over a date range |
| `GET` | `/projects/:project_id/xp/ci_history.json` | Newest build states reported in the project over a date range |
| `GET` | `/issues/:issue_id/ci_statuses.json` | Build state history of an issue (newest first, at most 50) |
| `GET` | `/agile/program.json` | Program board: epics with per-sprint progress |
| `GET` | `/projects/:project_id/kanban_boards.json` | List the project's Kanban boards |
| `GET` | `/projects/:project_id/kanban_boards/:id.json` | One board with columns, WIP limits and policies |
| `GET` | `/projects/:project_id/kanban_boards/:id/flow.json` | Flow metrics of a board over a date range: throughput, WIP, cycle time with p50/p85; plus flow efficiency, wait time, WIP age, rework, forecast and value stream when the Lean practices are enabled |
| `GET` | `/scrum_board_queries.json` | The current user's saved board views |
| `POST` | `/scrum_board_queries.json` | Create a saved view (`name`, `filters`, `color_rules`) |
| `PUT` | `/scrum_board_queries/:id.json` | Replace a saved view's filters or colour rules |
| `DELETE` | `/scrum_board_queries/:id.json` | Delete a saved view |
| `POST` | `/projects/:project_id/agile_gantt/reschedule_preview.json` | Dry-run a Gantt reschedule |
| `POST` | `/projects/:project_id/agile_gantt/undo_reschedule.json` | Undo the last Gantt reschedule |

### Sprints

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/projects/:project_id/agile_sprints.json` | List sprints (`name`, `status` open/active/closed, `from`, `to`, `include_shared`, `limit`, `offset`); `422` on an unparseable date |
| `POST` | `/projects/:project_id/agile_sprints.json` | Create a sprint (`agile_sprint[name]`, `start_date`, `end_date`, `status` 0/1/2, `sharing` 0–4) |
| `GET` | `/projects/:project_id/agile_sprints/:id.json` | Sprint with sums (`story_points`, `done_ratio`, hours) and `?include=issues` |
| `PATCH` | `/projects/:project_id/agile_sprints/:id.json` | Update a sprint (answers 204) |
| `DELETE` | `/projects/:project_id/agile_sprints/:id.json` | Delete a sprint, keeping the issues and only unlinking them |
| `GET` | `/issues/:issue_id/agile_data.json` | Agile fields of one issue (`position`, `story_points`, `agile_sprint_id`) |
| `GET` | `/agile/issues_timeline.json` | Issue history: `issue_ids[]`, `fields[...]`, `from`/`to`, `mode=events|durations`, `count_only`, `include[]`, `limit`, `offset` (`has_more`, `next_offset`), `fields[agile_sprint_id][values][]` for `sprint_member` |
| `GET` | `/projects/:project_id/sprints.json` | List sprints and product backlogs (`limit` clamped to 1–100, default 25; `offset` clamped to ≥ 0; returns `total_count`) |
| `GET` | `/sprints/:id.json` | Sprint detail with PBIs, story points, task hierarchy and `scope_locked` |
| `POST` | `/projects/:project_id/sprints.json` | Create a sprint (`sprint[name]`, `sprint[sprint_start_date]`, `sprint[sprint_end_date]`) |
| `PUT` | `/sprints/:id.json` | Update a sprint (`sprint[name]`, `sprint[status]`, dates, `sprint[scope_locked]`) |
| `DELETE` | `/sprints/:id.json` | Delete an empty sprint |
| `POST` | `/sprints/:id/spillover.json` | Run spillover for uncompleted items (`moved_count`, `moved_tasks_count`) |
| `GET` | `/sprints/:id/board_check.json` | Board poller version probe (`version`, `count`) |
| `GET` | `/sprints/:id/retro_actions.json` | Retrospective action items with open/done stats |
| `POST` | `/sprints/:id/retro_actions.json` | Add a retrospective action item (`description`, `owner_id`, `due_date`) |
| `PATCH` | `/retro_actions/:id.json` | Update a retrospective action item (`done` 0/1, description, owner, due date) |

`PUT /issues/:id.json` also accepts the nested form
`issue[agile_data_attributes][agile_sprint_id]`.

### Issues, PBIs and tasks

| Method | Endpoint | Description |
| --- | --- | --- |
| `POST` | `/projects/:project_id/sprints/change_issue_status.json` | Move an issue to a new status (`task=task_123&status=2` or `issue_id=123&status=2`) |
| `POST` | `/issues/:id/story_points.json` | Set story points (`value=5`) |
| `POST` | `/issues/:id/remaining_story_points.json` | Set remaining story points (`value=2`) |
| `POST` | `/issues/:id/pending_effort.json` | Set pending effort in hours (`value=4.5`) |
| `POST` | `/issues/:id/assigned_to.json` | Set the assignee (`value=user_id`) |
| `GET` | `/issues/:id/tasks.json` | Task breakdown for a PBI |
| `POST` | `/scrum/:sprint_id/create_pbi.json` | Create a PBI directly in a sprint |
| `POST` | `/scrum/:pbi_id/create_task.json` | Create a task under a PBI |
| `POST` | `/sprints/quick_note.json` | Append a note to an issue (`issue_id`, `notes`) |
| `GET` | `/sprints/:id/retrospective.json` | Sprint retrospective |
| `POST` | `/sprints/:id/save_retrospective.json` | Save the retrospective (free-text fields) |
| `GET` | `/sprints/:id/roadmap.json` | Sprints and target versions for the roadmap |
| `GET` | `/sprints/:id/epics.json` | Paginated PBIs with their task ids |
| `GET` | `/sprints/:id/stats.json` | Sprint statistics (points, capacity, cycle time, CFD, burnup) |
| `GET` | `/sprints/:id/wbs.json` | Work-breakdown tree with rollups |
| `POST` | `/sprints/:id/wbs_reparent.json` | Re-parent an issue (`issue_id`, `parent_id`) |
| `POST` | `/sprints/:id/wbs_create_child.json` | Create a child issue (`parent_id`, `subject`) |
| `POST` | `/scrum/:pbi_id/update_pbi.json` | Update a PBI (same `issue[...]` payload as the form) |
| `POST` | `/scrum/:id/update_task.json` | Update a task |
| `GET` | `/scrum/:pbi_id/move/:position.json` | Move a PBI (`top`, `bottom`, `before`, `after`) |
| `POST` | `/scrum/:pbi_id/move_to_last_sprint.json` | Move a PBI to the last sprint |
| `POST` | `/scrum/:pbi_id/move_to_product_backlog.json` | Move a PBI to the product backlog |
| `POST` | `/issues/:id/pending_efforts.json` | Update several pending-effort rows (`pending_efforts[id]`) |
| `POST` | `/issues/:id/time_entry.json` | Log time (`time_entry[hours]`, `spent_on`, `activity_id`, `comments`) |
| `GET` | `/projects/:project_id/scrum/stats.json` | Project-level Scrum statistics |

### Product backlog

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/product_backlog/:id.json` | Backlog with its PBIs, positions, story-point totals and per-PBI status |
| `POST` | `/product_backlog/:id/sort.json` | Reorder the backlog (`pbi[]=id&pbi[]=id`); returns an array of dependency warnings |
| `GET` | `/product_backlog/:id/check_dependencies.json` | Invalid dependencies for the backlog |
| `POST` | `/product_backlog/:id/create_pbi.json` | Add a PBI to the backlog |
| `GET` | `/product_backlog/:id/burndown.json` | Product burndown series |
| `GET` | `/product_backlog/:id/release_plan.json` | Projected sprints at a given velocity |
| `GET` | `/product_backlog/:id/wbs.json` | Work-breakdown tree with rollups |
| `POST` | `/product_backlog/:id/wbs_reparent.json` | Re-parent an issue |
| `POST` | `/product_backlog/:id/wbs_create_child.json` | Create a child issue |

### Analytics

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/sprints/:id/user_stats.json` | Per-user effort and completion statistics |
| `GET` | `/sprints/:id/burndown_data.json` | Burndown series |

### Agile modules

| Method | Endpoint | Description |
| --- | --- | --- |
| `POST` | `/projects/:project_id/wbs/reparent.json` | Reparent a WBS issue (`issue_id`, optional `parent_id`) |
| `POST` | `/projects/:project_id/wbs/create_child.json` | Create a child issue (`parent_id`, `subject`) |
| `GET` | `/projects/:project_id/agile_gantt/data.json` | Gantt issues, sprints and EVM |
| `POST` | `/projects/:project_id/agile_gantt/reschedule.json` | Shift an issue (`issue_id`, `shift_days`) or set dates |
| `POST` | `/projects/:project_id/agile_gantt/create_baseline.json` | Snapshot the schedule (`name`) |
| `DELETE` | `/projects/:project_id/agile_gantt/baselines/:baseline_id` | Delete a baseline |
| `POST` | `/projects/:project_id/kanban/move.json` | Move a card (`issue_id`, `status_id`) |
| `POST` | `/issues/:id/poker_vote.json` | Submit a Planning Poker vote (`story_points`) |
| `POST` | `/issues/:id/poker_reveal.json` | Reveal votes for a PBI |
| `POST` | `/issues/:id/poker_commit.json` | Commit story points (`story_points`) |
| `GET` | `/projects/:project_id/wbs.json` | Project work-breakdown tree |
| `GET` | `/projects/:project_id/agile_gantt.json` | Gantt issues, sprints, EVM and baselines |
| `GET` | `/projects/:project_id/kanban.json` | Kanban columns and their issues |

Every operation above is authenticated the same way and is listed in
`openapi/scrum.yml`; `test/unit/openapi_test.rb` fails if a documented operation
does not accept an API key. Errors are returned as `422` with a JSON `errors`
array; unauthenticated requests receive `401`, unauthorized ones `403`.

---

## Running the tests

Ruby suites, from the Redmine root, using the interpreter the application runs on:

```bash
cd $REDMINE_HOME

# every plugin suite, the same tasks CI uses
bundle exec rake redmine:plugins:test:units        NAME=Agile_Redmine_plugin RAILS_ENV=test
bundle exec rake redmine:plugins:test:functionals  NAME=Agile_Redmine_plugin RAILS_ENV=test
bundle exec rake redmine:plugins:test:integration  NAME=Agile_Redmine_plugin RAILS_ENV=test

# or one file at a time, from the Redmine root
BUNDLE_WITH=test bundle exec ruby -Itest plugins/Agile_Redmine_plugin/test/unit/scrum_docs_consistency_test.rb

# or every file in a directory, reporting all failures instead of stopping at the first
for file in plugins/Agile_Redmine_plugin/test/unit/*_test.rb; do
  BUNDLE_WITH=test bundle exec ruby -Itest "$file" || false
done
```

`BUNDLE_WITH=test` is required when the installation's `.bundle/config` lists
`BUNDLE_WITHOUT: "test"`.

Client-side tests (Node.js 18+, no dependencies):

```bash
cd plugins/Agile_Redmine_plugin && node --test test/javascript/*.test.js
```

A lint job checks every Ruby file, ERB template and locale file without needing
additional gems:

```bash
bundle exec rake redmine:plugins:Agile_Redmine_plugin:lint
```

The same job runs Rubocop with the plugin's own `.rubocop.yml`, restricted to the
`Lint` and `Security` departments. Redmine's parent config excludes plugins and the
code predates modern style rules, so correctness cops are enforced and taste is not.

All four jobs run in CI on every push and pull request — see
[.github/workflows/ci.yml](.github/workflows/ci.yml). The Ruby job runs against
Redmine 6.0 and 7.0 across SQLite, MySQL and PostgreSQL, applies the plugin
migrations, then runs every file under `test/unit`, `test/functional` and
`test/integration` (112 files) — **all of them, even when one fails**, so a single
run lists every broken file instead of stopping at the first; the JavaScript job
syntax-checks `assets/javascripts/*.js` and runs `node --test` over the 7 files in
`test/javascript`; the lint job runs the rake task above plus Rubocop; the rake
job migrates a clean SQLite database, loads Redmine's default data and runs
`sprint_deadlines` and the `demo:configure`, `demo:create`, `demo:status`,
`demo:remove`, `demo:unconfigure` cycle, checking the output of each so a task
that silently does nothing fails the build.

Two contract tests are worth knowing about because they fail on drift rather than
on a broken page: `test/unit/openapi_test.rb` fails if a documented operation does
not accept an API key **or** if an action registered with `accept_api_auth` is
missing from `openapi/scrum.yml`, and `test/unit/scrum_settings_tabs_test.rb`
fails if a settings fieldset loses its tab assignment or the Agile tab label is
missing from a locale.

When a plugin migration is added, the test database records a new schema version
and Rails rebuilds it on the next test run. That rebuild needs the `pgroonga`
extension when `redmine_full_text_search` is installed, and only a PostgreSQL
superuser can create it. Install it once into `template1` so every rebuilt
database inherits it:

```bash
sudo -u postgres psql -d template1 -c 'CREATE EXTENSION IF NOT EXISTS pgroonga;'
```

---

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| Scrum tab missing in project settings | Module not enabled | **Project → Settings → Modules → Scrum** |
| Board loads empty | No trackers or statuses mapped as PBI/task, so the board filters on empty lists — the board now says so under the heading | Set `pbi_tracker_ids`, `task_tracker_ids` and `task_status_ids`, or run `redmine:plugins:Agile_Redmine_plugin:demo:configure` on a demo install |
| Columns missing on the board | No statuses mapped | Set `task_status_ids` |
| `403` on an action for non-admins | Role lacks the permission | Grant it in **Administration → Roles and permissions** |
| API returns `403` for a valid key | REST web service disabled, or the key's user lacks the permission | Enable the API, check the role |
| Drag and drop refuses a drop | The workflow does not allow that transition | Adjust the workflow under **Administration → Workflows** |
| Webhook never fires | URL is private, unreachable, or not `http`/`https` | Check the log; private addresses are rejected by design |
| Charts show flat lines | No journal history in the sprint window | Expected on new projects — the series are built from journals |
| `translation missing:` in the UI | A Redmine locale the plugin does not translate | Falls back to English; report the key |

Logs: `log/production.log` (or the environment you run). Plugin errors include
the controller and action name.

---

## Security

See [SECURITY.md](SECURITY.md) for the vulnerability reporting process, the
authorization model, API authentication, webhook egress rules and a hardening
checklist. Report vulnerabilities privately — never in a public issue.

---

## Documentation

- [CHANGELOG.md](CHANGELOG.md) — release history for 1.4.0, 1.3.2, 1.3.1, 1.3.0, 1.2.0, 1.1.0 and
  1.0.0, plus the sections kept from earlier releases.
- [RELEASE_NOTES.md](RELEASE_NOTES.md) — the same history as release bodies, so
  `gh release create --notes-file` publishes the full record.
- [architecture.md](architecture.md) — how the plugin is put together: patch
  layer, models, controllers, scheduler, exports and the plugin boundaries.
- [USER_MANUAL.md](USER_MANUAL.md) — end-user guide to the board, backlog,
  sprint lifecycle, retrospectives and analytics.
- [SECURITY.md](SECURITY.md) — security policy and hardening guidance.
- [openapi/scrum.yml](openapi/scrum.yml) — OpenAPI 3.0 description of every API
  operation, checked against the router by `test/unit/openapi_test.rb`.
- [scrum.md](scrum.md) — narrative API guide with response examples (the OpenAPI
  document remains the canonical contract).
- Rake tasks: `redmine:plugins:Agile_Redmine_plugin:lint` (CI syntax and contract checks),
  `redmine:plugins:Agile_Redmine_plugin:monthly_report`, `redmine:plugins:Agile_Redmine_plugin:run_schedules`,
  `redmine:plugins:Agile_Redmine_plugin:sprint_deadlines`,
  and the five `redmine:plugins:Agile_Redmine_plugin:demo:*` tasks documented in
  [Demo data](#demo-data).
- Scheduled report deliverability is monitored through the
  `scrum_runner_heartbeats` table, which the admin screen reads to warn when the
  OS cron entry is missing.
- [license.txt](license.txt) — GNU General Public License v2 text.
- [screenshot/](screenshot/) — before/after captures of the settings page's
  **AI access (MCP)** box: `mcp-settings-before.png` (clipped hints, label column
  off by 11px, no token button) and `mcp-settings-after.png` (hints wrap, columns
  aligned, *Generate new token* button), plus `user-manual-dialog.png` (the User
  Manual open in the same dialog the *Help* uses).

---

## AI access (MCP)

The plugin can expose its numbers to any AI client that speaks **MCP** (Model
Context Protocol) — an AI plugin such as Redmine Sensei, a desktop assistant or a
script. It is off by default.

- **Enable it**: *Administration → Plugins → Agile Redmine plugin → Configure →
  Agile (global) → AI access (MCP)*. Tick *Enable the MCP endpoint*; the token is
  generated for you and shown in the same box, and the address is
  `https://<your-redmine>/agile_mcp`. *Generate new token* replaces it with a fresh
  one; the settings page fills the field and the form's **Apply** stores it.
- **Connect**: put the address and the token into the MCP servers page of your AI
  client (transport HTTP, header `Authorization: Bearer <token>`). *Download
  settings as XML* on the same box exports the saved settings as an
  `<agile-mcp version="1">` document — address, tool list and token — so another
  plugin (Sensei's MCP servers screen imports it) or a client is configured without
  retyping three fields. Treat the file as a credential. Nothing is hard-coded on
  either side: the endpoint speaks JSON-RPC 2.0 `initialize`, `tools/list`,
  `tools/call`.
- **Tools** (all read-only, each scoped to `Project.visible`):
  `agile_project_progress`, `agile_sprint_list`, `agile_sprint_velocity`,
  `agile_release_burndown`, `agile_issue_history`, `agile_issue_timeline`.
- **Not exposed**: nothing through this endpoint writes. Writes stay on the REST
  API and a human approval.
- Off means `403`; a missing or wrong token answers `401`; a GET answers `405`.

## Support

| Channel | Use for |
| --- | --- |
| [GitHub Issues](https://github.com/Arean82/Agile_Redmine_plugin/issues) | Bug reports and feature requests |
| [Security advisory](https://github.com/Arean82/Agile_Redmine_plugin/security/advisories/new) | Vulnerabilities — private |
| [arean@synorastudio.in](mailto:arean@synorastudio.in) | Direct contact and commercial support |

When filing a bug report, include the plugin version, Redmine version, Ruby
version, the full error from the log, and the steps that reproduce it.

---

## Authors & Maintainers

**Arean Narrayan**

- Email: [arean@synorastudio.in](mailto:arean@synorastudio.in)
- GitHub: [@Arean82](https://github.com/Arean82)
- Repository: [https://github.com/Arean82/Agile_Redmine_plugin](https://github.com/Arean82/Agile_Redmine_plugin)

---

## License

Distributed under the **GNU General Public License, version 2 or later**. See [license.txt](license.txt) for the full text.

