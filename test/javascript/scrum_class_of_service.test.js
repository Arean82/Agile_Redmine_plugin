// Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

// Unit tests for the class-of-service WIP rule in assets/javascripts/scrum.js.
// Run with: node --test test/javascript
const test = require('node:test');
const assert = require('node:assert');

const { scrumCountsTowardsWip } = require('../../assets/javascripts/scrum.js');

test('standard items count towards WIP', () => {
  assert.strictEqual(scrumCountsTowardsWip('standard'), true);
  assert.strictEqual(scrumCountsTowardsWip('fixed_date'), true);
  assert.strictEqual(scrumCountsTowardsWip('intangible'), true);
});

test('expedite items are exempt from WIP limits', () => {
  assert.strictEqual(scrumCountsTowardsWip('expedite'), false);
});

test('a missing class of service counts as standard', () => {
  assert.strictEqual(scrumCountsTowardsWip(null), true);
  assert.strictEqual(scrumCountsTowardsWip(''), true);
});
