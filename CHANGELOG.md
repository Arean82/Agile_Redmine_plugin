# Changelog

All notable changes to this plugin are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and the project adheres to [Semantic Versioning](https://semver.org/).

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
- Plugin patches are applied through `Scrum::Patches.apply!`, guarded per class so
  it is safe to re-run on every code reload.

### Added
- Board and product backlog are paginated instead of loading every PBI at once.
- Sprint board and product backlog export CSV and PDF. The PDF is built on
  Redmine's `ITCPDF` (`Redmine::Export::PDF`), the same class core uses, so no
  gem is added; both formats honour `issues_export_limit`.
- Cards are keyboard operable: `←` / `→` move a focused card to the adjacent
  workflow-permitted status, columns and cards carry ARIA roles and labels, and
  moves are announced through a live region.
- The webhook connects to the address it validated, closing the DNS-rebinding
  window.
- `sprints#epics` preloads child tasks instead of querying per PBI.
- `redmine:plugins:scrum:monthly_report` rake task: the monthly report mailer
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

### Fixed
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
- `fr` was missing four keys and `zh` fourteen; all four locales now define the
  same 279 keys.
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
- Licence contradiction: headers and an orphan view claimed CC BY-ND while
  `license.txt` said MIT. Everything is MIT now, with upstream attribution kept.
- GitHub Actions wrote its database configuration by patching Redmine's MySQL
  `database.yml.example`, which left `encoding: utf8mb4` in the file and aborted
  `db:migrate` on PostgreSQL. The workflow now writes a self-contained
  PostgreSQL configuration, and the service health check names the database user.

### Security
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
