# Redmine Scrum Plugin

[![Version](https://img.shields.io/badge/version-1.0.0-green.svg)](https://github.com/Arean82/scrum/releases)
[![Redmine](https://img.shields.io/badge/redmine->=6.0-blue?logo=redmine&logoColor=%23B32024&labelColor=f0f0f0&link=https%3A%2F%2Fwww.redmine.org)](https://www.redmine.org)
[![Ruby](https://img.shields.io/badge/ruby->=3.3-red?logo=ruby&logoColor=white)](https://www.ruby-lang.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](license.txt)
[![CI](https://github.com/Arean82/scrum/actions/workflows/ci.yml/badge.svg)](https://github.com/Arean82/scrum/actions/workflows/ci.yml)

*Maintained and developed by **Arean Narrayan** (<arean@synorastudio.in>)*

---

## Overview

The **Redmine Scrum Plugin** is a modern, full-featured Agile & Scrum project management suite for Redmine. It transforms Redmine projects into responsive, real-time Agile workspaces with sprint boards, backlog planning, automated sprint spillover, capacity warnings, retrospectives, roadmaps, executive analytics, and a complete REST API.

Compatible with **Redmine 6.x and 7.x** running on **Ruby 3.3+** and **Rails 7.2+**.

---

## Key Features

### 1. Modern Sprint Board & Global Board
- **Trello/Jira-Style Card UI:** Clean rounded cards, soft elevation shadows, color-coded tag chips, and smooth hover micro-interactions.
- **Workflow-Aware Drag & Drop:** Dragging any task highlights workflow-allowed status columns in **green** and blocked columns with **red stripes**.
- **Collapsible Columns & Sub-Columns:** Click any column header to collapse/expand it; statuses sharing a `Prefix: Name` format (e.g., `Dev: Review`, `Dev: Test`) automatically group under a merged parent header.
- **WIP Limit Warnings:** Live card counters per column with amber/red alerts. The limit is configurable per installation (**Administration → Plugins → Scrum → Configure → WIP limit**).
- **Global Cross-Project Board (`/scrum/board`):** View all active sprints across every project in one unified view, with **Save / Load View Presets**.

### 2. Instant Filtering, Swimlanes & Shortcuts
- **Live Search & Quick Filters:** Real-time card search, **Assignee** dropdown, **My Tasks** toggle, and **Due Date** filters (**Overdue**, **Today**, **This Week**).
- **Dynamic Swimlanes:** Group board rows by **PBI**, **Assignee**, **Tracker**, or **Priority**.
- **Card Color-By Mode:** Color-code cards by **Tracker**, **Priority**, or **Project**.
- **Compact Card View:** Toggle between full and compact card layouts.
- **Keyboard Shortcuts:**
  - `o` — Toggle **My Tasks**
  - `e` — Reset all filters
  - `s` — Switch to **Compact** card view
  - `n` — Switch to **Normal** card view

### 3. Sprint Lifecycle, Spillover & Capacity
- **Configurable Sprint Spillover:** Choose **Manual** (one-click `⤹ Spillover Incomplete Issues` button on the board) or **Automatic** (runs when a sprint is closed) targeting either the **Next Sprint** or **Product Backlog**, with full journal audit trails.
- **Capacity & Leave Planning Warning:** Automatically compares committed estimated hours against available team effort and alerts when a sprint is over-allocated.
- **Definition of Done (DoD) & Auto-Close PBI:** Optionally block closing a PBI until all child tasks are closed, and auto-close PBIs when their last task finishes.
- **Scope Creep Indicator:** Automatically flags PBIs added after the sprint start date with a `Mid-Sprint` badge.
- **On-Board Quick Add & Edit:** `+ Add Task` inline shortcuts and AJAX edit modals.

### 4. Project Management & Agile Analytics
- **Sprint Retrospective (`/sprints/:id/retrospective`):** Structured 3-column board (*What Went Well*, *What Didn't Go Well*, *Action Items*).
- **Epic → PBI → Task Rollup (`/sprints/:id/epics`):** 3-level hierarchy view grouped by Target Version/Epic with Story Point progress bars.
- **Release & Sprint Roadmap (`/sprints/:id/roadmap`):** Visual timeline of project sprints and schedules.
- **Charts & Metrics (`/sprints/:id/stats`):**
  - **Sprint Burndown** (Hours & Story Points)
  - **Sprint Burnup** (Completed vs. Total Scope SPs)
  - **Cumulative Flow Diagram (CFD)**
  - **Velocity** (Last 6 sprints)
  - **Lead Time & Cycle Time**

### 5. Notifications & Webhooks
- **Email Reports:** Sprint Completion summaries are sent automatically when a sprint is closed and `notify_on_sprint_completed` is on. `SprintMailer#monthly_report` exists but is **not scheduled** — call it from your own cron/rake task with a project and recipient list.
- **Slack / Webhook Integration:** Configure a webhook URL in plugin settings to receive automated JSON notifications when sprints close.

---

## Installation

1. Clone the repository into your Redmine `plugins/` directory:
   ```bash
   cd $REDMINE_HOME/plugins     # your Redmine home directory (or cd /path/to/redmine )
   git clone https://github.com/Arean82/scrum.git
   ```
2. Run plugin database migrations:
   ```bash
   cd $REDMINE_HOME     # your Redmine home directory (or cd /path/to/redmine )
   bundle exec rake redmine:plugins:migrate RAILS_ENV=production
   ```
3. Restart Redmine.
4. Configure the plugin under **Administration → Plugins → Scrum → Configure** (organized into **General & Spillover**, **Sprint Board & Trackers**, and **Charts & PBI Display** tabs).

---

## REST API Reference

Redmine Scrum provides full REST API capabilities with token (`X-Redmine-API-Key` or `key=...`) and HTTP Basic authentication:

### 1. Sprints CRUD API
| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/projects/:project_id/sprints.json` | List all sprints and product backlogs in a project |
| `GET` | `/sprints/:id.json` | Retrieve full sprint details (PBIs, story points, task hierarchy) |
| `POST` | `/projects/:project_id/sprints.json` | Create a new sprint (`sprint[name]`, `sprint[sprint_start_date]`, `sprint[sprint_end_date]`) |
| `PUT` | `/sprints/:id.json` | Update sprint properties (`sprint[name]`, `sprint[status]`, etc.) |
| `DELETE` | `/sprints/:id.json` | Delete an empty sprint |
| `POST` | `/sprints/:id/spillover.json` | Programmatically trigger sprint spillover for uncompleted items |

### 2. Task & PBI Scrum Actions
| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `POST` | `/projects/:project_id/sprints/change_issue_status.json` | Move task/PBI to new status (`task=task_123&status=2` or `issue_id=123&status=2`) |
| `POST` | `/issues/:id/story_points.json` | Update Story Points on a PBI (`value=5`) |
| `POST` | `/issues/:id/remaining_story_points.json` | Update Remaining Story Points on a PBI (`value=2`) |
| `POST` | `/issues/:id/pending_effort.json` | Update Pending Effort hours on a task (`value=4.5`) |
| `POST` | `/issues/:id/assigned_to.json` | Update Assignee on a task/PBI (`value=user_id`) |
| `POST` | `/scrum/:sprint_id/create_pbi.json` | Create a PBI directly assigned to a sprint |
| `POST` | `/scrum/:pbi_id/create_task.json` | Create a task under a PBI |
| `GET` | `/issues/:id/tasks.json` | Get all task breakdown details for a PBI |
| `GET` | `/sprints/:id/user_stats.json` | Get per-user effort & task completion stats for a sprint |
| `GET` | `/sprints/:id/burndown_data.json` | Get sprint burndown chart data series in JSON |

---

## Requirements

| Component | Minimum |
|---|---|
| Redmine | 6.0 |
| Ruby | 3.3 |
| Rails | 7.2 (bundled with Redmine 6+) |
| Database | whatever Redmine itself supports |

The plugin is developed and tested against Redmine 7.0 / Rails 8.1 / Ruby 4.0; the `requires_redmine` guard in `init.rb` enforces Redmine 6.0 or newer.

---

## Running the tests

Ruby tests (from the Redmine root, using the interpreter the application runs on):

```bash
BUNDLE_WITH=test bundle exec ruby -Itest plugins/scrum/test/unit/scrum_permissions_test.rb
BUNDLE_WITH=test bundle exec ruby -Itest plugins/scrum/test/unit/sprint_analytics_test.rb
BUNDLE_WITH=test bundle exec ruby -Itest plugins/scrum/test/unit/sprint_fixtures_test.rb
BUNDLE_WITH=test bundle exec ruby -Itest plugins/scrum/test/unit/scrum_license_test.rb
BUNDLE_WITH=test bundle exec ruby -Itest plugins/scrum/test/functional/api_contract_test.rb
BUNDLE_WITH=test bundle exec ruby -Itest plugins/scrum/test/functional/sprints_controller_test.rb
```

Client-side tests (Node.js 18+, no dependencies):

```bash
cd plugins/scrum && node --test test/javascript/*.test.js
```

`BUNDLE_WITH=test` is required when the installation's `.bundle/config` lists `BUNDLE_WITHOUT: "test"`.

Both suites run in CI on every push and pull request — see
[.github/workflows/ci.yml](.github/workflows/ci.yml). The Ruby job runs against
Redmine 6.0 and 7.0; the JavaScript job runs `node --test`.

When a plugin migration is added, the test database records a new schema version
and Rails rebuilds it on the next test run. That rebuild needs the `pgroonga`
extension, which only a PostgreSQL superuser can create. Install it once into
`template1` so every rebuilt database inherits it:

```bash
sudo -u postgres psql -d template1 -c 'CREATE EXTENSION IF NOT EXISTS pgroonga;'
```

---

## Documentation
- See [CHANGELOG.md](CHANGELOG.md) for release notes.
- See [USER_MANUAL.md](USER_MANUAL.md) for a complete end-user guide to board controls, keyboard shortcuts, spillover, and analytics.

---

## Authors & Maintainers

- **Maintainer & Developer:** **Arean Narrayan**  
  - Email: [arean@synorastudio.in](mailto:arean@synorastudio.in)  
  - GitHub: [@Arean82](https://github.com/Arean82)  
  - Repository: [https://github.com/Arean82/scrum](https://github.com/Arean82/scrum)

---

## License

This plugin is distributed under the **MIT License**. See [license.txt](license.txt) for the full text.

Every source file carries the same MIT header. The plugin began as a fork of
`redmine-plugin-scrum` by Emilio González Montaña; that authorship is preserved
in the file headers and in `license.txt`.
