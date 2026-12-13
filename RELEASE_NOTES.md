
### Changed
- **REST API completed**: 58 documented operations, every one accepting `X-Redmine-API-Key`. The WBS, Gantt, Kanban, Portfolio and Agile-hub controllers are API-capable, Poker is exposed, and new endpoints cover retrospectives, roadmap, epics, sprint statistics, PBI/task updates, backlog moves, bulk pending effort, time entries and release planning. `test/unit/openapi_test.rb` now fails if a documented operation does not accept an API key.
- **No third-party libraries**: the vendored chart bundles were replaced by plugin-owned SVG charts (`assets/javascripts/charts.js`); burndown, pie and bar charts render from that code, so the plugin bundles no third-party code.
- **Licence**: the plugin is licensed under the **GNU General Public License v2 or later**, matching Redmine. The text lives in `license.txt`; the README badge, the manual and the OpenAPI metadata agree with it.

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

### Tests
- `test/functional/api_agile_endpoints_test.rb` exercises the Kanban, WBS, Gantt, Agile-hub and Poker endpoints with a real API token.
- `test/unit/openapi_test.rb` asserts every documented operation accepts an API key (route + `accept_api_auth`).
- `test/javascript/charts.test.js` covers the plugin-owned chart code (line, gaps, pie, bar, empty data).
- `redmine:plugins:scrum:lint` now syntax-checks `.rake` files and parses `openapi/scrum.yml` as well as the locales.

### Fixed
- **Planning Poker authorization**: `poker_vote`, `poker_reveal` and `poker_commit` now resolve the issue through the project and check visibility; `poker_commit` also requires the issue to be editable and every poker action rejects non-PBI issues. Previously the actions had no project context and were denied to every user.
- **Cross-project issue writes**: board status changes and WBS re-parent/create-child actions are now scoped to the project's visible issues, so an issue from another project cannot be moved or re-parented.
- **Portfolio drag and drop**: the status endpoint accepts the project identifier used by the page links, so moving a project card works.
- **Kanban test**: the page test asserted on text the template never rendered.
- **Blocker email visibility**: escalation emails are sent only to project members who can see the blocked issue, so private issues are not disclosed.
- **Duplicate board controls**: the sprint board rendered two `scrum-swimlane-select` elements and two change handlers; one select and one handler remain.

### Changed
- **Agile Gantt is its own module** (`agile_gantt`), no longer sharing Redmine's core `gantt` module. A migration enables *Agile Gantt* for projects that already had Gantt enabled; new projects enable it explicitly.
- **WIP limits are configurable per status** in the plugin settings, falling back to the global limit when a status is blank.
- **Blocker escalation is wired**: `blocker_escalated?` is now used by `Scrum::BlockerEscalator`, which posts a webhook and optionally emails project members once per issue per day (`blocker_escalation_days`, `blocker_escalation_email`).
- **Gantt baselines are readable**: selecting a baseline overlays its dates, and baselines can be deleted.
- **WBS re-parenting has a UI**: drag a row onto another row, or onto the top-level strip.
- **Capacity table on the product backlog**, with a per-member breakdown.
- **Dependency matrix** added next to the dependency list.
- WBS rollup logic moved to the shared `Scrum::WbsRollup`; completion is weighted by estimate.

