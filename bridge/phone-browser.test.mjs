import assert from 'node:assert/strict';
import test from 'node:test';

import { parseClip } from './phone-browser.mjs';

test('a screenshot region is optional', () => {
  assert.equal(parseClip(undefined), null);
  assert.equal(parseClip(null), null);
});

test('a screenshot region keeps its four numbers', () => {
  assert.deepEqual(parseClip({ x: 0, y: 10.5, width: 200, height: 80, extra: 1 }), {
    x: 0,
    y: 10.5,
    width: 200,
    height: 80,
  });
});

test('a screenshot region rejects anything else', () => {
  for (const bad of [
    'x',
    { x: 0, y: 0, width: 10 },
    { x: -1, y: 0, width: 10, height: 10 },
    { x: 0, y: 0, width: 5000, height: 10 },
    { x: 0, y: 0, width: '10', height: 10 },
    { x: 0, y: 0, width: Infinity, height: 10 },
    { x: 0, y: 0, width: 0.5, height: 10 },
  ]) {
    assert.throws(() => parseClip(bad), TypeError, JSON.stringify(bad));
  }
});
