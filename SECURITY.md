# Security Policy

## Supported Versions

| Version | Supported          |
| ------- | ------------------ |
| 1.3.x   | :white_check_mark: |
| < 1.3   | :x:                |

Only the latest release line receives security fixes. Older releases are
superseded; upgrade before reporting.

## Reporting a Vulnerability

**Do not open a public issue, pull request or discussion for a security
problem.**

Report privately through either channel:

- GitHub private advisory — <https://github.com/Arean82/Agile_Redmine_plugin/security/advisories/new>
- Email — [arean@synorastudio.in](mailto:arean@synorastudio.in)

Please include:

- The affected version (from `init.rb` or **Administration → Plugins**).
- Redmine, Ruby and Rails versions.
- A description of the issue and its impact.
- Reproduction steps or a proof of concept, if you have one.
- Any suggested remediation.

### What to expect

| Stage | Target |
| --- | --- |
| Acknowledgement of the report | 3 business days |
| Initial assessment and severity | 10 business days |
| Fix or mitigation plan | 30 days for high and critical issues |
| Public disclosure | Coordinated with you after a fix is released |

You will be credited in the release notes unless you ask to remain anonymous.

## Security Model

The plugin does not introduce its own authentication. It runs inside Redmine and
inherits Redmine's session, API-key and permission machinery. Understand the
following before deploying it.

### Authorization

Every controller action is bound to a Redmine permission declared in `init.rb`,
except the global Agile hub (`/agile`), which requires a signed-in user and only
lists boards the user is allowed to open:

| Permission | Scope | Grants |
| --- | --- | --- |
| `manage_sprints` | project | Create, edit, delete sprints, edit effort, run spillover |
| `view_sprint_board` | project | Sprint board, retrospective, roadmap, epics, PBI task list |
| `edit_sprint_board` | project | Move cards, story points, pending effort, assignee, create and edit PBIs and tasks, quick notes |
| `sort_sprint_board` | project | Reorder cards on the board |
| `view_sprint_burndown` | project | Sprint burndown page and JSON series |
| `view_sprint_stats` | project | Sprint statistics page and per-member statistics |
| `view_sprint_stats_by_member` | project | Per-member breakdown inside statistics |
| `view_product_backlog` | project | Product backlog, dependency check |
| `edit_product_backlog` | project | Create and edit PBIs from the backlog |
| `sort_product_backlog` | project | Reorder the product backlog, move PBIs |
| `view_product_backlog_burndown` | project | Product burndown |
| `view_release_plan` | project | Release plan |
| `view_scrum_stats` | global | Cross-project statistics |
| `view_pending_effort` | project | See pending effort |
| `edit_pending_effort` | project | Change pending effort, story points |
| `view_remaining_story_points` | project | See remaining story points |
| `edit_remaining_story_points` | project | Change remaining story points |
| `view_wbs` / `edit_wbs` | project | See the WBS tree; create children and re-parent issues |
| `view_agile_gantt` / `edit_agile_gantt` | project | See the Agile Gantt; reschedule issues and manage baselines |
| `view_kanban` / `edit_kanban` | project | See the Kanban board; move cards |

The `scrum` project module must be enabled on a project as well; disabling it
removes access regardless of role permissions.

### API authentication

The REST endpoints accept a Redmine API key (`X-Redmine-API-Key` header or
`key=` parameter) or HTTP Basic authentication, and require
**Administration → Settings → API → Enable REST web service**. Requests are
authorized against the same permissions as the HTML interface; an API key
carries the permissions of its owning user only. Planning Poker actions resolve
the issue through `find_issue`, reject non-PBI trackers, and `poker_commit`
requires the issue to be editable. Board and WBS writes re-check the issue's own
project, so a member of one project cannot mutate an issue from another.

### Webhook egress

When `webhook_url` is configured, closing a sprint POSTs JSON to that URL. The
same transport is used for blocker-escalation alerts, which fire at most once per
issue per day and are gated by `blocker_escalation_days`. Escalation emails are
restricted to project members who can see the issue, so a private issue is never
mailed to a member without visibility. The
delivery runs on a detached worker, so the sprint close is not held for the
connect and read timeouts. The client:

- Requires an `http` or `https` URL.
- Resolves the host before connecting and refuses the request if any resolved
  address is loopback, link-local, private, carrier-grade NAT, multicast or
  reserved, for IPv4 and IPv6. A hostname pointing at an internal address is
  rejected, not only a literal private IP.
- Applies connect and read timeouts of 3s and 5s on the worker.
- Logs failures instead of raising into the request cycle.
- Signs the body when **Webhook signing secret** is set: the request carries
  `X-Scrum-Signature: sha256=<HMAC-SHA256 of the exact body>`, so a receiver can
  prove the payload came from this installation. The secret is stored in the
  plugin settings and is visible to plugin administrators.

The address that passes the check is the address the connection is opened to,
so a DNS answer that changes after validation cannot redirect the request.

Treat the webhook URL as a secret: it can contain a Slack or Teams token, and it
is visible to anyone with plugin-administration rights.

### Report delivery

Scheduled reports are managed by administrators only. Two rules keep project
data inside the project:

- A **selected user** receives a report only for projects they are a member of.
  Users chosen for a project-scoped schedule who are not members are dropped at
  delivery time, and the schedules page states how many were skipped.
- A schedule can only target a project that has the **Scrum module enabled**;
  any other project is rejected by validation.

A user's own opt-out, made from **My account → Scrum reports**, removes them from
every audience, including typed email addresses, so an administrator cannot
override it.

### Time entries

Effort logged from the board is recorded against the signed-in user unless the
user holds the `edit_time_entries` permission for other users' entries; the
user id submitted by the browser is not trusted.

## Newer surfaces (1.3.1)

| Surface | Authentication and authorisation |
| --- | --- |
| `GET /projects/:id/lean(.json)`, `GET /projects/:id/lean/value_stream(.json)` | `view_kanban` permission and a Lean practice enabled by the methodology profile; the board is looked up through `project.scrum_boards` |
| `PUT /projects/:id/lean(.json)` | `manage_agile_methodology` permission; the target is validated to 1-100 |
| Board column `stage_type` (`create_column`, `update_column`) | `edit_kanban`; the value is restricted to `working` or `waiting` |
| Practice gate (`Scrum::PracticeGate`) | a practice the profile does not enable answers 403 to the page and to the JSON API, on top of the permission check |

## Newer surfaces (1.3.2)

| Surface | Authentication and authorisation |
| --- | --- |
| `GET /projects/:id/xp(.json)`, `GET /projects/:id/xp/pairing(.json)` | `view_sprint_board` and the `pairing` practice enabled by the methodology profile |
| `GET /projects/:id/xp/ci_history(.json)` | `view_sprint_board` and the `ci_status` practice |
| `GET /issues/:id/ci_statuses(.json)` | `view_sprint_board`, the issue loaded through `Issue.visible`, and the `ci_status` practice |
| Pairing start/stop (`/issues/:id/pair_sessions`) | `log_pair_session` and the `pairing` practice; driver and navigator must differ, only one active session per issue, `ended_at` must be after `started_at` |
| Inbound build report (`POST /agile/ci_status.json`) | `ci_token` compared in constant time, and the issue's project must enable the `ci_status` practice, otherwise 403 |
| `GET /agile/manual` | Signed-in user only; it serves the plugin's own `USER_MANUAL.md` from the plugin directory, with no user input in the path |

## Newer surfaces (1.4.0)

| Surface | Authentication and authorisation |
| --- | --- |
| WIP `block` policy (`change_issue_status`, `POST /projects/:id/kanban/move.json`) | no new permission; an exceeded limit now refuses the move instead of warning, counted per sprint (sprint board) or per project (Kanban), expedite items excluded |
| Sprint scope lock (`Issue` validation, `sprint_id`) | a locked sprint that has started refuses a sprint change from a user without `manage_sprints`; spillover bypasses through a thread-local while it runs |
| Delivered progress (`GET /projects/:id/progress`) | `view_sprint_board`; reads the project's visible issues only |
| `agile_sprints` API (`/projects/:id/agile_sprints…`) | reads under `view_sprint_board`, writes under `manage_sprints`; delete unlinks the issues before removing the sprint |
| `agile_data` (`GET /issues/:id/agile_data`) and nested `agile_data_attributes` | issue through `Issue.visible`; the nested attribute delegates to `sprint_id`, so the project and practice validations still apply |
| `issues_timeline` (`GET /agile/issues_timeline`) | login or API key required; every issue is loaded through `Issue.visible`, at most 100 ids per call |
| Sprint review (`GET /sprints/:id/review`) | `view_sprint_board` plus the `sprints` practice; reads the sprint's own issues, actions and build states only |
| Definition of Ready (`/projects/:id/agile_dor_items`, `/issues/:id/dor_checks`) | items under `manage_dod_items`; ticks need `edit_issues` on the issue's project, and only items of the issue's own project can be ticked |
| Retrospective action items (`/sprints/:id/retro_actions`, `/retro_actions/:id`) | reads under `view_sprint_board`, writes under `edit_sprint_board`; scoped through the sprint's project, so an action of another project answers 404 |
| CI gate on close (`Issue` validation) | no new permission; refuses closing a PBI while the newest `AgileCiStatus` of that issue is not `passed`, only when the setting is on and the project runs the `ci_status` practice |
| Board version probe `GET /sprints/:id/board_check.json` | `view_sprint_board` plus the `sprints` practice; returns only a version string and an issue count |
| Sprint deadline job (`Scrum::SprintDeadline`, rake `sprint_deadlines`) | runs in the background job, mails the project members' addresses only, and closes a sprint through the same spillover path a manual close uses |
| Release burndown (`GET /projects/:id/versions/:version_id/burndown`) | `view_release_plan`; the version must belong to the project (a foreign version answers 404) and only issues visible to the user are counted |
| Sprint goal in `agile_sprints` (`goal`, `sprint_goal`) | read under `view_sprint_board`, written under `edit_sprint_board`, like the rest of the sprint record |
| Sprint close rule (`Sprint` validation) | no new permission; a sprint with open issues is refused on the transition to closed, so the close cannot strand work in a finished sprint |
| Next-sprint cadence (`auto_create_next_sprint`) | no new permission; the successor is created in the project of the sprint that closed, at most one open sprint at a time |
| Issue agile history (`GET /issues/:issue_id/history(.csv)`) | the issue is loaded through `Issue.visible`, then `view_sprint_board` on its project; read-only, the journals are never rewritten |
| Board card selection and context menu | cards carry `ids[]` checkboxes for Redmine's own issue context menu, which applies the user's usual permissions to every action; nothing new is writable |
| Delivered progress column (`ProjectQuery` `agile_progress`) | no new permission; the column is printed only for projects that run the agile module and counts only issues visible to the current user |
| Timeline options (`count_only`, `include[]`, `sprint_member`) | same `view_sprint_board` scope as the endpoint; `include[]` only trims the answer, and the event cap refuses oversized requests with 422 |
| MCP endpoint (`POST /agile_mcp`) | off unless `mcp_enabled`; the generated `mcp_token` is compared in constant time from an `Authorization: Bearer` header and a blank token refuses every call; read-only tools only, each scoped through `Project.visible`; a browser GET answers 405 |
| Saved chart views (`/agile_chart_queries`) | login required; every row is read and written through `user_id = User.current.id`, so a foreign id answers 404; the project id is accepted only when the project is visible |

## Hardening Checklist

- Keep Redmine and Ruby patched; the plugin follows Redmine's supported matrix.
- Restrict `manage_sprints` and plugin configuration to a small administrator
  group — these controls define which trackers and statuses the board exposes.
- Serve Redmine over HTTPS. API keys and Basic credentials travel in headers.
- Leave `Enable REST web service` off if you do not use the API.
- Review the webhook URL whenever an administrator changes.
- Run the bundled test suites after upgrading (see the README).

## Newer surfaces (1.3.0)

| Surface | Authentication and authorisation |
| --- | --- |
| `GET /projects/:id/kanban_boards(.json)`, `GET .../:id(.json)` | `view_kanban` permission; the board is looked up through `project.scrum_boards`, so a board of another project is a 404 |
| Board and column writes (`create`, `update`, `destroy`, `create_column`, `update_column`, `destroy_column`) | `edit_kanban` permission, member-level |
| `/scrum_board_queries` (index, create, update, destroy) | Login required; every row is read and written through `where(user_id: User.current.id)`, so a foreign id answers 404 on read, update and delete |
| `/agile/program` | Login required; sprints, projects and epics are all filtered through `Project.visible` and the user's `view_sprint_board` |
| Gantt `reschedule_preview` / `undo_reschedule` | `edit_agile_gantt`; undo only reverts dates recorded for this project and this user |
| Colour rules stored with a saved view | Whitelisted fields only (`class_of_service`, `priority_id`, `tracker_id`, `assignee`) and `#rgb` / `#rrggbb` colours; anything else is dropped before it is stored |
