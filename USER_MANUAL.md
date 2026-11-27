# Redmine Scrum Plugin — User Manual

## 1. Sprint Board & Planning
- **Board Toolbar:**
  - **Live Search:** Type to filter cards across all columns in real time.
  - **Assignee / My Tasks:** Filter by any team member or click **My Tasks** (`o` shortcut).
  - **Due Date Filter:** Filter by **Overdue**, **Today**, or **This Week**.
  - **Swimlanes:** Group rows by **PBI**, **Assignee**, **Tracker**, or **Priority**.
  - **Card Colors:** Switch between **By Tracker**, **By Priority**, or **By Project**.
  - **Compact Cards:** Toggle compact mode (`s` = compact, `n` = normal).
  - **Collapsible Columns:** Click any status header to collapse/expand that column.
- **Drag & Drop:**
  - Dragging a task highlights workflow-allowed columns in **green** and blocked columns with **red stripes**.
- **Keyboard Shortcuts:**
  - `o` — Toggle **My Tasks**
  - `e` — Reset filters (show everyone)
  - `s` — Compact card view
  - `n` — Normal card view

## 2. Global Cross-Project Board
- Visit `/scrum/board` to view all active sprints across every project you have access to.
- Use **Save View Preset** and **Load Saved View** to persist your preferred filter state.

## 3. Sprint Spillover (Manual & Automated)
- Configure in **Administration → Plugins → Scrum → Configure → General & Spillover**:
  - **Manual:** Click **⤹ Spillover Incomplete Issues** on the board toolbar.
  - **Automatic:** Closing a sprint automatically moves incomplete PBIs/tasks to the next sprint or backlog.

## 4. Charts & Analytics (`/sprints/:id/stats`)
- **Sprint Burndown** (Hours & Story Points)
- **Sprint Burnup** (Completed vs. Total Scope SPs)
- **Cumulative Flow Diagram (CFD)** (Issue distribution by status)
- **Velocity** (Completed SPs across the last 6 sprints)
- **Lead Time & Cycle Time** (Average days from creation to close)
