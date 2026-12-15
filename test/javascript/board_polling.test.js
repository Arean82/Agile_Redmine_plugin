// Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

// Unit tests for the board polling version comparison in assets/javascripts/scrum.js.
// Run with: node --test test/javascript
const test = require('node:test');
const assert = require('node:assert');

const { scrumPollVersionChanged } = require('../../assets/javascripts/scrum.js');

test('a different version triggers the reload', () => {
  assert.strictEqual(scrumPollVersionChanged('2026-12-15 10:00:00', '2026-12-15 10:00:05'), true);
});

test('the same version does nothing', () => {
  assert.strictEqual(scrumPollVersionChanged('2026-12-15 10:00:00', '2026-12-15 10:00:00'), false);
});

test('an empty answer never reloads', () => {
  assert.strictEqual(scrumPollVersionChanged('x', ''), false);
  assert.strictEqual(scrumPollVersionChanged('x', null), false);
});
