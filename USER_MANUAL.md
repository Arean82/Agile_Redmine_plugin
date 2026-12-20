# Agile Redmine plugin — User Manual

Version 1.4.0 · Redmine 6.0+ · GPLv2 licence

This manual is for the people who use the plugin day to day: product owners
running the backlog, scrum masters running the board, Kanban teams working a
flow, XP teams pairing, and team members moving cards. The plugin is
methodology-neutral — a project runs Scrum, Kanban, Scrumban, Lean or XP, and
shows the screens that methodology needs (see
[22. Methodology profile](#22-methodology-profile)). Administrator configuration
is covered in the plugin README (`README.md`, shipped in the plugin folder); this
document starts from a project that is already set up.

---

## Contents

1. [First steps](#1-first-steps)
2. [Concepts](#2-concepts)
3. [Product backlog](#3-product-backlog)
4. [Sprint board](#4-sprint-board)
5. [Global board](#5-global-board)
6. [Sprint lifecycle](#6-sprint-lifecycle)
7. [Spillover](#7-spillover)
8. [Retrospectives](#8-retrospectives)
9. [Epics and rollup](#9-epics-and-rollup)
10. [Roadmap](#10-roadmap)
11. [Analytics](#11-analytics)
12. [Quick notes and time logging](#12-quick-notes-and-time-logging)
13. [Keyboard shortcuts](#13-keyboard-shortcuts)
14. [Permissions and what you can do](#14-permissions-and-what-you-can-do)
15. [Work Breakdown Structure](#15-work-breakdown-structure)
16. [Agile Gantt](#16-agile-gantt)
17. [Kanban](#17-kanban)
18. [Portfolio and the Agile hub](#18-portfolio-and-the-agile-hub)
19. [Capacity and WIP limits](#19-capacity-and-wip-limits)
20. [Planning Poker](#20-planning-poker)
21. [Plugin settings](#21-plugin-settings)
22. [Methodology profile](#22-methodology-profile)
23. [XP practices](#23-xp-practices)
24. [Definition of Done](#24-definition-of-done)
25. [Lean flow](#25-lean-flow)
26. [FAQ](#26-faq)

---

## 1. First steps

| Step | Where | What to do |
| --- | --- | --- |
| 1 | **Project → Settings → Modules** | Enable **Scrum** |
| 2 | **Administration → Plugins → Agile Redmine plugin → Configure** | Map PBIs and tasks to trackers, and statuses to board columns |
| 3 | **Administration → Roles and permissions** | Grant the Scrum permissions your role needs |
| 4 | **Project → Product backlog** | Create your first PBIs |
| 5 | **Project → Sprints** | Create a sprint and add PBIs to it |

If the Scrum tab is missing from a project, the module is not enabled on that
project. If the board is empty, no trackers or statuses have been mapped — an
administrator must do that first.

---

## 2. Concepts

| Term | Meaning in this plugin |
| --- | --- |
| **PBI** | Product Backlog Item. A Redmine issue whose tracker is mapped as a PBI tracker. Carries story points. |
| **Task** | A Redmine issue whose tracker is mapped as a task tracker. Belongs to a PBI. Carries pending effort in hours. |
| **Sprint** | A time-boxed container with a start and end date and a status of `open` or `closed`. |
| **Product backlog** | A special sprint record flagged as the backlog. Holds PBIs not yet scheduled. |
| **Effort** | A per-user, per-sprint capacity record, entered through **Edit effort**. |
| **Pending effort** | Remaining hours on a task. Drives the hours burndown. |
| **Story points** | Estimate on a PBI, held in the custom field mapped by the administrator. |
| **Spillover** | Moving unfinished PBIs and tasks out of a closed sprint. |

PBIs and tasks are ordinary issues. Everything else in Redmine — watchers,
attachments, journals, related issues, subtasks — keeps working exactly as it
did.

---

## 3. Product backlog

Open **Project → Product backlog** (`/projects/:project_id/product_backlog`).

### Ordering

- Drag a PBI to a new position, or use the move arrows.
- If **Check dependencies on PBI sorting** is enabled, the plugin warns before a
  move that would break a dependency.
- If **Journal on PBI position change** is enabled, every reorder is written to
  the issue journal, giving you an audit trail of priority decisions.

### Creating PBIs

Use **New PBI**, or the inline form. A PBI created here joins the backlog; a PBI
created from a sprint board joins that sprint directly.

### Card contents

What appears on each card is configurable — position, category, target version,
author, assignee and last-update time can each be toggled per installation.
Story points and the blocked marker come from the mapped custom fields.

### Scheduled reports

Administrators manage report schedules at **Administration → Plugins → Agile
Redmine plugin →
Configure → Scheduled reports**.

- **Scope** — all projects with the Scrum module, or one project.
- **Audience** — all project members, members holding chosen roles, specific
  users (one mail each), or a comma separated list of addresses. A selected user
  only receives reports for projects they belong to; anyone outside the targeted
  project is skipped and the page states how many were skipped.
- **Frequency** — five cron fields (minute hour day-of-month month day-of-week)
  plus a timezone. `0 9 1 * *` is 09:00 on the first of every month.
- **Send now** delivers immediately without moving the schedule.
- Schedules run in the background inside the Sidekiq service, so they fire even
  when nobody uses Redmine. A database lease makes sure only one process runs
  them. The interval is configurable and defaults to 60 seconds.
- **Run scheduler now** triggers a run immediately.
- The page states whether the **scheduler daemon is running**; if it is not,
  restarting Sidekiq starts it.
- Any user can stop scheduled reports from **My account → Scrum reports**.
  Administrators see the same list on the schedules page. An opt-out covers every
  audience, including addresses typed by hand.
- Each schedule shows a stable status code (`delivered`, `error`) with the detail
  and time beside it.

### Export

**Export CSV** and **Export PDF** sit under the backlog, the board, the sprint
statistics and the retrospective.

- CSV carries position, tracker, status, assignee, story points and the closed
  flag; the board adds pending effort.
- The board PDF keeps the board's shape: a block per status column, with each PBI
  and its tasks listed underneath. The backlog PDF is a portrait table. Both carry
  the export date in the header.
- CSV and PDF both honour **Administration → Settings → Issues → Maximum number of
  issues in CSV / PDF exports**, and both use translated column headings.

### Product burndown

**Product backlog → Burndown** plots remaining scope across the last *N*
sprints (configurable, default four) plus a projection of the next few sprints.

### Release plan

**Product backlog → Release plan** shows PBIs grouped by target version across
sprints, so you can see what a release actually contains.

---

## 4. Sprint board

Open **Project → Sprints**, then pick a sprint. The board is
`/sprints/:id`.

### Columns

Each column is an issue status from the statuses mapped by the administrator.
Tasks appear as cards in the column matching their current status.

If no statuses are mapped yet, every **open** status becomes a column, so the
board works on a fresh installation. The plugin settings page says when it is
running on that fallback — map your statuses to get the board a team expects.

- **Collapse a column** — click its header. Click again to expand.
- **Grouped columns** — statuses named `Prefix: Name` (for example
  `Dev: Review`, `Dev: Test`) collapse under one shared parent header, keeping
  the board readable when a team has many fine-grained statuses.
- **WIP indicator** — a live card count sits in each column header. It turns
  amber then red as the count passes the installation's WIP limit. The WIP limit
  is a *warning*, not a hard block; a column can be driven past it deliberately.

### Dragging cards

Drag a card to another column to change its status.

- Allowed targets are highlighted in **green**.
- Blocked targets are marked with **red stripes**.
- A drop onto a blocked column is refused — the board never bypasses Redmine's
  workflow rules.

Dragging within a column reorders it, which requires the *Sort sprint board*
permission.

### Toolbar

| Control | Effect |
| --- | --- |
| **Live search** | Filters cards by text across every column as you type |
| **Assignee** | Show only one assignee's cards; *All assignees* clears it |
| **My Tasks** | Toggle to your own cards (`o`) |
| **Swimlanes** | Group rows by **PBI**, **Assignee**, **Tracker** or **Priority** |
| **Card colours** | Colour cards by **Tracker**, **Priority** or **Project** |
| **Due date** | Filter to **Overdue**, **Today** or **This week** |
| **Compact** | Switch to dense cards (`s` compact, `n` normal) |
| **Reset** | Clear every filter at once (`e`) |

### Selecting cards and the context menu

Every card has a checkbox, and the board header has *check all*: click a card,
Ctrl/Shift-click more, or tick the boxes, then use the **Actions** menu next to
the check-all box for the ordinary Redmine bulk actions (status, assignee,
priority, bulk edit, delete) on the selected cards. The same works on the Kanban
board and the global board. A sprint card also shows a thumbnail of its newest
image attachment, and each card has a **+ Note** link for a quick journal note.

**Hide closed cards** on any board toolbar hides every card whose status is
closed; the choice is remembered in the browser, so a reload keeps the board
clean.

### Inline editing

- **+ Add Task** creates a task inside the appropriate PBI without leaving the
  board.
- Clicking a card's edit control opens an AJAX modal for trackers, status,
  assignee, story points and pending effort.
- New tasks inherit attributes from their parent PBI when *Inherit PBI
  attributes* is enabled.
- If *Clear new task assignee* is on, a new task starts unassigned.

### Definition of Done and auto-close

- With **Enforce Definition of Done**, a PBI cannot be closed while it still has
  open child tasks.
- With **Close PBI when tasks are closed**, closing the last task closes the PBI
  automatically, optionally into the configured closed status.
- With **Auto update PBI status**, a PBI follows its tasks' progress.

### Scope creep

When **Highlight mid-sprint scope creep** is on, any PBI created after the
sprint start date carries a **Mid-Sprint** badge. That is the visible signal that
scope grew during the sprint.

---

## 5. Global board

Open `/scrum/board` from anywhere.

- Shows every open sprint in every project you can see, on one board.
- **Drag a card** to another column to change its status, exactly as on a sprint
  board: allowed columns highlight green, blocked ones show red stripes, and the
  drop is refused. A refusal is announced, never silently ignored.
- **Keyboard**: focus a card and press <kbd>←</kbd> or <kbd>→</kbd> to move it to
  the adjacent status the workflow permits.
- **WIP limits** apply here too: each column shows `count / limit`, turns red and
  flags itself when the limit is exceeded. The status limit from the settings
  page is used; a status without a limit only shows the count.
- **Swimlanes** group the cards of every column by **assignee** or **priority**,
  or can be switched off.
- **Search** filters cards; the **project** dropdown filters to one project.
- **Save view preset** stores the current filters, swimlane and colour rules
  under a name, **on the server and per user**, so the view follows your account
  to any browser.
- **Load saved view** restores it; **Delete** removes it; **Reset** clears the
  board back to the default view.
- **Colour rules** highlight cards: pick a field (class of service, priority,
  tracker or assignee), the value to match, and a colour. Rules are ordered and
  the first match wins; they are saved with the view.

---

## 6. Sprint lifecycle

### Creating a sprint

**Project → Sprints → New sprint**. A name and both dates are required (only the
product backlog record is exempt). Names must be unique within a project.

The form pre-fills the default name and length configured by the administrator
(default `Sprint 1`, ten days). *Lock the sprint scope* is the commitment guard:
once the sprint has started, only a user who may manage sprints can move work in
or out, while spillover still moves unfinished work out. Before the start date
the scope stays open, so planning is unaffected; the board shows a **Scope
locked** badge while the lock applies.

Sprint dates may overlap another sprint of the same project while *Allow
overlapping sprint dates* is on (the default, so existing plans are unchanged);
switch it off on the **General & Spillover** tab to have an overlapping sprint
refused with a message naming the conflict. A shared sprint is always exempt.

*Sprint goal* is the one sentence saying what this sprint should achieve. It is
shown on the board above the columns, on the sprint review page and as `goal` in
the `agile_sprints` API.

A sprint **cannot be closed while it still has open issues**: the close is refused
with a message naming how many, so the work leaves first. With *automatic*
spillover the work is moved out before the close is saved; with *manual*
spillover, run spillover from the sprint first. The same rule applies to
`PUT /projects/:id/agile_sprints/:sprint_id.json` with `status: 2`, which answers
422.

With *Create the next sprint when a sprint is closed* on (off by default) closing
a sprint opens the following one: the next name, starting the next working day and
lasting as long as the sprint that ended. It never creates a second open sprint.

### Planning effort

Open the sprint's **Edit effort** page to record each team member's available
hours for the sprint. The plugin compares total committed effort against the
declared team effort and warns when the sprint is over-allocated. Leave planning
gaps visible rather than silently over-committing — the warning exists to be
acted on.

### Live board check

With *Board refresh interval* set (5 seconds or more, 0 = off), the open board
asks the server for a version string on that interval and reloads when another
window changed a card. The check pauses while a dialog is open or a field has
focus, so typing is never interrupted.

### Time-box

Two settings on the **General & Spillover** tab keep the time-box honest:
*sprint due reminder* sends one mail to the project members that many days before
the end date (0 switches it off), and *when a sprint is overdue* either notifies
the members or closes the sprint with spillover. The check runs in the background
job (and through `rake redmine:plugins:Agile_Redmine_plugin:sprint_deadlines`), and
each sprint is handled once.

### Definition of Ready

**Project → Settings → Definition of Ready** lists the criteria a PBI must meet
before it may enter a sprint. One line per row; a ticked **Required** box makes the
line block pulling the PBI into a sprint until it is ticked on the PBI, where a
**Definition of Ready** box shows `n of m ticked`. A user who may manage sprints
can override the check, and a project with no lines is always ready.

### Adding work

- From the board, create PBIs and tasks directly.
- From the product backlog, move a PBI into the sprint.
- From a sprint, use **Move to last sprint** or **Move to product backlog** to
  push work back out.

### Sprint review

**Sprint review** in the sprint menu (`/sprints/:id/review`) is the recap for the
review meeting, built only from the sprint's own records: completed PBIs with their
story points and the share of committed points, the carried-over PBIs, the
retrospective action items (open and done) and the build pass rate of the issues
that reported a build state.

### Closing a sprint

Closing runs, in order:

1. Spillover of unfinished items, if spillover is set to *automatic*.
2. The sprint completion email, if enabled.
3. The webhook POST, if a URL is configured.

Reopening is possible by setting the status back to `open`.

---

## 7. Spillover

Spillover moves **unfinished** PBIs and tasks out of a sprint so the sprint can
close cleanly.

- An unfinished **PBI always takes its unfinished tasks with it**, so no open
  task is left behind in a sprint that has already closed.
- A **closed task stays** in the sprint that finished it — it is history, not
  work in progress.
- Every move is journalled on the issue, so a spilled item's history shows when
  and why it moved.

| Mode | Behaviour |
| --- | --- |
| **Manual** (default) | Click **⤹ Spillover Incomplete Issues** on the board when you are ready |
| **Automatic** | Runs as part of closing the sprint |

| Target | Destination |
| --- | --- |
| **Next sprint** (default) | The next open sprint in the same project |
| **Product backlog** | Back into the backlog, unscheduled |

Every move is journalled on the issue, so a spilled item's history shows when and
why it moved. If no next sprint exists, the target falls back to the product
backlog.

---

## 8. Retrospectives

Open **Board → Retrospective** (`/sprints/:id/retrospective`).

Three free-text panels:

- **What went well**
- **What didn't go well**
- **Action items**

Content is saved per sprint in a dedicated table and is editable by anyone with
*Edit sprint board*. Reopening a closed sprint keeps its retrospective. Use the
action items as the input to the next sprint's planning — that is the point of
writing them down.

Below the three panels, **Action items** turns that text into tracked work: add
*what to change*, an **owner** and a **due date**; **Close** ticks the item (it
records the date), **Reopen** clears it and **Delete** removes it. The heading
shows *n open, m done* for the sprint. The same rows are at
`GET`/`POST /sprints/:id/retro_actions.json` and `PATCH /retro_actions/:id.json`.

---

## 9. Epics and rollup

**Board → Epics** (`/sprints/:id/epics`) shows the three-level hierarchy:

```
Epic / target version
└── PBI            story points, progress bar
    └── Task       status, assignee, pending effort
```

Use it to answer "how far is this epic actually done" without opening each PBI.
Progress bars are computed from the story points of closed and open PBIs.

---

## 10. Roadmap

**Board → Roadmap** (`/sprints/:id/roadmap`) plots the project's sprints on a
timeline with their dates, so you can see sequencing and overlaps across the
quarter.

---

## 11. Analytics

Open **Board → Stats** (`/sprints/:id/stats`). Every series is derived from issue
journals and timestamps — nothing is estimated or interpolated.

| Chart | Reads |
| --- | --- |
| **Burndown — hours** | Pending effort per working day against the ideal line |
| **Burndown — story points** | Remaining story points per working day |
| **Burnup** | Completed scope against total scope, showing scope changes |
| **Cumulative flow** | Issue count per status per working day; widening bands mean work in progress is growing |
| **Velocity** | Completed story points across the last six sprints |
| **Lead time** | Creation to close, in days |
| **Cycle time** | First movement to close, in days |

The sprint page also exposes the burndown series as JSON
(`/sprints/:id/burndown_data.json`) and per-member statistics
(`/sprints/:id/user_stats.json`) for your own reporting.

A cross-project statistics page lives at `/scrum/stats`.

**Reading the charts.** Flat lines on a new project are normal: with no journal
history there is nothing to plot. Cumulative flow is the most honest of the
charts — a band that keeps widening is work piling up in a status, whatever the
burndown says.

---

**Throughput** — how many PBIs were closed on each working day of the sprint.
It counts items, not story points, so it measures flow rather than size.

**Control chart** — the cycle time of every PBI closed in the sprint, in close
order, with the mean drawn across it. Points that drift above the mean are the
items that took longer than usual.

**Flow efficiency** — cycle time divided by lead time: how much of the time an
item spent in the system it was actually being worked on. 100% means work started
the moment the item was created.

## 12. Quick notes and time logging

- **Quick note** attaches a short note to an issue straight from the board,
  without opening the issue form. It requires *Edit sprint board*.
- **Log time** from a card opens Redmine's time-entry form pre-filled with the
  issue. Time is recorded against **you** unless you have permission to log time
  for other users.

---

## 13. Keyboard shortcuts

Shortcuts work on the sprint board and are ignored while you are typing in a
field.

| Key | Action |
| --- | --- |
| `Tab` | Move focus onto a card, then `←` / `→` move it to the adjacent allowed status |
| `o` | Toggle **My Tasks** |
| `e` | Reset all filters |
| `s` | Switch to **Compact** cards |
| `n` | Switch to **Normal** cards |

---

## 14. Permissions and what you can do

| If you have… | You can… |
| --- | --- |
| `view_sprint_board` | See the board, retrospective, roadmap, epics and PBI task lists |
| `edit_sprint_board` | Move cards, change story points, pending effort and assignee, create and edit PBIs and tasks, write quick notes |
| `sort_sprint_board` | Reorder cards within a column |
| `manage_sprints` | Create, edit, delete sprints, edit effort, run spillover |
| `view_sprint_burndown` | Open the burndown page and read its JSON |
| `view_sprint_stats` | Open statistics |
| `view_product_backlog` / `edit_product_backlog` / `sort_product_backlog` | Read, edit and reorder the backlog |
| `view_release_plan` | Open the release plan |
| `view_pending_effort` / `edit_pending_effort` | See and change pending effort |
| `view_remaining_story_points` / `edit_remaining_story_points` | See and change remaining story points |
| `view_scrum_stats` | Open the global statistics page |
| `view_wbs` / `edit_wbs` | See the WBS tree and create or re-parent its issues |
| `view_agile_gantt` / `edit_agile_gantt` | See the Agile Gantt and reschedule or manage baselines |
| `view_kanban` / `edit_kanban` | See the Kanban board and move cards |

Actions you lack permission for are hidden or refused with `403`. Ask an
administrator — the plugin never grants access outside Redmine's role model.

---

## 15. Work Breakdown Structure

The **WBS** tab (module *WBS*) shows epics, PBIs, tasks and subtasks as a tree.
Each row shows rolled-up story points, estimated hours, pending effort, spent
time and completion. Completion rolls up weighted by each child's estimate.

**Filter** the tree with the **Sprint** and **Tracker** selects at the top; both
default to *all* and can be combined. Filtering narrows which roots appear — the
descendants of a matching root are always kept, so a filtered tree is never cut
in half.

Click the **-/+** next to a parent to collapse or expand its subtree, or use
**Expand all** / **Collapse all**.

Users with **Edit WBS** can add a child with the **Add** link, and drag a row
onto another row to re-parent it. Dropping on the dashed *top level* strip makes
the issue a root again. Sprint and product-backlog WBS screens work the same way
but are limited to that sprint or backlog.

## 16. Agile Gantt

The **Agile Gantt** tab (module *Agile Gantt*) draws a bar per dated issue and
shows EVM: `PV`, `EV`, `AC`, `CPI` and `SPI`. When the Scrum module is also
enabled, sprint date ranges are listed above the chart.

Users with **Edit Agile Gantt** can shift an issue by one day, and create a
baseline. Choose a baseline in the selector to overlay its dates as an amber bar;
the **Delete** link removes the selected baseline. Baselines store the dates and
completion at the moment they were created.

### Working calendar

Scheduling counts working days only: Redmine's non-working weekdays plus the dates
listed as **Gantt holidays** in the plugin settings (`YYYY-MM-DD`, comma separated).
A task that spans a weekend or a holiday is not moved by them.

### Critical path

The **critical path** is the longest chain of dependent work, computed from the
`precedes` and `blocks` relations with each issue's working-day duration. Critical
rows are marked and drawn in orange, with a legend above the chart. `relates` and
`duplicates` relations are not scheduling dependencies and are ignored. If the
dependency graph contains a cycle, the page says so instead of inventing a path.

### Rescheduling

**+1d / -1d** shifts an issue by one working day and then **pushes** every
downstream issue that would otherwise start before its predecessor finishes. The
JSON response lists the ids in `shifted_issue_ids`. Successors are never pulled
earlier automatically.

## 17. Kanban

The **Kanban** tab (module *Kanban*) is a status board that does not need
sprints. Drag a card to another column to change its status — Redmine's workflow
still decides which moves are legal. The toolbar offers search, *My issues*,
swimlanes by assignee or priority, and a new-issue shortcut. Columns show their
issue count, estimated time and a red count when the WIP limit is exceeded.

### Several boards per project

A project is not limited to one Kanban. **Boards** (linked from the Kanban page)
lists them and lets a member create another — one per team, per service or per
stage. Each board has **columns**, and each column carries its own WIP limit and
policy text; a column without a limit falls back to the plugin-wide limit for that
status, and a board with no columns yet shows every task status so it works
immediately. Drag a card between columns to change its status; the move goes
through the same workflow checks as every other board.

### Board flow metrics

Every board has a **Flow metrics** page, linked from the boards list and from the
board itself, with a date range to apply. It measures the board's issues without
needing sprints:

- **Throughput** — issues closed per day.
- **WIP** — issues still open at the end of each day.
- **Cumulative flow diagram** — how many issues sat in each status at the end of
  each day, built from the status change history, with a colour legend per status.
- **Control chart** — cycle time of each issue closed in the range, the mean, and
  the p50–p85 band.
- Two tables repeat the daily counts and the cycle-time numbers, and the same
  figures are available as JSON at
  `GET /projects/:project_id/kanban_boards/:id/flow.json`.

When the project profile enables build status, a **Build state** select sits above
the board and narrows the cards to the ones whose newest build result is passed,
failed, running or canceled.

### Classes of service and column policies

An administrator can pick a **list** custom field as the *class of service* on the
settings page. A value of `expedite` (case and spaces are normalised) marks the
item as expedited: it carries an **Expedite** badge, is ordered ahead of everything
else on the sprint board, and is **exempt from WIP limits** on every board — the
count shown in a column header excludes it, because rushing work is not counted
against flow.

**Column policies** are free text per status, printed on the column header so the
agreement is visible where the work happens — for example *"No new work: finish
first"*. A policy is only displayed, it is never enforced.

## 18. Portfolio and the Agile hub

The single **Agile** menu entry (top, account or administration menu, as the
administrator configures it) opens the Agile hub. The hub links the global board
and portfolio, plus every project's Scrum, WBS, Gantt and Kanban pages the user
may access.

**Agile → Portfolio** shows every visible project in Active, Closed and Archived
columns. Administrators can drag a project
card between columns to change its project status.

### Portfolio ordering

Dropping a project card in the portfolio also stores where it was dropped. The
order is kept in the plugin's own table, not in Redmine's projects table, so
nothing core is modified; projects without a stored position follow the ordered
ones alphabetically.

### Program board

`/agile/program` (linked from the Agile page when global Agile is enabled) puts
every epic of your visible projects against the open sprints. Each cell shows
`closed/total` of that epic's issues in that sprint, so a programme's load and
progress read at a glance across sprints. It is a planning view: nothing here
changes a sprint.

### Dependency graph

The dependency check on the product backlog also draws the graph: issues as boxes
layered left to right by dependency, arrows from a blocker to the work it blocks.
Unlike the matrix it shows the shape of the chain. `relates` and `duplicates`
relations are not drawn because they do not constrain a schedule, and a cycle is
laid out without hanging the page.

### Undoing a reschedule

Every Gantt reschedule records the dates it changed. **Undo last reschedule**
restores them. This is undo for dates only — it never deletes or restores issues.

### Chart options and the newer charts

The sprint statistics page carries a small **chart options** form: *Unit* (issues,
hours, story points) and *Interval* (day, week, month, quarter, year, Auto). Auto
picks day for a month, week up to half a year, month up to three years, quarter up
to ten, then year. Non-working days from the Redmine setting are listed next to it.

The same form keeps **saved chart views** (unit, interval and cycle statuses) per
user: *Save this view* asks for a name, the choose list applies it again with one
click and *Delete* removes it.

Behind it the page adds: **issues burndown** by count (actual, total, ideal),
**created vs closed**, **tracker cumulative flow** (closed items included),
**trend lines** (created and closed averages per bucket), the **sprints velocity**
bars with scope and done plus the four tiles, the **scope burndown** table with
*Estimated sprints left*, and the cycle-time chart now draws a band once five
issues are closed. The burndown page adds the **sprint history** table: which day
an issue entered or left the sprint and by how much its estimate or story points
moved — read from the journals.

### Release burndown

Each version has a **Release burndown** page,
`/projects/:project_id/versions/:version_id/burndown` (linked from the release
plan): the story points still open in that version day by day against the ideal
line to the version due date, with the committed total and the closed count.
Issues without story points count as one point and the links below the table
switch the chart to the issue count. The same series is at
`GET /projects/:project_id/versions/:version_id/burndown.json`. The same
three figures are repeated in a **Release burndown** box at the bottom of
Redmine's own version page when the project runs the agile module.

### Issue agile history

**History below the issue's agile panel** (`/issues/:issue_id/history`, linked as
*Agile history*) lists every journaled change of the issue's status, assignee,
sprint, done ratio, estimate and story points with its date and author, then the
periods the issue spent in each status with their durations. *Export CSV* saves
the same table. It reads the journals only — nothing is rewritten — and needs
*View sprint board* on the issue's project. Because the journals are Redmine's own
record, the page is read-only by design: a change written without a journal (a
direct database edit, an import) cannot be corrected from here, and the history
and the charts built from it do not show it.

### Delivered progress

Every project shows a **Delivered progress** percentage: closed story points over
total story points when a story-point field is configured, otherwise the closed
issue share. *Project progress method* on the **General & Spillover** tab switches
it to issue count, estimated hours or priority weighting; *include subtasks* counts
child issues too. A parent project is the size-weighted average of its children and
its own issues. The box sits in the project sidebar (switch it off with *show in
sidebar*), the number is on the portfolio board card, as the **Delivered
progress** column of the project list (and its CSV export) and at
`GET /projects/:project_id/progress.json`.

## 19. Capacity and WIP limits

The sprint board shows committed hours against the team's declared capacity, and
warns when the sprint is over-allocated. The product backlog adds a
*Sprint capacity vs commitment* table for every open sprint, with a per-member
breakdown.

WIP limits are configured per status under **Administration → Plugins → Agile
Redmine plugin**.
Leave a status blank to use the global limit. Warnings appear on the board and
are returned when a move would exceed a limit. With *WIP limit policy* set to
**Block the move** the move is refused instead, on the sprint board and on the
Kanban board, and expedite items are never counted.

## 20. Planning Poker

The product backlog has a **Planning Poker** bar. Enter a PBI id and your story
points and vote; votes stay hidden until **Reveal**. **Commit** writes the agreed
points to the PBI. Only users with **Edit product backlog** can vote or commit,
and only PBI trackers can be estimated.

## 21. Plugin settings

Settings live under **Administration → Plugins → Agile Redmine plugin → Configure** and are split
into four tabs. All four are installation-wide: the values apply to every project
that uses the plugin.

| Tab | What it holds |
| --- | --- |
| **General & Spillover** | Plugin-wide behaviour, plugin tips, spillover, sprint-completion notification, monthly reports, webhook delivery, the CI token, Definition of Done enforcement, scope-creep display, the PBI, task, spike and refactor trackers with their card fields, the story-points / blocked / simple-PBI / class-of-service custom fields, blocker escalation, global and per-status WIP limits with the warn/block policy, column policies, Gantt holidays, automatic PBI status updates and the new-sprint defaults |
| **Sprint Board & Trackers** | Post-it appearance, the statuses that act as board and verification columns, clearing the assignee on new tasks, card fields per tracker, speed thresholds, inheriting PBI attributes and project totals |
| **Charts & PBI Display** | Sprint burndown day-zero option, product backlog journaling and dependency check on reordering, the columns and values shown on the product backlog, and the product burndown range |
| **Agile (global)** | The single Agile entry, the global board link and the User Manual button, not project scoped |

### AI access (MCP)

The **Agile (global)** tab has an **AI access (MCP)** box. Tick *Enable the MCP
endpoint* and the plugin publishes `https://<your-redmine>/agile_mcp` (the address
is generated from the installation, shown read-only) plus a generated **access
token**; paste both into the MCP servers page of your AI client (transport HTTP,
`Authorization: Bearer <token>`), or click **Download settings as XML** to hand the
address, the tool list and the token to another plugin as an `<agile-mcp version="1">`
document (the file carries the token, so treat it as a credential). The **Generate new token** button next to the
token field asks the server for a fresh one and fills the field with it — click
**Apply** to keep it, so the token is only stored when the settings are saved. The
endpoint answers JSON-RPC 2.0 (`initialize`, `tools/list`, `tools/call`) and
exposes read-only tools: project progress, sprint list, sprint velocity, release
burndown, issue history, issues timeline — each limited to the projects the account
issuing the token can see. Nothing through this endpoint writes; leave the
checkbox off and the endpoint answers 403.

### Settings added in 1.4.0

Every one of them defaults to the behaviour of the previous release, so an
upgrade changes nothing until an administrator asks for it. The full list with
every key is in the project README; these are the ones to look for after an
upgrade.

| Setting key | Tab | Default | What it does |
| --- | --- | --- | --- |
| `wip_limit_policy` | General & Spillover | `warn` | `block` refuses a move into a column that is at its WIP limit, on the sprint board and the Kanban board |
| `sprint_due_reminder_days` | General & Spillover | `1` | One mail to the project members that many days before the sprint end date; `0` off |
| `sprint_overdue_action` | General & Spillover | `notify` | What the background job does when a sprint passed its end date: notify the members or close it with spillover |
| `allow_sprint_overlap` | General & Spillover | on | Switch off to refuse a sprint whose dates overlap another sprint of the same project |
| `auto_create_next_sprint` | General & Spillover | off | Closing a sprint opens the next one: next name, next working day, same length |
| `ci_gate_closing` | General & Spillover | off | Refuse closing a PBI while its newest reported build state is not `passed` (projects running `ci_status` only) |
| `project_progress_method` | General & Spillover | `story_points` | `issue_count`, `estimate_hours` or `weighted_priority` instead of story points |
| `project_progress_include_subtasks` | General & Spillover | off | Count child issues on their own as well as the top-level issue |
| `project_progress_show_in_sidebar` | General & Spillover | on | The Delivered progress box on the project overview |
| `board_poll_interval_seconds` | Sprint Board & Trackers | `0` | Seconds between board version checks; `0` off, minimum 5 |

### The Agile entry

*Enable global Agile features* is the master switch. With it off there is no Agile
entry in any menu and the Agile Portfolio answers 403. With it on, *Agile menu
location* decides where the single entry appears: the top menu, the account menu,
the administration menu (administrators only) or nowhere. The entry opens
`/agile`, which lists every project with an Agile module enabled, so one entry
reaches every board; the plugin icon always sits next to the entry. *Agile menu
caption* changes the label, *Show the Global board in the Agile hub* controls the
global board link inside that page, and *User Manual* opens this manual in a dialog
on the same page, like the *Help* dialog.

### WIP limits

A limit can be set per status on the **General & Spillover** tab; a blank
per-status limit falls back to the installation-wide limit, and the warning
cannot be switched off for a single status. *WIP limit policy* decides what
happens when a limit is exceeded: **Warn only** prints the warning and still moves
the card (default), **Block the move** refuses the move on both the sprint board
and the Kanban board. Expedite items are never counted towards a limit.

### Scheduled reports

Schedules are managed on their own screen, linked as **Scheduled reports** at the
top of the settings page. Delivery requires a running Sidekiq worker: schedules
fire from the background worker, not from a page view. That screen also shows the
worker heartbeat, recent deliveries, failed webhook deliveries and the users who
opted out. A stale heartbeat means nothing is being delivered.

### Sprint and timeline API

The REST surface speaks the same vocabulary as the boards:

- `/projects/:project_id/agile_sprints` — list (`name`, `status` open/active/closed,
  `from`/`to`, `include_shared`, paging), show with the sprint's story points,
  done ratio and hours (+ `include=issues`), create (`status` 0 open / 1 active /
  2 closed, `sharing` 0–4), update (204) and delete — **delete unlinks the issues,
  they stay**. Sprints of one project may not overlap unless one is shared or
  *Allow overlapping sprint dates* is on.
- `/issues/:issue_id/agile_data` — `position`, `story_points`, `agile_sprint_id`;
  `PUT /issues/:id.json` accepts `issue[agile_data_attributes][agile_sprint_id]`.
- `/agile/issues_timeline` — the history of the status, assignee, sprint, story
  points, estimate and other tracked fields of up to 100 issues: `mode=events`
  returns the initial state, each journaled change with its time and author, the
  final state and the referenced statuses, users and sprints; `mode=durations`
  returns seconds in each status, per assignee (`by_assignee`), per status and
  assignee together (`in_status_by_assignee`), transitions and sprint entries.
  `count_only=1` answers only the total and the event count per issue;
  `include[]` trims the answer to the sections you want (`initial`, `events`,
  `final`, `refs` in events mode, plus `span`, `in_status`, `by_assignee`,
  `in_status_by_assignee`, `transitions`, `sprint_enters` in durations mode);
  `limit`/`offset` page over the issues and the answer says whether there is
  more (`has_more`, `next_offset`); `fields[agile_sprint_id][values][]` selects
  every issue that was ever in those sprints and reports `sprint_member` with the
  sprint entered and left. A response carrying too many events is refused with a
  422 asking you to narrow the window or the selection. The assignee is an
  `{id, type}` object (a group is never expanded into its members). Sprint moves
  are journalled from this release on, so older history has no sprint events.

## 22. Methodology profile

**Project → Settings → Methodology** tells the plugin which methodology the project
runs: Scrum, Kanban, Scrumban, Lean or XP. The plugin then shows only the artefacts
that methodology needs — for example a Kanban project has no Sprint or Product
backlog entry in the project menu, and a Scrum project shows no pairing panel or
build-state filter. The tab's help dialog lists the same matrix, and the line under
the matrix names the artefacts active for this project now.

Leave the field empty to keep every artefact, which is the behaviour of earlier
versions. Changing the methodology never deletes work items, sprints or boards; it
only changes which screens the project offers, and setting it back restores them.

Under the matrix, **Extra practices** adds individual practices on top of the
preset — for example Scrum plus the Lean metrics, or Kanban plus XP pairing. Extras
never remove anything the preset enables. WBS and Agile Gantt are independent
project modules and are not governed by this profile; untick them on the project's
**Modules** tab if the project does not want them.

| Methodology | What it turns on |
| --- | --- |
| Scrum | Sprints, product backlog, boards, WIP limits, flow metrics, release plan, retrospectives |
| Kanban | Boards, WIP limits, flow metrics |
| Scrumban | Sprints, product backlog, boards, WIP limits, flow metrics, release plan |
| Lean | Boards, WIP limits, flow metrics, plus flow efficiency, wait time, WIP age, rework and the value stream |
| XP | Everything in Scrum, plus pairing sessions, build status and the XP dashboard (not the Lean metrics; add those as extra practices) |

---

## 23. XP practices

XP runs the Scrum cadence (sprints, product backlog, boards, retrospectives) and
adds the engineering practices the plugin can hold: pairing sessions, build
status and the spike / refactor distinction. They appear on cards, on the issue
and in the statistics when the project's methodology enables them; the XP profile
turns them on, a project with no profile shows them too, and a Scrum or Kanban
project can add them as extra practices.

Not modelled, by design: test-first programming (Redmine holds no test data),
whole team / on-site customer, coding standards, metaphor and the 40-hour week.

### Closing needs a green build (optional)

*Require a passed build to close a PBI* on the **General & Spillover** tab turns the
build status into a gate: in a project that runs the `ci_status` practice, closing
a PBI whose newest reported build is not `passed` is refused with a message naming
that state. It applies on the sprint board, the Kanban board, the issue form and
the API. A PBI with no build reported yet is not blocked, and the gate is off by
default.

### The XP dashboard

With the XP profile the project menu has an **XP** entry (`/projects/:project_id/xp`).
For a date range it shows:

| Section | What it tells you |
| --- | --- |
| Pairing | finished sessions, minutes paired, the running session, minutes per member (bar chart), and the pairs that worked together |
| Build status | build states reported in the range and the **pass rate** — passed over the passed + failed builds (running and canceled are not outcomes) |
| Technical work | spike and refactor issues against all issues, with the trackers in use |

**Build history** (linked from the dashboard) lists the newest build states reported
in the range, newest first, at most 50. The same numbers are at
`GET /projects/:project_id/xp.json` and `GET /projects/:project_id/xp/pairing.json`.
The page needs the *pairing* practice; the build sections need *build status*.

### Spike and refactor work

An administrator maps **Spike trackers** and **Refactor trackers** under
**Administration → Plugins → Agile Redmine plugin → Configure**, on the
*General & Spillover* tab. Issues carrying one of those trackers:

- show a **Spike** or **Refactor** chip on the sprint board card, the product
  backlog card and the Kanban card;
- can be filtered by **Work type** in the WBS page and on the product backlog
  board — the select appears only once a spike or refactor tracker is mapped, and
  the backlog filter narrows the PBIs already listed, so a spike tracker counts
  there only if it is also a PBI tracker;
- are counted in the **Technical work** table at the bottom of the project
  statistics page (`/projects/:project_id/scrum/stats`): issue count, closed
  count and story points for spikes and for refactorings, plus the project's
  pairing session count and pairing minutes. The same numbers are in the statistics
  JSON as `technical_work`.

### Pairing sessions

A pairing session records who drove, who navigated and how long it lasted. Both a
driver and a navigator are required.

On the issue page, with the **Log pairing sessions** permission, the *Pairing
sessions* panel starts a session by picking a driver and a navigator, shows the
running session with a **Stop pairing** button, and lists the finished sessions
with their minutes. While a session runs the card carries a *Pairing* chip; on
a card of an issue that is not paired, a **Start pairing** link opens the issue at
the pairing panel. A session needs two different people, may not end before it
starts, and only one session may run on an issue at a time.

| Action | Endpoint |
| --- | --- |
| List an issue's sessions | `GET /issues/:issue_id/pair_sessions.json` |
| Start a session | `POST /issues/:issue_id/pair_sessions.json` with `driver_id`, `navigator_id`, `started_at` |
| Stop a session | `POST /issues/:issue_id/pair_sessions/:id/stop.json` with `ended_at` |

A running session has no duration — `minutes` is `null` until it is stopped, and
stopping twice keeps the first end time.

### Build status

`POST /agile/ci_status.json` accepts `issue_id`, `state` (`passed`, `failed`,
`running` or `canceled`), and optionally `ref`, `url`, `reported_at` and a
payload. The caller authenticates with the **CI token** setting, sent as the
`token` parameter; an empty token disables the endpoint. The newest 50 states per
issue are kept, `state` is validated, `url` must start with `http://` or
`https://` (it becomes a link) and `reported_at` must be a parseable time, so a
misconfigured pipeline cannot store something the issue page would refuse to
render.

The newest state is shown on the issue page as a **Build status** panel with its
time, ref and a *Build details* link, followed by the last five states as a small
table; the same states are at `GET /issues/:issue_id/ci_statuses.json`. Cards show
the state as a chip, and a Kanban board filters by it: **Build state** above the
board, one of all, passed, failed, running or canceled.

---

## 24. Definition of Done

**Project → Settings → Definition of Done** lists the lines an issue must satisfy
before it may be closed: type a label in a row to add a line, clear the label to
remove the line, and tick **Required** for a line that must block closing. With the
*Require all child tasks to be closed before closing a PBI* setting on, closing an
issue whose project has lines requires every line marked **Required** to be ticked;
optional lines never block. A project with no lines keeps the older rule, so nothing
changes until you add one.

Every issue of the project shows the lines as a **Definition of Done** checklist
with a `done / total` counter; tick a line to save it (the page saves as you tick,
and the **Save** button works without JavaScript). Ticking is an issue edit, so it
needs the normal *Edit issues* permission. The issue form shows the same lines as
a read-only reminder, and the tooltip on a required line says that closing is
refused until it is ticked.

The same list is available to administrators at
`GET`/`PUT /projects/:project_id/agile_dod_items.json`, and managing it needs the
**Manage Definition of Done** permission.

---

## 25. Lean flow

A project whose methodology is Lean (or that has the Lean practices as extras) gets
two pages and a set of panels. They measure the flow from real status history —
nothing is estimated.

### The Lean page

**Lean** in the project menu opens the dashboard, with a date range to apply and a
board select when the project runs several boards:

| Metric | What it answers |
| --- | --- |
| **Flow efficiency** | Share of the lead time that was active work (or cycle time over lead time when no stage is classified), shown next to the project target |
| **Wait time** | Share of the lead time spent in queue stages, and the queue statuses that produce it |
| **WIP age** | How long the open items have been in their current status: average, max and the five oldest |
| **Rework** | How many stage moves went backwards, out of all moves |
| **Forecast** | Little's Law: average WIP divided by throughput, in days |
| **Value stream** | The board's stages in column order with average dwell time and share of time (its own page, linked from the dashboard) |

### Stage types

The wait/work classification lives on the board column: the column editor on a
Kanban board offers a **Stage type** select — *Working* or *Queue*. A queue column
prints a **Queue** badge in its header. Without a queue column no wait time is
reported and the dashboard says so.

### Settings

**Project → Settings → Lean** holds the **Flow efficiency target** and an optional
**Waste reason field** (a list custom field). The settings are per project and are
also at `GET`/`PUT /projects/:project_id/lean.json`.

### On cards and on the issue

Cards show the **age in status** chip and, when the issue is marked blocked, the
**blocked** chip with its days. The issue page shows the issue's **flow history**:
the days it spent in each status, marked as working or queue.

## 26. FAQ

**The board is empty.**
No trackers or statuses are mapped, so the board filters on empty lists and
renders no PBIs and no tasks. An administrator must set the PBI and task trackers
and the board statuses — or, on a test installation, run
`redmine:plugins:Agile_Redmine_plugin:demo:configure`.

**I cannot drop a card in a column I expect.**
The issue's workflow does not allow that transition. Fix it under
**Administration → Workflows**, not on the board.

**Why does a card show a Mid-Sprint badge?**
The PBI was created after the sprint started and scope-creep highlighting is on.

**Why is my burndown flat?**
No status changes were journalled in the sprint window, or pending effort was
never entered on the tasks.

**Where are my saved global-board views?**
On the server, one row per user in the plugin's `scrum_board_queries` table, so
they follow you across machines and a cleared browser cache does not touch them.
Colour rules are stored with the view.

**Can I reopen a closed sprint?**
Yes — set its status back to `open`. Spillover already moved the unfinished work
out, so re-add what you need.

**Does deleting a sprint delete my issues?**
No. Issues are detached from the sprint, not destroyed. Sprint efforts and the
retrospective are deleted with the sprint.

**Nothing was emailed when I closed the sprint.**
Check `notify_on_sprint_completed`, and check Redmine's mail configuration — the
plugin sends through Redmine's own mailer.

**The webhook does not fire.**
Only `http` and `https` URLs are accepted. The host is resolved first, and the
request is refused if any resolved address is loopback, link-local, private or
reserved — so a name pointing at an internal host is rejected as well as a
literal private IP. Check the log for the rejection reason.
