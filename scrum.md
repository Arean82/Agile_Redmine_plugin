## Scrum Plugin API Documentation

> The canonical machine-readable contract is [`openapi/scrum.yml`](openapi/scrum.yml),
> which `test/unit/openapi_test.rb` pins against the router. This page is a
> narrative guide with response examples.

### Base URL
```
https://your-redmine.com
```

### Authentication
Use Redmine API key. Include in request header:
```
X-Redmine-API-Key: your_api_key
```
Or as query parameter:
```
?key=your_api_key
```

---

## API Endpoints

### 1. List all sprints for a project

```
GET /projects/:project_id/sprints.json
```

**Parameters:**

| Name | Type | Description |
|------|------|-------------|
| project_id | string | Project identifier or ID |
| limit | integer | Page size, clamped to 1–100 (default 25) |
| offset | integer | Rows to skip, clamped to 0 or greater (default 0) |

**Response:**
```json
{
  "sprints": [
    {
      "id": 1,
      "name": "Product Backlog",
      "start_date": null,
      "end_date": null,
      "status": "open",
      "is_product_backlog": true,
      "shared": false,
      "description": "Product backlog for project"
    },
    {
      "id": 2,
      "name": "Sprint 1",
      "start_date": "2024-01-01",
      "end_date": "2024-01-14",
      "status": "open",
      "is_product_backlog": false,
      "shared": true,
      "description": "First sprint"
    }
  ]
}
```

---

### 2. Get sprint details with all PBIs

```
GET /sprints/:id.json
```

**Parameters:**

| Name | Type | Description |
|------|------|-------------|
| id | integer | Sprint ID |

**Response:**
```json
{
  "sprint": {
    "id": 2,
    "name": "Sprint 1",
    "start_date": "2024-01-01",
    "end_date": "2024-01-14",
    "status": "open",
    "is_product_backlog": false,
    "shared": true,
    "description": "First sprint",
    "pbis": [
      {
        "id": 101,
        "subject": "User login feature",
        "tracker_id": 2,
        "tracker_name": "User Story",
        "status_id": 2,
        "status_name": "In Progress",
        "assigned_to_id": 5,
        "assigned_to_name": "John Smith",
        "story_points": 8.0,
        "position": 1,
        "pending_effort": 5.5,
        "spent_hours": 10.5,
        "is_simple_pbi": false,
        "tasks": [
          {
            "id": 201,
            "subject": "Design login form",
            "status_id": 5,
            "status_name": "Closed",
            "assigned_to_id": 8,
            "assigned_to_name": "Jane Doe",
            "estimated_hours": 4.0,
            "spent_hours": 3.5,
            "pending_effort": 0.0
          }
        ]
      }
    ]
  }
}
```

---

### 3. Get user sprint statistics

```
GET /sprints/:id/user_stats.json?user_id=:user_id
```

**Parameters:**

| Name | Type | Description |
|------|------|-------------|
| id | integer | Sprint ID |
| user_id | integer | User ID |

**Response:**
```json
{
  "user": {
    "id": 5,
    "name": "John Smith",
    "login": "john.smith"
  },
  "sprint": {
    "id": 2,
    "name": "Sprint 1",
    "start_date": "2024-01-01",
    "end_date": "2024-01-14"
  },
  "statistics": {
    "total_tasks": 8,
    "completed_tasks": 5,
    "completion_percentage": 62.5,
    "total_pending_effort": 24.5,
    "total_spent_hours": 18.0,
    "total_planned_effort": 30.0,
    "remaining_effort": 6.5,
    "actual_effort_by_day": [
      { "date": "2024-01-02", "hours": 4.0 },
      { "date": "2024-01-03", "hours": 3.5 }
    ]
  },
  "tasks": [
    {
      "id": 201,
      "subject": "Design login form",
      "status": "Closed",
      "status_id": 5,
      "closed": true,
      "estimated_hours": 4.0,
      "spent_hours": 3.5,
      "pending_effort": 0.0,
      "parent_pbi_id": 101,
      "parent_pbi_subject": "User login feature"
    }
  ]
}
```

---

### 4. Get burndown data for a sprint

```
GET /sprints/:id/burndown_data.json?type=:type
```

**Parameters:**

| Name | Type | Description |
|------|------|-------------|
| id | integer | Sprint ID |
| type | string | `effort` (hours) or `sps` (story points) - default: `effort` |

**Response (type=effort):**
```json
{
  "sprint": {
    "id": 2,
    "name": "Sprint 1",
    "start_date": "2024-01-01",
    "end_date": "2024-01-14"
  },
  "type": "effort",
  "total_estimated_effort": 120.5,
  "burndown_data": [
    {
      "date": "2024-01-01",
      "label": "Mon 1",
      "pending_effort": 120.5,
      "effort_completed_today": 0,
      "ideal_effort": 120.5
    },
    {
      "date": "2024-01-02",
      "label": "Tue 2",
      "pending_effort": 115.0,
      "effort_completed_today": 5.5,
      "ideal_effort": 111.5
    }
  ]
}
```

**Response (type=sps):**
```json
{
  "sprint": {
    "id": 2,
    "name": "Sprint 1",
    "start_date": "2024-01-01",
    "end_date": "2024-01-14"
  },
  "type": "story_points",
  "total_story_points": 85.5,
  "burndown_data": [
    {
      "date": "2024-01-01",
      "label": "Mon 1",
      "pending_story_points": 85.5,
      "completed_story_points_today": 0,
      "total_completed_story_points": 0
    },
    {
      "date": "2024-01-02",
      "label": "Tue 2",
      "pending_story_points": 80.0,
      "completed_story_points_today": 5.5,
      "total_completed_story_points": 5.5
    }
  ]
}
```

---

### 5. Get product backlog

```
GET /product_backlog/:id.json
```

**Parameters:**

| Name | Type | Description |
|------|------|-------------|
| id | integer | Product Backlog ID (sprint ID where is_product_backlog=true) |

**Response:**
```json
{
  "product_backlog": {
    "id": 1,
    "name": "Product Backlog",
    "project_id": 5,
    "project_name": "My Project",
    "description": "Product backlog for My Project",
    "total_story_points": 85.5,
    "total_pbis": 12,
    "closed_pbis": 3,
    "pbis": [
      {
        "id": 101,
        "subject": "User login feature",
        "position": 1,
        "tracker_id": 2,
        "tracker_name": "User Story",
        "status_id": 1,
        "status_name": "New",
        "assigned_to_id": null,
        "assigned_to_name": null,
        "story_points": 8.0,
        "closed": false,
        "created_on": "2024-01-01T10:00:00Z",
        "updated_on": "2024-01-01T10:00:00Z"
      }
    ]
  }
}
```

---

### 6. Get all tasks for a PBI

```
GET /issues/:id/tasks.json
```

**Parameters:**

| Name | Type | Description |
|------|------|-------------|
| id | integer | PBI (User Story) ID |

**Response:**
```json
{
  "pbi": {
    "id": 101,
    "subject": "User login feature",
    "tracker_id": 2,
    "tracker_name": "User Story",
    "status_id": 2,
    "status_name": "In Progress",
    "story_points": 8.0,
    "sprint_id": 5,
    "sprint_name": "Sprint 3",
    "closed": false
  },
  "total_tasks": 4,
  "completed_tasks": 2,
  "total_estimated_hours": 16.0,
  "total_spent_hours": 10.5,
  "total_pending_effort": 5.5,
  "tasks": [
    {
      "id": 201,
      "subject": "Design login form",
      "tracker_id": 3,
      "tracker_name": "Task",
      "status_id": 5,
      "status_name": "Closed",
      "assigned_to_id": 8,
      "assigned_to_name": "Jane Doe",
      "estimated_hours": 4.0,
      "spent_hours": 3.5,
      "pending_effort": 0.0,
      "closed": true,
      "created_on": "2024-01-10T09:00:00Z",
      "updated_on": "2024-01-12T15:30:00Z"
    }
  ]
}
```

### 7. Sprint extras

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/sprints/:id/retrospective.json` | Retrospective fields |
| `POST` | `/sprints/:id/save_retrospective.json` | Save the retrospective |
| `GET` | `/sprints/:id/roadmap.json` | Sprints and versions |
| `GET` | `/sprints/:id/epics.json` | PBIs with task ids |
| `GET` | `/sprints/:id/stats.json` | Sprint statistics: velocity, capacity, cycle time, burndown and burnup, cumulative flow, `throughput_by_day`, `cycle_time_series` with its mean, and `flow_efficiency` |
| `GET` | `/sprints/:id/wbs.json` | WBS tree with rollups |
| `POST` | `/sprints/:id/wbs_reparent.json` | Re-parent a WBS issue |
| `POST` | `/sprints/:id/wbs_create_child.json` | Create a WBS child |
| `DELETE` | `/sprints/:id.json` | Delete an empty sprint |
| `GET` | `/sprints/:id.json` | Sprint detail with PBIs, story points and task hierarchy |
| `GET` | `/sprints/:id/burndown_data.json` | Burndown series |
| `GET` | `/sprints/:id/user_stats.json` | Per-user effort and completion statistics |
| `POST` | `/sprints/:id/spillover.json` | Run spillover for uncompleted items (`moved_count`, `moved_tasks_count`) |
| `POST` | `/sprints/quick_note.json` | Append a note to an issue (`issue_id`, `notes`) |
| `PUT` | `/sprints/:id.json` | Update a sprint (`sprint[name]`, `sprint[status]`, dates) |

### 8. PBI and task operations

| Method | Endpoint | Description |
| --- | --- | --- |
| `POST` | `/scrum/:pbi_id/update_pbi.json` | Update a PBI |
| `POST` | `/scrum/:id/update_task.json` | Update a task |
| `GET` | `/issues/:id/tasks.json` | Task breakdown for a PBI |
| `POST` | `/issues/:id/assigned_to.json` | Set the assignee (`value=user_id`) |
| `POST` | `/issues/:id/pending_effort.json` | Set pending effort in hours (`value=4.5`) |
| `POST` | `/issues/:id/remaining_story_points.json` | Set remaining story points (`value=2`) |
| `POST` | `/issues/:id/story_points.json` | Set story points (`value=5`) |
| `POST` | `/scrum/:sprint_id/create_pbi.json` | Create a PBI directly in a sprint |
| `POST` | `/scrum/:pbi_id/create_task.json` | Create a task under a PBI |
| `GET` | `/scrum/:pbi_id/move/:position.json` | Move a PBI |
| `POST` | `/scrum/:pbi_id/move_to_last_sprint.json` | Move to the last sprint |
| `POST` | `/scrum/:pbi_id/move_to_product_backlog.json` | Move to the backlog |
| `POST` | `/issues/:id/pending_efforts.json` | Bulk pending-effort update |
| `POST` | `/issues/:id/time_entry.json` | Log time |
| `GET` | `/product_backlog/:id.json` | Backlog with its PBIs, positions, story-point totals and per-PBI status |
| `POST` | `/product_backlog/:id/sort.json` | Reorder the backlog (`pbi[]=id&pbi[]=id`); returns an array of dependency warnings |
| `GET` | `/projects/:project_id/scrum/stats.json` | Project statistics |

### 9. Product backlog extras

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/product_backlog/:id/check_dependencies.json` | Invalid dependencies |
| `POST` | `/product_backlog/:id/create_pbi.json` | Add a PBI |
| `GET` | `/product_backlog/:id/burndown.json` | Burndown series |
| `GET` | `/product_backlog/:id/release_plan.json` | Release projection |
| `GET` | `/product_backlog/:id/wbs.json` | WBS tree |
| `POST` | `/product_backlog/:id/wbs_reparent.json` | Re-parent a WBS issue |
| `POST` | `/product_backlog/:id/wbs_create_child.json` | Create a WBS child |

### 10. Agile modules

| Method | Endpoint | Description |
| --- | --- | --- |
| `POST` | `/projects/:project_id/wbs/reparent.json` | Re-parent a WBS issue (`issue_id`, optional `parent_id`) |
| `POST` | `/projects/:project_id/wbs/create_child.json` | Create a child issue (`parent_id`, `subject`) |
| `GET` | `/projects/:project_id/agile_gantt/data.json` | Gantt issues, sprints and EVM |
| `POST` | `/projects/:project_id/agile_gantt/reschedule.json` | Shift an issue (`issue_id`, `shift_days`) or set dates |
| `POST` | `/projects/:project_id/agile_gantt/create_baseline.json` | Snapshot the schedule (`name`) |
| `DELETE` | `/projects/:project_id/agile_gantt/baselines/:baseline_id` | Delete a baseline |
| `POST` | `/projects/:project_id/kanban/move.json` | Move a Kanban card (`issue_id`, `status_id`) |
| `POST` | `/issues/:id/poker_vote.json` | Submit a Planning Poker vote (`story_points`) |
| `POST` | `/issues/:id/poker_reveal.json` | Reveal votes for a PBI |
| `POST` | `/issues/:id/poker_commit.json` | Commit story points (`story_points`) |
| `POST` | `/agile/portfolio/update_status.json` | Move a project between portfolio columns (`project_id`, `status`) |
| `POST` | `/projects/:project_id/agile_gantt/reschedule_preview.json` | Dry-run a shift: returns the dates that would change, writes nothing |
| `POST` | `/projects/:project_id/agile_gantt/undo_reschedule.json` | Restore the dates recorded by the last reschedule of this project by this user |
| `GET` | `/projects/:project_id/kanban_boards.json` | List the project's Kanban boards |
| `GET` | `/projects/:project_id/kanban_boards/:id.json` | One board with its columns, WIP limits and policies |
| `GET` | `/projects/:project_id/kanban_boards/:id/flow.json` | Flow metrics of a board over a date range: throughput, WIP, cycle time with p50/p85 |
| `GET` | `/projects/:project_id/progress.json` | Delivered progress of the project with breakdowns |
| `GET` | `/projects/:project_id/versions/:version_id/burndown.json` | Release burndown of a version: `days`, `remaining` and `ideal` per day, `total` and `closed` (`unit=issues` switches from story points) |
| `GET` | `/projects/:project_id/agile_sprints.json` | List sprints (`name`, `status`, `from`, `to`, `include_shared`, paging) |
| `POST` | `/projects/:project_id/agile_sprints.json` | Create a sprint (`status` 0/1/2, `sharing` 0-4) |
| `GET` | `/projects/:project_id/agile_sprints/:id.json` | Sprint with sums and `include=issues` |
| `PATCH` | `/projects/:project_id/agile_sprints/:id.json` | Update a sprint (204) |
| `DELETE` | `/projects/:project_id/agile_sprints/:id.json` | Delete a sprint and unlink its issues |
| `GET` | `/issues/:issue_id/agile_data.json` | Agile fields of one issue |
| `GET` | `/agile/issues_timeline.json` | Issue history: events or durations; `count_only=1` answers the event counts only, `include[]` trims the sections (`initial`, `events`, `final`, `refs` in events mode; `initial`, `span`, `in_status`, `by_assignee`, `in_status_by_assignee`, `transitions`, `sprint_enters`, `final`, `refs` in durations mode), `limit`/`offset` page over issues with `has_more`/`next_offset`, `fields[agile_sprint_id][values][]` selects every issue ever in those sprints and reports `sprint_member` |
| `GET` | `/sprints/:id/board_check.json` | Version probe for the board poller: newest issue update plus newest journal, and the issue count |
| `GET` | `/sprints/:id/retro_actions.json` | Retrospective action items of a sprint with their open/done stats |
| `POST` | `/sprints/:id/retro_actions.json` | Add a retrospective action item (`description`, `owner_id`, `due_date`) |
| `PATCH` | `/retro_actions/:id.json` | Update a retrospective action item (`done` 0/1, description, owner, due date) |
| `GET` | `/projects/:project_id/agile_dod_items.json` | Definition of Done lines of the project |
| `PUT` | `/projects/:project_id/agile_dod_items.json` | Replace the Definition of Done lines (`labels[]`, `required[]`) |
| `GET` | `/projects/:project_id/agile_methodology.json` | Methodology profile and the artefacts it enables |
| `PUT` | `/projects/:project_id/agile_methodology.json` | Set or clear the methodology profile |
| `GET` | `/issues/:issue_id/pair_sessions.json` | Pairing sessions of an issue |
| `POST` | `/issues/:issue_id/pair_sessions.json` | Start a pairing session (`driver_id`, `navigator_id`, `started_at`) |
| `POST` | `/issues/:issue_id/pair_sessions/:id/stop.json` | Stop a pairing session (`ended_at`) |
| `POST` | `/agile/ci_status.json` | Report a build state (`issue_id`, `state`, `token`, `ref`, `url`) |
| `GET` | `/projects/:project_id/lean.json` | Lean flow metrics of the project: flow efficiency, wait time, WIP age, rework, forecast, value stream |
| `PUT` | `/projects/:project_id/lean.json` | Update the per-project Lean settings (`flow_efficiency_target`, `waste_custom_field_id`) |
| `GET` | `/projects/:project_id/lean/value_stream.json` | Value stream of the project board: stage dwell time and share |
| `GET` | `/projects/:project_id/xp.json` | XP dashboard metrics: pairing, build pass rate, technical work share |
| `GET` | `/projects/:project_id/xp/pairing.json` | Pairing totals per member and per pair over a date range |
| `GET` | `/projects/:project_id/xp/ci_history.json` | Newest build states reported in the project over a date range |
| `GET` | `/issues/:issue_id/ci_statuses.json` | Build state history of an issue (newest first, at most 50) |
| `GET` | `/agile/program.json` | Program board: epics with per-sprint progress |
| `GET` | `/scrum_board_queries.json` | The current user's saved board views |
| `POST` | `/scrum_board_queries.json` | Create a saved view (`name`, `filters`, `color_rules`) |
| `PUT` | `/scrum_board_queries/:id.json` | Replace a saved view's filters or colour rules |
| `DELETE` | `/scrum_board_queries/:id.json` | Delete a saved view |
| `GET` | `/agile.json` | Agile hub: global boards and projects with Agile modules |
| `GET` | `/agile/portfolio.json` | Portfolio grouped by project status |
| `GET` | `/projects/:project_id/agile_gantt.json` | Gantt issues, sprints, EVM and baselines |
| `GET` | `/projects/:project_id/kanban.json` | Kanban columns and their issues |
| `GET` | `/projects/:project_id/sprints.json` | List sprints and product backlogs (`limit` clamped to 1–100, default 25; `offset` clamped to ≥ 0; returns `total_count`) |
| `GET` | `/projects/:project_id/wbs.json` | Project work-breakdown tree |
| `POST` | `/projects/:project_id/sprints.json` | Create a sprint (`sprint[name]`, `sprint[sprint_start_date]`, `sprint[sprint_end_date]`) |
| `POST` | `/projects/:project_id/sprints/change_issue_status.json` | Move an issue to a new status (`task=task_123&status=2` or `issue_id=123&status=2`) |

Saved views are personal: every request is scoped to the signed-in user, and an id
belonging to someone else answers `404`, not `403`, so the existence of another
user's view is not disclosed. The global board reads the same records to restore
filters, swimlane and colour rules.

---

## Error Responses

**404 Not Found:**
```json
{
  "error": "Not found"
}
```

**403 Forbidden:**
```json
{
  "error": "User is not a member of this project"
}
```

**400 Bad Request:**
```json
{
  "error": "Issue #123 is not a PBI"
}
```

---

## Example cURL Commands

```bash
# List all sprints
curl -H "X-Redmine-API-Key: your_key" \
  "https://redmine.com/projects/myproject/sprints.json"

# Get sprint details
curl -H "X-Redmine-API-Key: your_key" \
  "https://redmine.com/sprints/2.json"

# Get user stats
curl -H "X-Redmine-API-Key: your_key" \
  "https://redmine.com/sprints/2/user_stats.json?user_id=5"

# Get burndown data
curl -H "X-Redmine-API-Key: your_key" \
  "https://redmine.com/sprints/2/burndown_data.json?type=effort"

# Get product backlog
curl -H "X-Redmine-API-Key: your_key" \
  "https://redmine.com/product_backlog/1.json"

# Get tasks for a PBI
curl -H "X-Redmine-API-Key: your_key" \
  "https://redmine.com/issues/101/tasks.json"
```
