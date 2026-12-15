// Redmine Scrum plugin client behaviour.
// All board, board-header, global-board, calendar, settings and context-menu
// behaviour lives here so that views stay free of inline <script> blocks.

function scrumTouchHandler(event) {
  var touch = event.changedTouches[0];
  var simulatedEvent = document.createEvent("MouseEvent");
  simulatedEvent.initMouseEvent({
    touchstart: "mousedown",
    touchmove: "mousemove",
    touchend: "mouseup"
  }[event.type], true, true, window, 1,
    touch.screenX, touch.screenY,
    touch.clientX, touch.clientY, false,
    false, false, false, 0, null);
  touch.target.dispatchEvent(simulatedEvent);
  if (!event) {
    event = window.event;
  }
  var sender = event.srcElement || event.target;
  if (sender &&
    sender.nodeName.toLowerCase() != "a" &&
    sender.nodeName.toLowerCase() != "input") {
    event.preventDefault();
  }
}

function draggableOnTouchScreen(element_id) {
  var element = document.getElementById(element_id);
  if (element) {
    element.addEventListener("touchstart", scrumTouchHandler, true);
    element.addEventListener("touchmove", scrumTouchHandler, true);
    element.addEventListener("touchend", scrumTouchHandler, true);
    element.addEventListener("touchcancel", scrumTouchHandler, true);
  }
}


// ---------------------------------------------------------------- helpers
// Kept outside the DOM IIFE so they can be unit-tested with `node --test`.

// Status ids a card may legally move to, from the data attribute rendered by
// the server. Returns null when the card carries no restriction.
function scrumAllowedStatusIds(card) {
  var raw = card && card.getAttribute ? card.getAttribute('data-allowed-status-ids') : null;
  if (!raw) { return null; }
  try {
    return JSON.parse(raw);
  } catch (error) {
    return null;
  }
}

function scrumStatusIdOfCell(cell) {
  var parts = ((cell && cell.id) || '').split('_status_');
  if (parts.length < 2) { return null; }
  var id = parseInt(parts[parts.length - 1], 10);
  return isNaN(id) ? null : id;
}

function scrumIsDropAllowed(card, cell) {
  var allowed = scrumAllowedStatusIds(card);
  if (allowed === null) { return true; }
  var statusId = scrumStatusIdOfCell(cell);
  return statusId !== null && allowed.indexOf(statusId) !== -1;
}

function scrumClassifyDropTargets(allowedIds, cells) {
  return Array.prototype.map.call(cells, function (cell) {
    var statusId = scrumStatusIdOfCell(cell);
    var allowed = allowedIds === null || (statusId !== null && allowedIds.indexOf(statusId) !== -1);
    return allowed ? 'scrum-drop-allowed' : 'scrum-drop-blocked';
  });
}

// Next or previous status a card may move to, for keyboard users. Returns null
// when the card cannot move that way.
function scrumAdjacentStatusId(allowedIds, currentId, direction) {
  if (!allowedIds || !allowedIds.length) { return null; }
  var index = allowedIds.indexOf(currentId);
  if (index === -1) {
    return direction > 0 ? allowedIds[0] : allowedIds[allowedIds.length - 1];
  }
  var next = index + (direction > 0 ? 1 : -1);
  return allowedIds[next] === undefined ? null : allowedIds[next];
}

function scrumWipBadgeText(count, limit) {
  return count > limit ? count + ' (Max ' + limit + '!)' : String(count);
}

function scrumWipExceeded(count, limit) {
  return count > limit;
}
// Pure: first matching colour rule for a card, or null. Colour rules are an
// ordered list so the first match wins, which is what the editor shows.
function scrumColorFor(rules, attributes) {
  if (!Array.isArray(rules) || !attributes) { return null; }
  for (var i = 0; i < rules.length; i++) {
    var rule = rules[i];
    if (!rule || !rule.field || rule.value === undefined || rule.value === null) { continue; }
    var actual = attributes[rule.field];
    if (actual === undefined || actual === null) { continue; }
    if (String(actual) === String(rule.value)) { return rule.color || null; }
  }
  return null;
}

// Expedite items skip WIP limits by policy, on every board.
function scrumCountsTowardsWip(classOfService) {
  return classOfService !== 'expedite';
}

// Global board swimlanes: the lane a card belongs to for a dimension
// (assignee, priority, ...). Empty when the card does not carry the attribute.
function scrumGlobalLaneKey(card, dimension) {
  if (!card || !dimension) { return ''; }
  var raw = card.getAttribute ? card.getAttribute('data-lane-' + dimension) : null;
  return raw ? String(raw) : '';
}

// Group cards into lanes, keeping first-seen order so a re-render does not
// shuffle the board. With no dimension every card lands in one lane.
function scrumGlobalLaneGroups(cards, dimension) {
  var order = [];
  var groups = {};
  Array.prototype.forEach.call(cards, function (card, index) {
    var key = scrumGlobalLaneKey(card, dimension);
    if (!Object.prototype.hasOwnProperty.call(groups, key)) {
      groups[key] = [];
      order.push(key);
    }
    groups[key].push(index);
  });
  return order.map(function (key) {
    return { key: key, indexes: groups[key] };
  });
}

// Pure: given the fieldsets of the settings form and a tab group, return the
// indexes that belong to that tab. Nested fieldsets follow their parent, so
// they are never returned; an unknown group shows nothing.
function scrumVisibleFieldsetIndexes(fieldsets, group) {
  var visible = [];
  fieldsets.forEach(function (fieldset, index) {
    if (fieldset.nested) { return; }
    if (fieldset.tab === group) { visible.push(index); }
  });
  return visible;
}


// The Definition of Done tick boxes that are currently ticked, as issue item ids.
function scrumDodCheckedIds(checkboxes) {
  var ids = [];
  Array.prototype.forEach.call(checkboxes || [], function (box) {
    if (box.checked) {
      var id = parseInt(box.value, 10);
      if (!isNaN(id)) { ids.push(id); }
    }
  });
  return ids;
}

(function () {
  'use strict';

  var WIP_LIMIT = 6;

  // Strings come from data attributes rendered by the views so the board speaks
  // the user's language; the literals here are only a fallback.
  function scrumText(name, fallback) {
    var host = document.querySelector('[data-scrum-text-' + name + ']');
    return host ? host.getAttribute('data-scrum-text-' + name) : fallback;
  }

  function board() {
    return document.querySelector('table.sprint-board');
  }

  function boardHeader() {
    return document.querySelector('.scrum-board-header');
  }

  function currentUserId() {
    var header = boardHeader();
    return header ? header.getAttribute('data-current-user-id') : null;
  }

  function sprintCards() {
    return document.querySelectorAll('table.sprint-task, table.sprint-pbi');
  }

  // ---------------------------------------------------------------- filters

  function liveSearch() {
    var field = document.getElementById('scrum-live-search');
    if (!field) { return; }
    var query = field.value.toLowerCase();
    document.querySelectorAll('.post-it').forEach(function (card) {
      card.style.display = (query === '' || card.textContent.toLowerCase().indexOf(query) !== -1) ? '' : 'none';
    });
  }

  function filterByAssignee(userId) {
    sprintCards().forEach(function (card) {
      if (!userId) {
        card.style.display = '';
        return;
      }
      card.style.display = card.querySelector('a[href*="/users/' + userId + '"]') ? '' : 'none';
    });
  }

  var myIssuesActive = false;

  function toggleMyIssues() {
    var userId = currentUserId();
    myIssuesActive = !myIssuesActive;
    var button = document.getElementById('scrum-my-issues-btn');
    if (button) { button.classList.toggle('active', myIssuesActive); }
    filterByAssignee(myIssuesActive ? userId : '');
    var assignee = document.getElementById('scrum-assignee-filter');
    if (assignee) { assignee.value = myIssuesActive ? userId : ''; }
  }

  function resetFilters() {
    var search = document.getElementById('scrum-live-search');
    var assignee = document.getElementById('scrum-assignee-filter');
    var dueDate = document.getElementById('scrum-duedate-filter');
    var button = document.getElementById('scrum-my-issues-btn');
    if (search) { search.value = ''; }
    if (assignee) { assignee.value = ''; }
    if (dueDate) { dueDate.value = ''; }
    if (button) { button.classList.remove('active'); }
    myIssuesActive = false;
    document.querySelectorAll('.post-it').forEach(function (card) { card.style.display = ''; });
  }

  function changeSwimlane(mode) {
    var tbody = document.getElementById('sprint_board');
    if (!tbody) { return; }
    var rows = Array.prototype.slice.call(tbody.querySelectorAll('tr.sprint-board'));
    rows.forEach(function (row, index) {
      if (!row.hasAttribute('data-orig-idx')) { row.setAttribute('data-orig-idx', index); }
    });
    rows.sort(function (a, b) {
      var expediteA = a.getAttribute('data-class-of-service') === 'expedite' ? 0 : 1;
      var expediteB = b.getAttribute('data-class-of-service') === 'expedite' ? 0 : 1;
      if (expediteA !== expediteB) { return expediteA - expediteB; }
      if (mode === 'pbi') {
        return parseInt(a.getAttribute('data-orig-idx'), 10) - parseInt(b.getAttribute('data-orig-idx'), 10);
      }
      var keyA = '';
      var keyB = '';
      if (mode === 'assignee') {
        var userA = a.querySelector('a.user');
        var userB = b.querySelector('a.user');
        keyA = userA ? userA.textContent.trim().toLowerCase() : 'zzz';
        keyB = userB ? userB.textContent.trim().toLowerCase() : 'zzz';
      } else if (mode === 'priority') {
        var prioA = a.querySelector('[data-priority-id]');
        var prioB = b.querySelector('[data-priority-id]');
        keyA = prioA ? (9 - parseInt(prioA.getAttribute('data-priority-id'), 10)).toString() : '9';
        keyB = prioB ? (9 - parseInt(prioB.getAttribute('data-priority-id'), 10)).toString() : '9';
      } else if (mode === 'tracker') {
        var cardA = a.querySelector('.post-it');
        var cardB = b.querySelector('.post-it');
        keyA = cardA ? cardA.className : '';
        keyB = cardB ? cardB.className : '';
      } else if (mode === 'category') {
        var catA = a.querySelector('[data-category-name]');
        var catB = b.querySelector('[data-category-name]');
        keyA = catA ? (catA.getAttribute('data-category-name') || '').toLowerCase() : 'zzz';
        keyB = catB ? (catB.getAttribute('data-category-name') || '').toLowerCase() : 'zzz';
      }
      return keyA.localeCompare(keyB);
    });
    rows.forEach(function (row) { tbody.appendChild(row); });
  }

  function changeColorMode(mode) {
    sprintCards().forEach(function (card) {
      card.classList.remove(
        'scrum-color-priority-1', 'scrum-color-priority-2', 'scrum-color-priority-3',
        'scrum-color-priority-4', 'scrum-color-priority-5',
        'scrum-color-project-0', 'scrum-color-project-1', 'scrum-color-project-2',
        'scrum-color-project-3', 'scrum-color-project-4');
      if (mode === 'priority') {
        card.classList.add('scrum-color-priority-' + (card.getAttribute('data-priority-id') || '2'));
      } else if (mode === 'project') {
        var project = parseInt(card.getAttribute('data-project-id') || '0', 10) % 5;
        card.classList.add('scrum-color-project-' + project);
      }
    });
  }

  function toggleColumn(colIndex) {
    var table = board();
    if (!table) { return; }
    table.querySelectorAll('tr.sprint-board').forEach(function (row) {
      var cell = row.children[colIndex - 1];
      if (cell) { cell.classList.toggle('scrum-col-collapsed'); }
    });
  }

  function toggleCompact() {
    var table = board();
    var button = document.getElementById('scrum-compact-btn');
    if (!table) { return; }
    table.classList.toggle('scrum-compact-mode');
    if (button) { button.classList.toggle('active', table.classList.contains('scrum-compact-mode')); }
  }

  function filterByDueDate(mode) {
    var today = new Date().toISOString().slice(0, 10);
    var weekEnd = new Date(Date.now() + 7 * 86400000).toISOString().slice(0, 10);
    sprintCards().forEach(function (card) {
      if (!mode) { card.style.display = ''; return; }
      var due = card.getAttribute('data-due-date') || '';
      if (!due) { card.style.display = 'none'; return; }
      if (mode === 'overdue') { card.style.display = (due < today) ? '' : 'none'; }
      else if (mode === 'today') { card.style.display = (due === today) ? '' : 'none'; }
      else if (mode === 'week') { card.style.display = (due >= today && due <= weekEnd) ? '' : 'none'; }
    });
  }

  // ------------------------------------------------------- workflow drag/drop

  function isDropAllowed(card, cell) {
    return scrumIsDropAllowed(card, cell);
  }

  function highlightDropTargets(card) {
    var row = card.closest && card.closest('tr.sprint-board');
    if (!row) { return; }
    var allowed = scrumAllowedStatusIds(card);
    var cells = row.querySelectorAll("td[id*='_status_']");
    var classes = scrumClassifyDropTargets(allowed, cells);
    Array.prototype.forEach.call(cells, function (cell, index) {
      cell.classList.add(classes[index]);
    });
  }

  function clearDropTargets() {
    document.querySelectorAll('td.scrum-drop-allowed, td.scrum-drop-blocked').forEach(function (cell) {
      cell.classList.remove('scrum-drop-allowed', 'scrum-drop-blocked');
    });
  }

  // Used by the droppable definitions in the board partials.
  if (typeof window !== 'undefined') {
    window.scrumDropAccepts = function (draggable, cell) {
      return isDropAllowed((draggable && draggable[0]) || draggable, cell);
    };
    window.scrumHighlightDropTargets = highlightDropTargets;
    window.scrumClearDropTargets = clearDropTargets;
  }

  // ------------------------------------------------------------- WIP counter

  function countsTowardsWip(element) {
    return scrumCountsTowardsWip(element.getAttribute('data-class-of-service'));
  }

  function annotateWipLimits() {
    var defaultLimit = parseInt((boardHeader() || document.body).getAttribute('data-wip-limit'), 10) || WIP_LIMIT;
    document.querySelectorAll('thead.sprint-board th[data-scrum-column-index]').forEach(function (header) {
      if (header.querySelector('.scrum-wip-indicator')) { return; }
      var columnIndex = parseInt(header.getAttribute('data-scrum-column-index'), 10);
      if (!columnIndex) { return; }
      var limit = parseInt(header.getAttribute('data-wip-limit'), 10) || defaultLimit;
      var cards = Array.prototype.filter.call(
        document.querySelectorAll('tbody#sprint_board td:nth-child(' + columnIndex + ') table.sprint-task'),
        countsTowardsWip);
      var badge = document.createElement('span');
      badge.className = 'scrum-wip-indicator' + (scrumWipExceeded(cards.length, limit) ? ' scrum-wip-exceeded' : '');
      badge.textContent = scrumWipBadgeText(cards.length, limit);
      header.appendChild(badge);
    });
  }

  // ---------------------------------------------------------- global board

  function filterGlobalBoard() {
    var search = document.getElementById('global-scrum-search');
    var project = document.getElementById('global-project-filter');
    if (!search || !project) { return; }
    var query = search.value.toLowerCase();
    var projectId = project.value;
    document.querySelectorAll('.global-sprint-group').forEach(function (group) {
      var matchProject = !projectId || group.getAttribute('data-project-id') === projectId;
      group.style.display = matchProject ? '' : 'none';
      if (!matchProject) { return; }
      group.querySelectorAll('.global-board-card').forEach(function (card) {
        card.style.display = (!query || card.textContent.toLowerCase().indexOf(query) !== -1) ? '' : 'none';
      });
    });
  }

  function globalColumns() {
    return document.querySelectorAll('.global-board-column');
  }

  function swimlaneDimension() {
    var select = document.getElementById('global-swimlane-select');
    return select ? select.value : '';
  }

  function refreshGlobalWip(column) {
    if (!column) { return; }
    var badge = column.querySelector('.scrum-wip-indicator');
    if (!badge) { return; }
    var count = Array.prototype.filter.call(
      column.querySelectorAll('.global-board-card'), countsTowardsWip).length;
    var limit = parseInt(column.getAttribute('data-wip-limit'), 10) || 0;
    var exceeded = limit > 0 && scrumWipExceeded(count, limit);
    if (limit > 0) {
      badge.textContent = exceeded
        ? count + ' ' + scrumText('wip-of', 'of') + ' ' + limit + '!'
        : count + ' / ' + limit;
    } else {
      badge.textContent = String(count);
    }
    badge.classList.toggle('scrum-wip-exceeded', exceeded);
    column.classList.toggle('scrum-wip-exceeded', exceeded);
  }

  // Rebuild the lanes of every column for the chosen dimension. Cards keep
  // their DOM identity so an in-flight move is not lost.
  function applyGlobalSwimlanes(dimension) {
    globalColumns().forEach(function (column) {
      var body = column.querySelector('.global-lane-body');
      if (!body) { return; }
      var cards = Array.prototype.slice.call(body.querySelectorAll('.global-board-card'));
      body.innerHTML = '';
      if (!dimension) {
        cards.forEach(function (card) { body.appendChild(card); });
        return;
      }
      scrumGlobalLaneGroups(cards, dimension).forEach(function (group) {
        var lane = document.createElement('div');
        lane.className = 'global-board-lane';
        lane.setAttribute('data-lane-key', group.key);
        var label = document.createElement('div');
        label.className = 'global-board-lane-label';
        label.textContent = group.key || scrumText('lane-none', '-');
        lane.appendChild(label);
        group.indexes.forEach(function (index) { lane.appendChild(cards[index]); });
        body.appendChild(lane);
      });
    });
  }

  function moveGlobalCard(card, column) {
    var targetStatus = column.getAttribute('data-status-id');
    var from = card.closest ? card.closest('.global-board-column') : null;
    var params = new URLSearchParams();
    params.set('issue_id', card.getAttribute('data-issue-id'));
    params.set('status', targetStatus);
    fetch('/projects/' + card.getAttribute('data-project-id') + '/sprints/change_issue_status', {
      method: 'POST',
      headers: {'Content-Type': 'application/x-www-form-urlencoded', 'X-CSRF-Token': csrfToken()},
      body: params.toString()
    }).then(function (response) {
      if (!response.ok) { throw new Error('status change failed'); }
      var body = column.querySelector('.global-lane-body');
      if (body) { body.appendChild(card); }
      card.setAttribute('data-status-id', targetStatus);
      refreshGlobalWip(from);
      refreshGlobalWip(column);
      applyGlobalSwimlanes(swimlaneDimension());
      card.focus();
      announce(scrumText('card-moved', 'Card moved'));
    }).catch(function () {
      announce(scrumText('card-move-failed', 'Could not move the card'));
    });
  }

  function globalTargetColumn(card, statusId) {
    return document.getElementById(
      'global_sprint_' + card.getAttribute('data-sprint-id') + '_status_' + statusId);
  }

  // Drag-and-drop plus the keyboard equivalent, on the read-only roll-up the
  // global board used to be.
  function bindGlobalBoardDrag() {
    var columns = globalColumns();
    if (!columns.length) { return; }
    var dragged = null;

    columns.forEach(function (column) {
      column.addEventListener('dragover', function (event) {
        if (!dragged) { return; }
        if (scrumIsDropAllowed(dragged, column)) {
          event.preventDefault();
          column.classList.add('scrum-drop-allowed');
        } else {
          column.classList.add('scrum-drop-blocked');
        }
      });
      column.addEventListener('dragleave', function () {
        column.classList.remove('scrum-drop-allowed', 'scrum-drop-blocked');
      });
      column.addEventListener('drop', function (event) {
        event.preventDefault();
        column.classList.remove('scrum-drop-allowed', 'scrum-drop-blocked');
        if (dragged && scrumIsDropAllowed(dragged, column)) { moveGlobalCard(dragged, column); }
        dragged = null;
      });
    });

    document.querySelectorAll('.global-board-card[draggable="true"]').forEach(function (card) {
      card.addEventListener('dragstart', function (event) {
        dragged = card;
        card.classList.add('scrum-card-dragging');
        if (event.dataTransfer) {
          event.dataTransfer.setData('text/plain', card.id);
          event.dataTransfer.effectAllowed = 'move';
        }
      });
      card.addEventListener('dragend', function () {
        card.classList.remove('scrum-card-dragging');
        dragged = null;
      });
      card.addEventListener('keydown', function (event) {
        if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') { return; }
        var current = parseInt(card.getAttribute('data-status-id'), 10);
        var target = scrumAdjacentStatusId(scrumAllowedStatusIds(card), current,
                                           event.key === 'ArrowRight' ? 1 : -1);
        if (target === null) { return; }
        var column = globalTargetColumn(card, target);
        if (!column) { return; }
        event.preventDefault();
        moveGlobalCard(card, column);
      });
    });

    var swimlane = document.getElementById('global-swimlane-select');
    if (swimlane) {
      swimlane.addEventListener('change', function () { applyGlobalSwimlanes(swimlane.value); });
    }
    var addRule = document.getElementById('scrum-rule-add');
    if (addRule) { addRule.addEventListener('click', function (event) { event.preventDefault(); addColorRule(); }); }
    renderRuleList();
  }

  // Saved board views live on the server, per user, so they follow the account
  // instead of one browser. Colour rules are stored with the view.
  var currentColorRules = [];

  function queriesUrl() {
    var panel = document.getElementById('scrum-color-rules');
    return panel ? panel.getAttribute('data-queries-url') : '';
  }

  function queryUrl(id) {
    var panel = document.getElementById('scrum-color-rules');
    if (!panel) { return ''; }
    return panel.getAttribute('data-query-url').replace('ID', String(id));
  }

  function savedViews() {
    return Array.isArray(window.scrumSavedViews) ? window.scrumSavedViews : [];
  }

  function selectedView() {
    var select = document.getElementById('scrum-preset-select');
    if (!select || !select.value) { return null; }
    var id = parseInt(select.value, 10);
    return savedViews().filter(function (view) { return view.id === id; })[0] || null;
  }

  function renderRuleList() {
    var list = document.getElementById('scrum-rule-list');
    if (!list) { return; }
    list.innerHTML = '';
    currentColorRules.forEach(function (rule, index) {
      var item = document.createElement('li');
      item.className = 'scrum-rule-item';
      var swatch = document.createElement('span');
      swatch.className = 'scrum-rule-swatch';
      swatch.style.background = rule.color;
      item.appendChild(swatch);
      item.appendChild(document.createTextNode(rule.field + ' = ' + rule.value));
      var remove = document.createElement('a');
      remove.href = '#';
      remove.className = 'icon icon-del';
      remove.textContent = ' ';
      remove.addEventListener('click', function (event) {
        event.preventDefault();
        currentColorRules.splice(index, 1);
        renderRuleList();
        applyColorRules();
      });
      item.appendChild(remove);
      list.appendChild(item);
    });
  }

  function applyColorRules() {
    document.querySelectorAll('.global-board-card').forEach(function (card) {
      card.style.borderLeft = '';
      var color = scrumColorFor(currentColorRules, {
        class_of_service: card.getAttribute('data-class-of-service'),
        priority_id: card.getAttribute('data-priority-id'),
        tracker_id: card.getAttribute('data-tracker-id'),
        assignee: card.getAttribute('data-assignee')
      });
      if (color) { card.style.borderLeft = '4px solid ' + color; }
    });
  }

  function currentFilters() {
    var search = document.getElementById('global-scrum-search');
    var project = document.getElementById('global-project-filter');
    var swimlane = document.getElementById('global-swimlane-select');
    return {
      query: search ? search.value : '',
      project_id: project ? project.value : '',
      swimlane: swimlane ? swimlane.value : ''
    };
  }

  function refreshPresetList(selectedId) {
    var select = document.getElementById('scrum-preset-select');
    if (!select) { return; }
    var placeholder = select.options.length ? select.options[0].textContent : '';
    select.innerHTML = '';
    if (placeholder) {
      var head = document.createElement('option');
      head.value = '';
      head.textContent = placeholder;
      select.appendChild(head);
    }
    savedViews().forEach(function (view) {
      var option = document.createElement('option');
      option.value = String(view.id);
      option.textContent = view.name;
      if (selectedId && String(selectedId) === String(view.id)) { option.selected = true; }
      select.appendChild(option);
    });
  }

  function requestJson(url, method, body) {
    return fetch(url, {
      method: method,
      headers: {
        'Content-Type': 'application/json',
        'X-CSRF-Token': csrfToken()
      },
      body: body ? JSON.stringify(body) : undefined
    }).then(function (response) {
      return response.json().then(function (data) {
        if (!response.ok || data.ok === false) { throw new Error(data.error || 'request failed'); }
        return data;
      });
    });
  }

  function saveGlobalPreset() {
    var url = queriesUrl();
    var name = window.prompt(scrumText('view-name', 'View name'));
    if (!url || !name || !name.trim()) { return; }
    var payload = {
      name: name.trim(),
      filters: currentFilters(),
      color_rules: currentColorRules
    };
    requestJson(url, 'POST', payload).then(function (data) {
      var views = savedViews();
      views.push(data.query);
      window.scrumSavedViews = views;
      refreshPresetList(data.query.id);
      announce(scrumText('view-saved', 'View saved'));
    }).catch(function () {
      announce(scrumText('view-save-failed', 'Could not save the view'));
    });
  }

  function loadGlobalPreset() {
    var view = selectedView();
    if (!view) { return; }
    var search = document.getElementById('global-scrum-search');
    var project = document.getElementById('global-project-filter');
    var swimlane = document.getElementById('global-swimlane-select');
    var filters = view.filters || {};
    if (search) { search.value = filters.query || ''; }
    if (project) { project.value = filters.project_id || ''; }
    if (swimlane) {
      swimlane.value = filters.swimlane || '';
      applyGlobalSwimlanes(swimlane.value);
    }
    currentColorRules = Array.isArray(view.color_rules) ? view.color_rules : [];
    renderRuleList();
    applyColorRules();
    filterGlobalBoard();
  }

  function deleteGlobalPreset() {
    var view = selectedView();
    if (!view) { return; }
    requestJson(queryUrl(view.id), 'DELETE').then(function () {
      window.scrumSavedViews = savedViews().filter(function (item) { return item.id !== view.id; });
      refreshPresetList();
      currentColorRules = [];
      renderRuleList();
      applyColorRules();
      announce(scrumText('view-deleted', 'View deleted'));
    }).catch(function () {
      announce(scrumText('view-delete-failed', 'Could not delete the view'));
    });
  }

  function addColorRule() {
    var field = document.getElementById('scrum-rule-field');
    var value = document.getElementById('scrum-rule-value');
    var color = document.getElementById('scrum-rule-color');
    if (!field || !value || !color || !value.value.trim()) { return; }
    currentColorRules.push({ field: field.value, value: value.value.trim(), color: color.value });
    value.value = '';
    renderRuleList();
    applyColorRules();
  }

  function resetGlobalBoard() {
    var search = document.getElementById('global-scrum-search');
    var project = document.getElementById('global-project-filter');
    if (search) { search.value = ''; }
    if (project) { project.value = ''; }
    currentColorRules = [];
    renderRuleList();
    applyColorRules();
    filterGlobalBoard();
  }

  // ------------------------------------------------------------- calendar

  function addSprintToDay(sprintName, sprintUrl, day, week, start) {
    var target = null;
    var foundDayOne = false;
    var elements = document.getElementsByClassName('day-num');
    for (var i = 0; i < elements.length; i += 1) {
      var oneDay = parseInt(elements[i].textContent, 10);
      if (!foundDayOne && oneDay === 1) { foundDayOne = true; }
      if (!foundDayOne || oneDay !== day) { continue; }
      var cell = elements[i].parentNode;
      if (!cell || !cell.parentNode) { continue; }
      var weekCell = cell.parentNode.children[1];
      var weekNumber = weekCell ? parseInt(weekCell.textContent, 10) : null;
      if (weekNumber === week) {
        target = cell;
        break;
      }
    }
    if (!target) { return; }
    var link = document.createElement('a');
    link.textContent = sprintName;
    link.href = sprintUrl;
    var marker = document.createElement('span');
    marker.className = 'icon icon-sprint-' + (start ? 'start' : 'end');
    marker.appendChild(link);
    target.appendChild(marker);
  }

  function renderCalendarSprints() {
    var data = document.getElementById('scrum-calendar-sprints');
    if (!data) { return; }
    var sprints;
    try {
      sprints = JSON.parse(data.textContent);
    } catch (error) {
      return;
    }
    sprints.forEach(function (sprint) {
      addSprintToDay(sprint.name, sprint.url, sprint.day, sprint.week, sprint.start);
    });
  }

  // ------------------------------------------- card quick controls (done %)

  function csrfToken() {
    var meta = document.querySelector('meta[name="csrf-token"]');
    return meta ? meta.getAttribute('content') : '';
  }

  function issueIdOf(card) {
    var link = card.querySelector('a[href*="/issues/"]');
    if (!link) { return null; }
    var parts = link.getAttribute('href').split('/issues/');
    var id = parseInt(parts[1], 10);
    return isNaN(id) ? null : id;
  }

  function buildQuickControls() {
    document.querySelectorAll('table.sprint-board table.sprint-task, table.sprint-board table.sprint-pbi').forEach(function (card) {
      if (card.dataset.scrumQuickControls) { return; }
      var issueId = issueIdOf(card);
      if (!issueId) { return; }
      card.dataset.scrumQuickControls = '1';
      var bar = document.createElement('div');
      bar.className = 'scrum-quick-controls';

      var select = document.createElement('select');
      select.className = 'scrum-quick-done-ratio';
      for (var percent = 0; percent <= 100; percent += 10) {
        var option = document.createElement('option');
        option.value = percent;
        option.textContent = percent + '%';
        select.appendChild(option);
      }
      select.addEventListener('change', function () {
        fetch('/issues/' + issueId + '.json', {
          method: 'PUT',
          headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': csrfToken() },
          body: JSON.stringify({ issue: { done_ratio: parseInt(select.value, 10) } })
        });
      });

      var note = document.createElement('a');
      note.href = '#';
      note.className = 'scrum-quick-note';
      note.textContent = scrumText('add-note', '+ Note');
      note.addEventListener('click', function (event) {
        event.preventDefault();
        var promptText = scrumText('quick-note', 'Quick note for #%{id}:');
        var text = window.prompt(promptText.replace('%{id}', issueId));
        if (!text) { return; }
        fetch('/sprints/quick_note', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': csrfToken() },
          body: JSON.stringify({ issue_id: issueId, notes: text })
        }).then(function (response) {
          return response.json();
        }).then(function (payload) {
          if (payload.status === 'ok') { window.alert(scrumText('note-added', 'Note added.')); }
        });
      });

      bar.appendChild(select);
      bar.appendChild(note);
      card.appendChild(bar);
    });
  }

  // ------------------------------------------------------- context menu

  function clampContextMenu() {
    var menu = document.getElementById('context-menu');
    if (!menu || menu.dataset.scrumViewportBound) { return; }
    menu.dataset.scrumViewportBound = '1';
    menu.addEventListener('mouseenter', function (event) {
      var item = event.target && event.target.closest ? event.target.closest('li.folder') : null;
      if (!item) { return; }
      var submenu = item.querySelector('ul');
      if (!submenu) { return; }
      submenu.style.top = '';
      submenu.style.bottom = '';
      var box = submenu.getBoundingClientRect();
      if (box.top < 0) {
        submenu.style.top = '0';
        submenu.style.bottom = 'auto';
      } else if (box.bottom > window.innerHeight) {
        submenu.style.top = 'auto';
        submenu.style.bottom = '0';
      }
    }, true);
  }

  // ---------------------------------------------------------- settings tabs

  // Fieldsets declare their tab with data-scrum-tab; nested fieldsets are
  // excluded so they follow their parent instead of being hidden on their own.
  function settingsFieldsets() {
    return Array.prototype.filter.call(
      document.querySelectorAll('#settings form fieldset, form[action*="scrum"] fieldset'),
      function (fieldset) { return !fieldset.parentElement.closest('fieldset'); }
    );
  }

  function switchSettingsTab(link) {
    var group = link.getAttribute('data-scrum-tab');
    document.querySelectorAll('#scrum-settings-tabs a').forEach(function (tab) {
      tab.classList.remove('selected');
    });
    link.classList.add('selected');
    if (!group) { return; }
    var fieldsets = settingsFieldsets();
    var visible = scrumVisibleFieldsetIndexes(fieldsets.map(function (fieldset) {
      return {
        tab: fieldset.getAttribute('data-scrum-tab'),
        nested: !!fieldset.parentElement.closest('fieldset')
      };
    }), group);
    fieldsets.forEach(function (fieldset, index) {
      fieldset.style.display = visible.indexOf(index) === -1 ? 'none' : '';
    });
  }

  function bindSettingsTabs() {
    var tabs = document.querySelectorAll('#scrum-settings-tabs a');
    if (!tabs.length) { return; }
    tabs.forEach(function (tab) {
      tab.addEventListener('click', function (event) {
        event.preventDefault();
        switchSettingsTab(tab);
      });
    });
    switchSettingsTab(tabs[0]);
  }

  // -------------------------------------------------------------- bindings

  function bindBoardHeader() {
    var header = boardHeader();
    if (!header) { return; }
    var search = document.getElementById('scrum-live-search');
    if (search) { search.addEventListener('input', liveSearch); }
    var assignee = document.getElementById('scrum-assignee-filter');
    if (assignee) { assignee.addEventListener('change', function () { filterByAssignee(assignee.value); }); }
    var myIssues = document.getElementById('scrum-my-issues-btn');
    if (myIssues) { myIssues.addEventListener('click', toggleMyIssues); }
    var swimlane = document.getElementById('scrum-swimlane-select');
    if (swimlane) { swimlane.addEventListener('change', function () { changeSwimlane(swimlane.value); }); }
    var colorMode = document.getElementById('scrum-color-mode');
    if (colorMode) { colorMode.addEventListener('change', function () { changeColorMode(colorMode.value); }); }
    var dueDate = document.getElementById('scrum-duedate-filter');
    if (dueDate) { dueDate.addEventListener('change', function () { filterByDueDate(dueDate.value); }); }
    var compact = document.getElementById('scrum-compact-btn');
    if (compact) { compact.addEventListener('click', toggleCompact); }
    var reset = document.getElementById('scrum-reset-btn');
    if (reset) { reset.addEventListener('click', resetFilters); }
  }

  function announce(message) {
    var region = document.getElementById('scrum-announcer');
    if (region) { region.textContent = message; }
  }

  // Keyboard equivalent of dragging a card: left/right move it to the adjacent
  // workflow-permitted status.
  function bindCardKeyboardMove() {
    Array.prototype.forEach.call(document.querySelectorAll('.post-it[tabindex]'), function (card) {
      card.addEventListener('keydown', function (event) {
        if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') { return; }
        var allowed = scrumAllowedStatusIds(card);
        var current = scrumStatusIdOfCell(card.parentNode);
        var target = scrumAdjacentStatusId(allowed, current, event.key === 'ArrowRight' ? 1 : -1);
        if (target === null || current === null) { return; }
        event.preventDefault();
        var params = new URLSearchParams();
        params.set('task', card.id);
        params.set('status', String(target));
        fetch('/projects/' + card.getAttribute('data-project-id') + '/sprints/change_issue_status', {
          method: 'POST',
          headers: {'Content-Type': 'application/x-www-form-urlencoded', 'X-CSRF-Token': csrfToken()},
          body: params.toString()
        }).then(function (response) {
          if (!response.ok) { throw new Error('status change failed'); }
          var cell = document.getElementById('pbi_' + card.getAttribute('data-pbi-id') + '_status_' + target);
          if (cell) { cell.appendChild(card); }
          card.focus();
          announce(scrumText('card-moved', 'Card moved'));
        }).catch(function () {
          announce(scrumText('card-move-failed', 'Could not move the card'));
        });
      });
    });
  }

  function bindKeyboardShortcuts() {
    if (!board()) { return; }
    bindCardKeyboardMove();
    document.addEventListener('keydown', function (event) {
      var tag = (event.target.tagName || '').toLowerCase();
      if (tag === 'input' || tag === 'textarea' || tag === 'select') { return; }
      if (event.key === 'o') { toggleMyIssues(); }
      else if (event.key === 'e') { resetFilters(); }
      else if (event.key === 's' && board() && !board().classList.contains('scrum-compact-mode')) { toggleCompact(); }
      else if (event.key === 'n' && board() && board().classList.contains('scrum-compact-mode')) { toggleCompact(); }
    });
  }

  function bindGlobalBoard() {
    var search = document.getElementById('global-scrum-search');
    var project = document.getElementById('global-project-filter');
    if (search) { search.addEventListener('input', filterGlobalBoard); }
    if (project) { project.addEventListener('change', filterGlobalBoard); }
    var save = document.getElementById('scrum-preset-save');
    if (save) { save.addEventListener('click', saveGlobalPreset); }
    var load = document.getElementById('scrum-preset-l');
    if (load) { load.addEventListener('click', loadGlobalPreset); }
    var remove = document.getElementById('scrum-preset-delete');
    if (remove) { remove.addEventListener('click', deleteGlobalPreset); }
    var reset = document.getElementById('scrum-preset-reset');
    if (reset) { reset.addEventListener('click', resetGlobalBoard); }
    if (document.getElementById('scrum-preset-select')) { refreshPresetList(); }
  }

  // "Hide closed cards": one checkbox on each board adds a class to the body, so
  // the sprint board, the Kanban board and the global board all honour the same
  // switch from one CSS rule. The choice is kept in the browser so a reload does
  // not bring the closed cards back.
  var HIDE_CLOSED_KEY = 'scrum-hide-closed-cards';

  function bindHideClosedToggle() {
    var boxes = document.querySelectorAll('input.scrum-hide-closed-toggle');
    if (!boxes.length) { return; }
    var stored = null;
    try { stored = window.localStorage.getItem(HIDE_CLOSED_KEY); } catch (error) { stored = null; }
    var initial = stored === '1';
    Array.prototype.forEach.call(boxes, function (box) {
      box.checked = initial;
      box.addEventListener('change', function () {
        Array.prototype.forEach.call(boxes, function (other) { other.checked = box.checked; });
        document.body.classList.toggle(scrumHideClosedClass(true), box.checked);
        try {
          window.localStorage.setItem(HIDE_CLOSED_KEY, box.checked ? '1' : '0');
        } catch (error) { /* private mode */ }
      });
    });
    document.body.classList.toggle(scrumHideClosedClass(true), initial);
  }

  // Saved chart views: apply a stored unit/interval combination by reloading the
  // page with its options, or store the current ones under a name.
  function bindChartQueries() {
    var select = document.getElementById('scrum-chart-query');
    if (!select) { return; }
    var apply = document.getElementById('scrum-chart-query-apply');
    var save = document.getElementById('scrum-chart-query-save');
    var remove = document.getElementById('scrum-chart-query-delete');

    if (apply) {
      apply.addEventListener('click', function () {
        var option = select.options[select.selectedIndex];
        if (!option || !option.value) { return; }
        var options = {};
        try { options = JSON.parse(option.getAttribute('data-options') || '{}'); } catch (error) { options = {}; }
        var params = new URLSearchParams(window.location.search);
        ['unit', 'interval', 'from', 'to'].forEach(function (key) {
          if (options[key]) { params.set(key, options[key]); }
        });
        params.delete('cycle_status_ids[]');
        (options.cycle_status_ids || []).forEach(function (id) { params.append('cycle_status_ids[]', id); });
        window.location.search = params.toString();
      });
    }

    if (save) {
      save.addEventListener('click', function () {
        var name = window.prompt(scrumText('chart-view-name', 'Name for this chart view:'));
        if (!name) { return; }
        var params = new URLSearchParams(window.location.search);
        var options = {
          unit: params.get('unit') || '',
          interval: params.get('interval') || '',
          from: params.get('from') || '',
          to: params.get('to') || '',
          cycle_status_ids: params.getAll('cycle_status_ids[]')
        };
        var projectId = save.getAttribute('data-project-id');
        fetch(save.getAttribute('data-url'), {
          method: 'POST',
          headers: {'Content-Type': 'application/json', 'Accept': 'application/json',
                    'X-CSRF-Token': csrfToken()},
          body: JSON.stringify({name: name, project_id: projectId, options: options})
        }).then(function (response) { return response.json(); }).then(function (payload) {
          if (payload.ok) { window.location.reload(); }
        });
      });
    }

    if (remove) {
      remove.addEventListener('click', function () {
        var id = select.value;
        if (!id) { return; }
        fetch('/agile_chart_queries/' + id + '.json', {
          method: 'DELETE',
          headers: {'Accept': 'application/json', 'X-CSRF-Token': csrfToken()}
        }).then(function () { window.location.reload(); });
      });
    }
  }

  function bindColumnToggles() {
    document.querySelectorAll('th.sprint-board[data-scrum-column-index]').forEach(function (header) {
      header.addEventListener('click', function () {
        toggleColumn(parseInt(header.getAttribute('data-scrum-column-index'), 10));
      });
    });
  }

  // Keep the legacy global names so third-party overrides and inline handlers
  // that still exist elsewhere continue to work.
  if (typeof window !== 'undefined') {
  window.scrumLiveSearch = liveSearch;
  window.scrumFilterByAssignee = filterByAssignee;
  window.scrumToggleMyIssues = toggleMyIssues;
  window.scrumChangeSwimlane = changeSwimlane;
  window.scrumChangeColorMode = changeColorMode;
  window.scrumToggleColumn = toggleColumn;
  window.scrumToggleCompact = toggleCompact;
  window.scrumFilterByDueDate = filterByDueDate;
  window.scrumResetFilters = resetFilters;
  window.scrumSwitchTab = function (link, index) { switchSettingsTab(link, index); };
  window.AddSprintToDay = addSprintToDay;
  window.filterGlobalBoard = filterGlobalBoard;
  window.saveGlobalPreset = saveGlobalPreset;
  window.loadGlobalPreset = loadGlobalPreset;
  window.deleteGlobalPreset = deleteGlobalPreset;
  window.resetGlobalBoard = resetGlobalBoard;
  window.addColorRule = addColorRule;
  window.applyColorRules = applyColorRules;
  window.scrumColorFor = scrumColorFor;
  window.applyGlobalSwimlanes = applyGlobalSwimlanes;
  window.bindGlobalBoardDrag = bindGlobalBoardDrag;
  }

  // Ticking a Definition of Done line saves the whole checklist for the issue.
  // Without JavaScript the same form posts on Save.
  function bindDodChecklist() {
    var form = document.getElementById('scrum-dod-form');
    if (!form) { return; }
    var url = form.getAttribute('data-url');
    if (!url) { return; }
    var save = form.querySelector('.scrum-dod-save');
    if (save) { save.style.display = 'none'; }
    Array.prototype.forEach.call(form.querySelectorAll('.scrum-dod-check'), function (box) {
      box.addEventListener('change', function () {
        var payload = { item_ids: scrumDodCheckedIds(form.querySelectorAll('.scrum-dod-check')) };
        fetch(url, {
          method: 'PATCH',
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'X-CSRF-Token': csrfToken()
          },
          body: JSON.stringify(payload)
        }).then(function (response) {
          return response.json().then(function (data) {
            if (!response.ok) { throw new Error('request failed'); }
            var progress = document.querySelector('.scrum-dod-progress');
            if (progress && data.total !== undefined) {
              progress.textContent = scrumText('dod-progress', '%{done} / %{total}')
                .replace('%{done}', data.done).replace('%{total}', data.total);
            }
            announce(scrumText('dod-saved', 'Definition of Done updated'));
          });
        }).catch(function () {
          box.checked = !box.checked;
          announce(scrumText('dod-failed', 'Could not save the Definition of Done'));
        });
      });
    });
  }

  if (typeof document !== 'undefined') {
    document.addEventListener('DOMContentLoaded', function () {
      bindBoardHeader();
      bindColumnToggles();
      bindHideClosedToggle();
      bindChartQueries();
      bindKeyboardShortcuts();
      bindGlobalBoard();
      bindGlobalBoardDrag();
      bindSettingsTabs();
      bindDodChecklist();
      annotateWipLimits();
      buildQuickControls();
      renderCalendarSprints();
      clampContextMenu();
      initBoardPolling();
    });
  }
})();

// The body class that hides closed cards; top-level so the node tests can call it.
function scrumHideClosedClass(checked) {
  return checked ? 'scrum-hide-closed' : '';
}

// Board polling: the server reports a version string (newest issue update plus the
// newest journal of the sprint's issues). When it changes and the user is not in
// the middle of an interaction, the page reloads so the board shows the new state.
function scrumPollVersionChanged(seen, current) {
  if (!current) { return false; }
  return String(seen) !== String(current);
}

function initBoardPolling() {
  var holder = document.getElementById('scrum-board-poll');
  if (!holder) { return; }
  var url = holder.getAttribute('data-poll-url');
  var intervalSeconds = parseInt(holder.getAttribute('data-poll-interval'), 10);
  var version = holder.getAttribute('data-poll-version') || '';
  if (!url || !(intervalSeconds >= 5)) { return; }

  var busy = function () {
    if (document.querySelector('.ui-dialog:not([style*="display: none"])')) { return true; }
    if (document.querySelector('#ajax-indicator')) { return true; }
    if (document.querySelector('input:focus, textarea:focus')) { return true; }
    return false;
  };

  window.setInterval(function () {
    if (document.hidden || busy()) { return; }
    fetch(url, { credentials: 'same-origin', headers: { Accept: 'application/json' } })
      .then(function (response) { return response.ok ? response.json() : null; })
      .then(function (data) {
        if (!data) { return; }
        if (scrumPollVersionChanged(version, data.version)) {
          window.location.reload();
        }
      })
      .catch(function () { /* the next tick tries again */ });
  }, intervalSeconds * 1000);
}

// Exposed for `node --test` in test/javascript; ignored in the browser.
if (typeof module !== 'undefined' && module.exports) {
  module.exports = {
    scrumAllowedStatusIds: scrumAllowedStatusIds,
    scrumStatusIdOfCell: scrumStatusIdOfCell,
    scrumIsDropAllowed: scrumIsDropAllowed,
    scrumClassifyDropTargets: scrumClassifyDropTargets,
    scrumAdjacentStatusId: scrumAdjacentStatusId,
    scrumWipBadgeText: scrumWipBadgeText,
    scrumWipExceeded: scrumWipExceeded,
    scrumVisibleFieldsetIndexes: scrumVisibleFieldsetIndexes,
    scrumGlobalLaneKey: scrumGlobalLaneKey,
    scrumGlobalLaneGroups: scrumGlobalLaneGroups,
    scrumCountsTowardsWip: scrumCountsTowardsWip,
    scrumColorFor: scrumColorFor,
    scrumDodCheckedIds: scrumDodCheckedIds,
    scrumPollVersionChanged: scrumPollVersionChanged,
    scrumHideClosedClass: scrumHideClosedClass
  };
}
