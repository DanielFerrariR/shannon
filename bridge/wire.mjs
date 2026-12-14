// How JSON answers go out: tagged, so the phone can ask "only if changed"
// and get a 304 instead of the same answer again, and gzipped. On a slow,
// flaky phone connection the phone's polls (terminal, state) otherwise fill
// the link, and what the user sends waits behind them.
import crypto from 'node:crypto';
import zlib from 'node:zlib';

// Counters cmux bumps on every read without changing what the phone shows.
const VOLATILE = new Set(['host_elapsed_ms', 'render_revision', 'terminal_theme_revision']);

// Smaller answers aren't worth compressing.
const GZIP_MIN_BYTES = 1024;

/** A tag for [value]'s content: key order and the counters in VOLATILE don't
 * count (cmux sends object keys in any order). */
export function contentTag(value) {
  const hash = crypto.createHash('sha1');
  feed(hash, value);
  return `"${hash.digest('base64url')}"`;
}

function feed(hash, v) {
  if (Array.isArray(v)) {
    hash.update('[');
    for (const x of v) {
      feed(hash, x);
      hash.update(',');
    }
    hash.update(']');
  } else if (v && typeof v === 'object') {
    hash.update('{');
    for (const k of Object.keys(v).sort()) {
      if (VOLATILE.has(k) || v[k] === undefined) continue;
      hash.update(JSON.stringify(k));
      hash.update(':');
      feed(hash, v[k]);
      hash.update(',');
    }
    hash.update('}');
  } else {
    hash.update(JSON.stringify(v) ?? 'null');
  }
}

/**
 * The response for JSON [obj] with [status], for request [req] (its headers
 * only): `{ status, headers, body }`. A 200 carries an ETag; when the request's
 * If-None-Match already names it, the answer is an empty 304. Large bodies
 * are gzipped when the client accepts it.
 */
export function encodeJson(req, status, obj) {
  const headers = {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  };
  if (status === 200) {
    const tag = contentTag(obj);
    headers.etag = tag;
    if (req?.headers?.['if-none-match'] === tag) {
      return { status: 304, headers: { etag: tag, 'cache-control': 'no-store' }, body: '' };
    }
  }
  let body = Buffer.from(JSON.stringify(obj));
  if (body.length >= GZIP_MIN_BYTES && /\bgzip\b/.test(req?.headers?.['accept-encoding'] ?? '')) {
    body = zlib.gzipSync(body);
    headers['content-encoding'] = 'gzip';
    headers.vary = 'accept-encoding';
  }
  headers['content-length'] = String(body.length);
  return { status, headers, body };
}
