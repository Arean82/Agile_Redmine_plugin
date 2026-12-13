// Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

// Unit tests for the settings tab selection in assets/javascripts/scrum.js.
// Run with: node --test test/javascript
const test = require('node:test');
const assert = require('node:assert');

const { scrumVisibleFieldsetIndexes } = require('../../assets/javascripts/scrum.js');

function fieldset(tab, nested) {
  return { tab: tab, nested: !!nested };
}

test('only top-level fieldsets of the requested tab are visible', () => {
  const fieldsets = [fieldset('general'), fieldset('board'), fieldset('charts'), fieldset('agile')];
  assert.deepStrictEqual(scrumVisibleFieldsetIndexes(fieldsets, 'general'), [0]);
  assert.deepStrictEqual(scrumVisibleFieldsetIndexes(fieldsets, 'board'), [1]);
  assert.deepStrictEqual(scrumVisibleFieldsetIndexes(fieldsets, 'agile'), [3]);
});

test('a nested fieldset is never selected on its own', () => {
  const fieldsets = [fieldset('general'), fieldset('general', true), fieldset('board')];
  assert.deepStrictEqual(scrumVisibleFieldsetIndexes(fieldsets, 'general'), [0]);
});

test('every fieldset of a group is selected when the group has several', () => {
  const fieldsets = [fieldset('general'), fieldset('board'), fieldset('board'), fieldset('charts')];
  assert.deepStrictEqual(scrumVisibleFieldsetIndexes(fieldsets, 'board'), [1, 2]);
});

test('an unknown or missing group selects nothing', () => {
  const fieldsets = [fieldset('general'), fieldset('board')];
  assert.deepStrictEqual(scrumVisibleFieldsetIndexes(fieldsets, 'nope'), []);
  assert.deepStrictEqual(scrumVisibleFieldsetIndexes(fieldsets, null), []);
});

test('a fieldset without a data-scrum-tab attribute is never visible', () => {
  const fieldsets = [fieldset(null), fieldset('general')];
  assert.deepStrictEqual(scrumVisibleFieldsetIndexes(fieldsets, 'general'), [1]);
});
