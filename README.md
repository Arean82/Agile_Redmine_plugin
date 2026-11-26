# Redmine Scrum Plugin

[![Version](https://img.shields.io/badge/version-0.24.0-green.svg)](https://github.com/Arean82/scrum/releases)
[![Redmine](https://img.shields.io/badge/redmine->=5.0-blue?logo=redmine&logoColor=%23B32024&labelColor=f0f0f0&link=https%3A%2F%2Fwww.redmine.org)](https://www.redmine.org)
[![Ruby](https://img.shields.io/badge/ruby->=3.0-red?logo=ruby&logoColor=white)](https://www.ruby-lang.org)
[![License: GPL-2.0](https://img.shields.io/badge/License-GPLv2-green.svg)](license.txt)

*Maintained and modernized by **Arean Narrayan** (<arean@synorastudio.in>)*  
*Original Author: Emilio González Montaña ([Ociotec](https://redmine.ociotec.com/projects/redmine-plugin-scrum))*

---

## Overview

The **Scrum Redmine Plugin** introduces full Scrum and Agile methodology support to Redmine projects. It allows teams to plan sprints, track product backlogs, visualize velocity, manage story points, and monitor sprint burndown charts directly inside Redmine.

Compatible with **Redmine 5.x, 6.x, and 7.x** running on **Ruby 3.0+** and **Rails 7+**.

---

## Key Features

- **Sprint Spillover (Jira-Style Rollover):**
  - **Automated Mode:** Automatically moves incomplete/open PBIs to the next upcoming sprint or product backlog whenever a sprint is closed.
  - **Manual Mode:** One-click action button directly on the Sprint Board allowing instant spillover of incomplete items.
  - **Configurable Destination:** Choose whether spilled-over issues move to the **Next upcoming Sprint** or to the **Product Backlog**.
  - Adds transparent audit trail notes to issue journals documenting the spillover.
- **Modern Agile Board & Card UI:**
  - Modern card design with rounded corners, subtle elevation shadows, and clean hover transitions (eliminating 2010 harsh drop shadows and janky 1.14x scaling).
  - Modern column borders and clean flexbox layout headers.
- **Sprint Header Metrics Bar:**
  - Live progress pills at the top of the board: Status, Days Left countdown, Story Points completion ratio, and PBIs count.
- **Instant Client-Side Filtering & Search:**
  - **Live Search bar:** Instant card search by keyword as you type.
  - **"My Tasks" filter button:** Toggle to view only tickets assigned to you with one click.
- **Card Tag Chips:**
  - Automatically displays tags on cards as clean visual badges with support for tag plugins.
- **Quick Task Addition:**
  - Instant `+ Add Task` shortcut under each PBI column row.
- **Sprint Planning & Interactive Board:**
  - Visual post-it style sprint taskboard with drag-and-drop status changes.
  - Sprints list with dates, speed, estimated vs. spent hours, and progress metrics.
  - Color-coded tasks by role (doer, reviewer).
- **Product Backlog Management:**
  - Backlog prioritization with drag-and-drop reordering.
  - Multi-sprint planning and PBI (Product Backlog Item) sorting.
- **Burndown & Velocity Charts:**
  - Sprint burndown charts (hours & story points).
  - Product backlog release planning and velocity tracking.
- **Effort & Estimation:**
  - Story points and remaining story points tracking.
  - Pending effort calculations per sprint and per team member.
- **REST API Integration:**
  - Endpoints for managing Sprints, PBIs, and Sprint Boards programmatically.

---

## Requirements

- **Redmine:** 5.0.0 or higher (including Redmine 6.x and 7.x)
- **Ruby:** 3.0+
- **Database:** PostgreSQL, MySQL, or SQLite3

---

## Installation

1. Navigate to your Redmine plugins directory:
   ```bash
   cd /path/to/redmine/plugins
   ```

2. Clone this repository:
   ```bash
   git clone https://github.com/Arean82/scrum.git
   ```

3. Install bundle dependencies and run migrations:
   ```bash
   cd /path/to/redmine
   bundle config set --local without 'development test'
   bundle install
   bundle exec rake redmine:plugins:migrate RAILS_ENV=production
   ```

4. Restart your Redmine application:
   ```bash
   touch tmp/restart.txt
   ```
   *(or `sudo systemctl restart redmine`)*

---

## Configuration

1. Log in as an Administrator and go to **Administration** → **Plugins**.
2. Click **Configure** next to **Scrum Redmine plugin**:
   - Map trackers used for **PBIs** (e.g. Feature, User Story) and **Tasks**.
   - Select custom fields for **Story Points**, **Remaining Story Points**, and **Blocked**.
   - Configure sprint taskboard colors and auto-update options.
3. Enable the **Scrum** module in your project's settings (**Project** → **Settings** → **Modules**).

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

---

## Authors & Maintainers

- **Modernization & Maintenance:** **Arean Narrayan**  
  - Email: [arean@synorastudio.in](mailto:arean@synorastudio.in)  
  - GitHub: [@Arean82](https://github.com/Arean82)  
  - Repository: [https://github.com/Arean82/scrum](https://github.com/Arean82/scrum)
- **Original Author:** Emilio González Montaña ([Ociotec](https://redmine.ociotec.com/projects/redmine-plugin-scrum))

---

## License

This plugin is distributed under the GNU General Public License v2 (GPLv2). See [license.txt](license.txt) for full details.
