// Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

// Unit tests for the colour-rule matcher in assets/javascripts/scrum.js.
// Run with: node --test test/javascript
const test = require('node:test');
const assert = require('node:assert');

const { scrumColorFor } = require('../../assets/javascripts/scrum.js');

const attributes = {
  class_of_service: 'expedite',
  priority_id: '5',
  tracker_id: '2',
  assignee: 'Ana'
};

test('the first matching rule wins', () => {
  const rules = [
    { field: 'priority_id', value: '5', color: '#111111' },
    { field: 'class_of_service', value: 'expedite', color: '#222222' }
  ];
  assert.strictEqual(scrumColorFor(rules, attributes), '#111111');
});

test('rules are compared as strings so form values match', () => {
  assert.strictEqual(scrumColorFor([{ field: 'priority_id', value: '5', color: '#abc' }],
                                   { priority_id: 5 }), '#abc');
});

test('a rule for an attribute the card does not carry is skipped', () => {
  assert.strictEqual(scrumColorFor([{ field: 'assignee', value: 'Bo', color: '#abc' }], attributes), null);
});

test('no rules or no attributes yields no colour', () => {
  assert.strictEqual(scrumColorFor([], attributes), null);
  assert.strictEqual(scrumColorFor(null, attributes), null);
  assert.strictEqual(scrumColorFor([{ field: 'assignee', value: 'Ana', color: '#abc' }], null), null);
});

test('a rule without a colour is not applied', () => {
  assert.strictEqual(scrumColorFor([{ field: 'assignee', value: 'Ana' }], attributes), null);
});
