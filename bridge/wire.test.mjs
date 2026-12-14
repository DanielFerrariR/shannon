import { test } from 'node:test';
import assert from 'node:assert/strict';
import zlib from 'node:zlib';
import { contentTag, encodeJson } from './wire.mjs';

const grid = (rev, text) => ({
  render_grid: { render_revision: rev, terminal_theme_revision: rev, row_spans: [text] },
});

test('the tag ignores key order and the counters cmux bumps on every read', () => {
  const a = { result: { b: 1, a: [1, { y: 2, x: 'z' }], host_elapsed_ms: 3 } };
  const b = { result: { a: [1, { x: 'z', y: 2 }], b: 1, host_elapsed_ms: 9 } };
  assert.equal(contentTag(a), contentTag(b));
  assert.equal(contentTag(grid(1, 'hi')), contentTag(grid(2, 'hi')));
  assert.notEqual(contentTag(grid(1, 'hi')), contentTag(grid(1, 'ho')));
});

test('the tag tells apart values that only differ in type or nesting', () => {
  assert.notEqual(contentTag({ a: 1 }), contentTag({ a: '1' }));
  assert.notEqual(contentTag([[1], 2]), contentTag([1, [2]]));
  assert.notEqual(contentTag({ a: null }), contentTag({}));
});

test('answers 304 with no body when the client already has the content', () => {
  const obj = { ok: true, result: { n: 1 } };
  const first = encodeJson({ headers: {} }, 200, obj);
  assert.equal(first.status, 200);
  const again = encodeJson({ headers: { 'if-none-match': first.headers.etag } }, 200, obj);
  assert.equal(again.status, 304);
  assert.equal(again.body, '');
});

test('errors carry no tag and are never 304', () => {
  const out = encodeJson({ headers: { 'if-none-match': '"x"' } }, 404, { ok: false });
  assert.equal(out.status, 404);
  assert.equal(out.headers.etag, undefined);
});

test('gzips large bodies only for clients that accept it', () => {
  const obj = { ok: true, result: 'x'.repeat(5000) };
  const plain = encodeJson({ headers: {} }, 200, obj);
  assert.equal(plain.headers['content-encoding'], undefined);
  const gz = encodeJson({ headers: { 'accept-encoding': 'gzip, deflate' } }, 200, obj);
  assert.equal(gz.headers['content-encoding'], 'gzip');
  assert.ok(gz.body.length < plain.body.length / 10);
  assert.deepEqual(JSON.parse(zlib.gunzipSync(gz.body)), obj);
  const small = encodeJson({ headers: { 'accept-encoding': 'gzip' } }, 200, { ok: true });
  assert.equal(small.headers['content-encoding'], undefined);
});
