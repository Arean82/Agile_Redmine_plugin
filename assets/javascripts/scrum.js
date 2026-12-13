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

  function annotateWipLimits() {
    var defaultLimit = parseInt((boardHeader() || document.body).getAttribute('data-wip-limit'), 10) || WIP_LIMIT;
    document.querySelectorAll('thead.sprint-board th[data-scrum-column-index]').forEach(function (header) {
      if (header.querySelector('.scrum-wip-indicator')) { return; }
      var columnIndex = parseInt(header.getAttribute('data-scrum-column-index'), 10);
      if (!columnIndex) { return; }
      var limit = parseInt(header.getAttribute('data-wip-limit'), 10) || defaultLimit;
      var cards = document.querySelectorAll('tbody#sprint_board td:nth-child(' + columnIndex + ') table.sprint-task');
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

  // Named view presets, stored per browser. { "<name>": {q, projId} }
  var PRESET_STORE = 'scrum_global_presets';

  function readPresets() {
    try {
      var raw = localStorage.getItem(PRESET_STORE);
      return raw ? JSON.parse(raw) : {};
    } catch (error) {
      return {};
    }
  }

  function writePresets(presets) {
    try {
      localStorage.setItem(PRESET_STORE, JSON.stringify(presets));
    } catch (error) {
      return false;
    }
    return true;
  }

  function refreshPresetList(selected) {
    var select = document.getElementById('scrum-preset-select');
    if (!select) { return; }
    var presets = readPresets();
    var placeholder = select.options.length ? select.options[0].textContent : '';
    select.innerHTML = '';
    if (placeholder) {
      var head = document.createElement('option');
      head.value = '';
      head.textContent = placeholder;
      select.appendChild(head);
    }
    Object.keys(presets).sort().forEach(function (name) {
      var option = document.createElement('option');
      option.value = name;
      option.textContent = name;
      if (name === selected) { option.selected = true; }
      select.appendChild(option);
    });
  }

  function saveGlobalPreset() {
    var search = document.getElementById('global-scrum-search');
    var project = document.getElementById('global-project-filter');
    if (!search || !project) { return; }
    var name = window.prompt(scrumText('view-name', 'View name'));
    if (!name) { return; }
    name = name.trim();
    if (!name) { return; }
    var presets = readPresets();
    presets[name] = { q: search.value, projId: project.value };
    if (writePresets(presets)) {
      refreshPresetList(name);
    }
  }

  function loadGlobalPreset() {
    var search = document.getElementById('global-scrum-search');
    var project = document.getElementById('global-project-filter');
    var select = document.getElementById('scrum-preset-select');
    if (!search || !project || !select || !select.value) { return; }
    var data = readPresets()[select.value];
    if (!data) { return; }
    search.value = data.q || '';
    project.value = data.projId || '';
    filterGlobalBoard();
  }

  function deleteGlobalPreset() {
    var select = document.getElementById('scrum-preset-select');
    if (!select || !select.value) { return; }
    var presets = readPresets();
    delete presets[select.value];
    if (writePresets(presets)) {
      refreshPresetList();
    }
  }

  function resetGlobalBoard() {
    var search = document.getElementById('global-scrum-search');
    var project = document.getElementById('global-project-filter');
    if (search) { search.value = ''; }
    if (project) { project.value = ''; }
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

  function switchSettingsTab(link, index) {
    document.querySelectorAll('#scrum-settings-tabs a').forEach(function (tab) {
      tab.classList.remove('selected');
    });
    link.classList.add('selected');
    var fieldsets = document.querySelectorAll('#settings form fieldset, form[action*="scrum"] fieldset');
    fieldsets.forEach(function (fieldset, position) {
      if (index === 0) { fieldset.style.display = (position === 0 || position === 1) ? '' : 'none'; }
      else if (index === 1) { fieldset.style.display = (position === 2) ? '' : 'none'; }
      else { fieldset.style.display = (position >= 3) ? '' : 'none'; }
    });
  }

  function bindSettingsTabs() {
    var tabs = document.querySelectorAll('#scrum-settings-tabs a');
    if (!tabs.length) { return; }
    tabs.forEach(function (tab, index) {
      tab.addEventListener('click', function (event) {
        event.preventDefault();
        switchSettingsTab(tab, index);
      });
    });
    switchSettingsTab(tabs[0], 0);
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
  }

  if (typeof document !== 'undefined') {
    document.addEventListener('DOMContentLoaded', function () {
      bindBoardHeader();
      bindColumnToggles();
      bindKeyboardShortcuts();
      bindGlobalBoard();
      bindSettingsTabs();
      annotateWipLimits();
      buildQuickControls();
      renderCalendarSprints();
      clampContextMenu();
    });
  }
})();

// Exposed for `node --test` in test/javascript; ignored in the browser.
if (typeof module !== 'undefined' && module.exports) {
  module.exports = {
    scrumAllowedStatusIds: scrumAllowedStatusIds,
    scrumStatusIdOfCell: scrumStatusIdOfCell,
    scrumIsDropAllowed: scrumIsDropAllowed,
    scrumClassifyDropTargets: scrumClassifyDropTargets,
    scrumAdjacentStatusId: scrumAdjacentStatusId,
    scrumWipBadgeText: scrumWipBadgeText,
    scrumWipExceeded: scrumWipExceeded
  };
}
