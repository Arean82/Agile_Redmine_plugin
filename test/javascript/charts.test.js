// Copyright (c) 2026 Arean Narrayan <arean@synorastudio.in>

// Behaviour tests for the plugin-owned SVG charts. A minimal DOM shim records
// the nodes the chart code creates, so no browser or third-party library is
// needed.
const test = require('node:test');
const assert = require('node:assert');

function node(tag) {
  return {
    tagName: tag,
    attributes: {},
    children: [],
    style: {},
    textContent: '',
    firstChild: null,
    setAttribute: function (name, value) { this.attributes[name] = String(value); },
    getAttribute: function (name) { return this.attributes[name] === undefined ? null : this.attributes[name]; },
    appendChild: function (child) { this.children.push(child); this.firstChild = this.children[0]; return child; },
    removeChild: function (child) { this.children = this.children.filter(function (c) { return c !== child; }); this.firstChild = this.children[0] || null; }
  };
}

global.document = {
  createElementNS: function (ns, tag) { return node(tag); },
  createElement: function (tag) { return node(tag); },
  querySelector: function () { return global.__host; }
};
global.window = {};

const charts = require('../../assets/javascripts/charts.js');

function host(attributeWidth, attributeHeight) {
  const element = node('figure');
  if (attributeWidth) { element.attributes.width = String(attributeWidth); }
  if (attributeHeight) { element.attributes.height = String(attributeHeight); }
  global.__host = element;
  return element;
}

function all(element, tag) {
  return element.children.filter(function (child) { return child.tagName === tag; });
}

test('line chart draws a path, points and axis labels', () => {
  const target = host(800, 400);
  charts.line('#chart', [{ name: 'A', points: [{ y: 10, tooltip: 'ten' }, { y: 5 }] }], ['d1', 'd2']);
  const svg = all(target, 'svg')[0];
  assert.ok(svg, 'an svg is created');
  assert.equal(all(svg, 'path').length, 1, 'one series path');
  assert.equal(all(svg, 'circle').length, 2, 'one dot per point');
  const labels = all(svg, 'text').map(function (t) { return t.textContent; });
  assert.ok(labels.includes('d1') && labels.includes('d2'), 'axis labels rendered');
});

test('a null point breaks the line into segments', () => {
  const target = host(800, 400);
  charts.line('#chart', [{ name: 'A', points: [{ y: 1 }, null, { y: 2 }] }], ['a', 'b', 'c']);
  const svg = all(target, 'svg')[0];
  const path = all(svg, 'path')[0];
  assert.equal((path.getAttribute('d').match(/M/g) || []).length, 2, 'two move commands');
});

test('pie chart draws a slice per entry with a percentage label', () => {
  const target = host();
  target.tagName = 'svg';
  charts.pie('#pie', [{ key: 'A', y: 3 }, { key: 'B', y: 1 }]);
  assert.equal(all(target, 'path').length, 2, 'one slice per entry');
  const titles = all(target, 'path').reduce(function (count, path) {
    return count + path.children.filter(function (c) { return c.tagName === 'title'; }).length;
  }, 0);
  assert.equal(titles, 2, 'each slice carries a title');
  const texts = all(target, 'text').map(function (t) { return t.textContent; });
  assert.ok(texts.includes('75%'), 'percentage label for the larger slice');
});

test('bar chart draws one bar per category and series', () => {
  const target = host(600, 400);
  charts.bar('#bar', [
    { key: 'A', values: [{ x: 's1', y: 2 }, { x: 's2', y: 1 }] },
    { key: 'B', values: [{ x: 's1', y: 1 }] }
  ]);
  const svg = all(target, 'svg')[0];
  assert.equal(all(svg, 'rect').length, 3, 'three bars drawn');
});

test('an empty data set draws nothing', () => {
  const target = host(600, 400);
  charts.line('#chart', [], []);
  charts.pie('#pie', []);
  charts.bar('#bar', []);
  assert.equal(all(target, 'svg').length, 0, 'no svg for empty data');
});
