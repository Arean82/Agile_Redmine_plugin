// Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

// Unit tests for the global board swimlane grouping in assets/javascripts/scrum.js.
// Run with: node --test test/javascript
const test = require('node:test');
const assert = require('node:assert');

const { scrumGlobalLaneKey, scrumGlobalLaneGroups } = require('../../assets/javascripts/scrum.js');

function card(attributes) {
  return {
    getAttribute: function (name) {
      return Object.prototype.hasOwnProperty.call(attributes, name) ? attributes[name] : null;
    }
  };
}

test('lane key reads the dimension attribute', () => {
  const subject = card({ 'data-lane-assignee': 'Ana' });
  assert.strictEqual(scrumGlobalLaneKey(subject, 'assignee'), 'Ana');
  assert.strictEqual(scrumGlobalLaneKey(subject, 'priority'), '');
});

test('missing attribute and missing dimension both fall back to the empty lane', () => {
  assert.strictEqual(scrumGlobalLaneKey(card({}), 'assignee'), '');
  assert.strictEqual(scrumGlobalLaneKey(null, 'assignee'), '');
  assert.strictEqual(scrumGlobalLaneKey(card({ 'data-lane-assignee': 'Ana' }), ''), '');
});

test('cards are grouped by lane in first-seen order', () => {
  const cards = [
    card({ 'data-lane-assignee': 'Ana' }),
    card({ 'data-lane-assignee': 'Bo' }),
    card({ 'data-lane-assignee': 'Ana' })
  ];
  assert.deepStrictEqual(scrumGlobalLaneGroups(cards, 'assignee'), [
    { key: 'Ana', indexes: [0, 2] },
    { key: 'Bo', indexes: [1] }
  ]);
});

test('unassigned cards share one lane keyed by the empty string', () => {
  const cards = [card({}), card({ 'data-lane-assignee': 'Ana' }), card({})];
  assert.deepStrictEqual(scrumGlobalLaneGroups(cards, 'assignee'), [
    { key: '', indexes: [0, 2] },
    { key: 'Ana', indexes: [1] }
  ]);
});

test('no dimension puts every card in a single lane', () => {
  const cards = [card({ 'data-lane-assignee': 'Ana' }), card({ 'data-lane-assignee': 'Bo' })];
  assert.deepStrictEqual(scrumGlobalLaneGroups(cards, ''), [{ key: '', indexes: [0, 1] }]);
});

test('a lane key that collides with an object property name stays a real lane', () => {
  const cards = [card({ 'data-lane-assignee': 'constructor' }), card({ 'data-lane-assignee': 'Ana' })];
  assert.deepStrictEqual(scrumGlobalLaneGroups(cards, 'assignee'), [
    { key: 'constructor', indexes: [0] },
    { key: 'Ana', indexes: [1] }
  ]);
});
