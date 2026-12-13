# Redmine Scrum Plugin — User Manual

Version 1.1.0 · Redmine 6.0+ · GPLv2 licence

This manual is for the people who use the plugin day to day: product owners
running the backlog, scrum masters running the board, and team members moving
cards. Administrator configuration is covered in
[README.md](README.md#configuration); this document starts from a project that is
already set up.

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
18. [Portfolio](#18-portfolio)
19. [Capacity and WIP limits](#19-capacity-and-wip-limits)
20. [Planning Poker](#20-planning-poker)
21. [FAQ](#21-faq)

---

## 1. First steps

| Step | Where | What to do |
| --- | --- | --- |
| 1 | **Project → Settings → Modules** | Enable **Scrum** |
| 2 | **Administration → Plugins → Scrum → Configure** | Map PBIs and tasks to trackers, and statuses to board columns |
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

Administrators manage report schedules at **Administration → Plugins → Scrum →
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
- **Search** filters cards; the **project** dropdown filters to one project.
- **Save view preset** stores the current filter state under a name in your
  browser (`localStorage`), per user and per browser.
- **Load saved view** restores a preset; **Delete** removes it; **Reset** clears
  to the default view.
- Presets are stored locally, not on the server — they do not follow you to
  another machine or browser.

---

## 6. Sprint lifecycle

### Creating a sprint

**Project → Sprints → New sprint**. A name and both dates are required (only the
product backlog record is exempt). Names must be unique within a project.

The form pre-fills the default name and length configured by the administrator
(default `Sprint 1`, ten days).

### Planning effort

Open the sprint's **Edit effort** page to record each team member's available
hours for the sprint. The plugin compares total committed effort against the
declared team effort and warns when the sprint is over-allocated. Leave planning
gaps visible rather than silently over-committing — the warning exists to be
acted on.

### Adding work

- From the board, create PBIs and tasks directly.
- From the product backlog, move a PBI into the sprint.
- From a sprint, use **Move to last sprint** or **Move to product backlog** to
  push work back out.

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

## 17. Kanban

The **Kanban** tab (module *Kanban*) is a status board that does not need
sprints. Drag a card to another column to change its status — Redmine's workflow
still decides which moves are legal. The toolbar offers search, *My issues*,
swimlanes by assignee or priority, and a new-issue shortcut. Columns show their
issue count, estimated time and a red count when the WIP limit is exceeded.

## 18. Portfolio and the Agile hub

The single **Agile** menu entry (top, account or administration menu, as the
administrator configures it) opens the Agile hub. The hub links the global board
and portfolio, plus every project's Scrum, WBS, Gantt and Kanban pages the user
may access.

**Agile → Portfolio** shows every visible project in Active, Closed and Archived
columns. Administrators can drag a project
card between columns to change its project status.

## 19. Capacity and WIP limits

The sprint board shows committed hours against the team's declared capacity, and
warns when the sprint is over-allocated. The product backlog adds a
*Sprint capacity vs commitment* table for every open sprint, with a per-member
breakdown.

WIP limits are configured per status under **Administration → Plugins → Scrum**.
Leave a status blank to use the global limit. Warnings appear on the board and
are returned when a move would exceed a limit; they do not block the move.

## 20. Planning Poker

The product backlog has a **Planning Poker** bar. Enter a PBI id and your story
points and vote; votes stay hidden until **Reveal**. **Commit** writes the agreed
points to the PBI. Only users with **Edit product backlog** can vote or commit,
and only PBI trackers can be estimated.

## 21. FAQ

**The board is empty.**
No trackers or statuses are mapped. An administrator must set the PBI and task
trackers and the board statuses.

**I cannot drop a card in a column I expect.**
The issue's workflow does not allow that transition. Fix it under
**Administration → Workflows**, not on the board.

**Why does a card show a Mid-Sprint badge?**
The PBI was created after the sprint started and scope-creep highlighting is on.

**Why is my burndown flat?**
No status changes were journalled in the sprint window, or pending effort was
never entered on the tasks.

**Where are my saved global-board presets?**
In your browser's local storage. Clearing site data removes them, and they do
not transfer between machines.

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
