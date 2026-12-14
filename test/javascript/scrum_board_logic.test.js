// Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

// Unit tests for the pure board logic in assets/javascripts/scrum.js.
// Run with: node --test test/javascript
const test = require('node:test');
const assert = require('node:assert');

const {
  scrumAllowedStatusIds,
  scrumStatusIdOfCell,
  scrumIsDropAllowed,
  scrumClassifyDropTargets,
  scrumWipBadgeText,
  scrumWipExceeded,
  scrumDodCheckedIds
} = require('../../assets/javascripts/scrum.js');

function card(allowedIds) {
  return {
    getAttribute: function (name) {
      return name === 'data-allowed-status-ids' ? allowedIds : null;
    }
  };
}

function cell(id) {
  return { id: id };
}

test('allowed status ids are parsed from the card attribute', () => {
  assert.deepStrictEqual(scrumAllowedStatusIds(card('[1,2,3]')), [1, 2, 3]);
});

test('a card without the attribute is unrestricted', () => {
  assert.strictEqual(scrumAllowedStatusIds(card(null)), null);
});

test('malformed JSON does not throw and leaves the card unrestricted', () => {
  assert.strictEqual(scrumAllowedStatusIds(card('[1,')), null);
});

test('the status id is read from the trailing part of the cell id', () => {
  assert.strictEqual(scrumStatusIdOfCell(cell('pbi_12_status_7')), 7);
  assert.strictEqual(scrumStatusIdOfCell(cell('pbi_1_status_42')), 42);
});

test('a cell id without a status suffix has no status id', () => {
  assert.strictEqual(scrumStatusIdOfCell(cell('pbi_12')), null);
  assert.strictEqual(scrumStatusIdOfCell(cell('')), null);
});

test('drops are allowed into workflow-permitted columns only', () => {
  const pbi = card('[1,5]');
  assert.strictEqual(scrumIsDropAllowed(pbi, cell('pbi_1_status_5')), true);
  assert.strictEqual(scrumIsDropAllowed(pbi, cell('pbi_1_status_2')), false);
});

test('unrestricted cards may drop anywhere', () => {
  assert.strictEqual(scrumIsDropAllowed(card(null), cell('pbi_1_status_9')), true);
});

test('an unparseable cell id is treated as blocked', () => {
  assert.strictEqual(scrumIsDropAllowed(card('[1]'), cell('nonsense')), false);
});

test('drop targets are classified in the same order as the cells', () => {
  const cells = [cell('pbi_1_status_1'), cell('pbi_1_status_2'), cell('pbi_1_status_3')];
  assert.deepStrictEqual(
    scrumClassifyDropTargets([1, 3], cells),
    ['scrum-drop-allowed', 'scrum-drop-blocked', 'scrum-drop-allowed']
  );
});

test('an unrestricted card marks every target allowed', () => {
  const cells = [cell('pbi_1_status_1'), cell('pbi_1_status_2')];
  assert.deepStrictEqual(
    scrumClassifyDropTargets(null, cells),
    ['scrum-drop-allowed', 'scrum-drop-allowed']
  );
});

test('WIP badge text reports the limit only when it is exceeded', () => {
  assert.strictEqual(scrumWipBadgeText(4, 6), '4');
  assert.strictEqual(scrumWipBadgeText(7, 6), '7 (Max 6!)');
});

test('WIP exceeded is a strict comparison', () => {
  assert.strictEqual(scrumWipExceeded(6, 6), false);
  assert.strictEqual(scrumWipExceeded(7, 6), true);
});

const {scrumAdjacentStatusId} = require('../../assets/javascripts/scrum.js');

test('keyboard move picks the next allowed status', () => {
  assert.equal(scrumAdjacentStatusId([1, 2, 4], 2, 1), 4);
  assert.equal(scrumAdjacentStatusId([1, 2, 4], 2, -1), 1);
});

test('keyboard move stops at the ends and without permissions', () => {
  assert.equal(scrumAdjacentStatusId([1, 2], 2, 1), null);
  assert.equal(scrumAdjacentStatusId([1, 2], 1, -1), null);
  assert.equal(scrumAdjacentStatusId(null, 1, 1), null);
  assert.equal(scrumAdjacentStatusId([], 1, 1), null);
});

test('an unrestricted card starts from the first allowed status', () => {
  assert.equal(scrumAdjacentStatusId([3, 5], 9, 1), 3);
  assert.equal(scrumAdjacentStatusId([3, 5], 9, -1), 5);
});

test('the Definition of Done helper returns only the ticked item ids', () => {
  const boxes = [
    { checked: true, value: '4' },
    { checked: false, value: '5' },
    { checked: true, value: '6' },
    { checked: true, value: 'not-a-number' }
  ];
  assert.deepStrictEqual(scrumDodCheckedIds(boxes), [4, 6]);
});

test('the Definition of Done helper tolerates no checkboxes', () => {
  assert.deepStrictEqual(scrumDodCheckedIds(null), []);
  assert.deepStrictEqual(scrumDodCheckedIds([]), []);
});
