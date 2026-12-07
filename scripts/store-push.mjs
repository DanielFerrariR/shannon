#!/usr/bin/env node
// Uploads the store images made by `pnpm store:screenshots` (ADR-0012):
//   Google Play: the phone screenshots and the feature graphic, replacing the
//     en-US listing's, in one edit that is committed at the end.
//   App Store: the 6.9" iPhone screenshots of the current version, through
//     the `asc` CLI (its own sign-in).
//
//   node scripts/store-push.mjs [--dry-run] [--store play|apple]
//
// --dry-run checks the images, signs in to Play and opens an edit that it
// throws away, and runs asc with --dry-run: nothing is uploaded.
// The Play service account key stays outside this public repo:
// SHANNON_PLAY_CREDENTIALS, default ~/Projects/liquify/credentials/play-console.json.

import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { PLAY_API, PLAY_UPLOAD, playClient } from './lib/play.mjs';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const PACKAGE = 'io.github.danielferrarir.shannon';
const ASC_APP_ID = '6843808840';
const LOCALE = 'en-US';
const MAX_SHOTS = 8;
const STORES = {
  play: { dir: 'store/out/play', width: 1344, height: 2992 },
  apple: { dir: 'store/out/apple', width: 1320, height: 2868 },
};
const FEATURE_GRAPHIC = { file: 'docs/feature-graphic.png', width: 1024, height: 500 };

const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run');
const only = args.includes('--store') ? args[args.indexOf('--store') + 1] : null;
if (only && !STORES[only]) {
  console.error('--store is play or apple');
  process.exit(2);
}

function pngInfo(file) {
  const b = fs.readFileSync(file);
  if (b.readUInt32BE(0) !== 0x89504e47) throw new Error(`${file} is not a PNG`);
  return {
    width: b.readUInt32BE(16),
    height: b.readUInt32BE(20),
    alpha: b[25] === 6 || b[25] === 4,
  };
}

function checkSize(file, { width, height }) {
  const info = pngInfo(file);
  if (info.width !== width || info.height !== height) {
    throw new Error(
      `${path.relative(root, file)} is ${info.width}×${info.height}, needs ${width}×${height}`,
    );
  }
}

/** The store's screenshots, in order, after checking count and size. */
function shots(store) {
  const dir = path.join(root, STORES[store].dir);
  const files = fs.existsSync(dir)
    ? fs
        .readdirSync(dir)
        .filter((f) => /^\d\d-.+\.png$/.test(f))
        .sort()
    : [];
  if (files.length === 0)
    throw new Error(`no images in ${STORES[store].dir}: run pnpm store:screenshots`);
  if (files.length > MAX_SHOTS)
    throw new Error(`${files.length} images in ${STORES[store].dir}, at most ${MAX_SHOTS}`);
  const paths = files.map((f) => path.join(dir, f));
  for (const p of paths) checkSize(p, STORES[store]);
  console.log(
    `${store}: ${paths.length} screenshots at ${STORES[store].width}×${STORES[store].height}`,
  );
  return paths;
}

/** Play turns down images with an alpha channel: a flattened copy as RGB. */
function opaque(file, tmp) {
  if (!pngInfo(file).alpha) return file;
  const jpg = path.join(tmp, path.basename(file, '.png') + '.jpg');
  const out = path.join(tmp, path.basename(file));
  for (const a of [
    ['-s', 'format', 'jpeg', file, '--out', jpg],
    ['-s', 'format', 'png', jpg, '--out', out],
  ]) {
    const r = spawnSync('sips', a, { stdio: 'pipe' });
    if (r.status !== 0) throw new Error(`sips failed on ${file}`);
  }
  return out;
}

async function pushPlay(files) {
  const graphic = path.join(root, FEATURE_GRAPHIC.file);
  checkSize(graphic, FEATURE_GRAPHIC);
  const creds =
    process.env.SHANNON_PLAY_CREDENTIALS ||
    path.join(os.homedir(), 'Projects', 'liquify', 'credentials', 'play-console.json');
  if (!fs.existsSync(creds))
    throw new Error(`Play service account key not found: ${creds} (set SHANNON_PLAY_CREDENTIALS)`);
  const request = await playClient(creds);
  const edit = await request(`${PLAY_API}/${PACKAGE}/edits`, { method: 'POST', json: {} });
  const base = `${PLAY_API}/${PACKAGE}/edits/${edit.id}/listings/${LOCALE}`;
  const upload = `${PLAY_UPLOAD}/${PACKAGE}/edits/${edit.id}/listings/${LOCALE}`;
  console.log(`play: edit ${edit.id} for ${PACKAGE}`);
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'shannon-play-'));
  try {
    const listing = await request(base);
    console.log(`play: ${LOCALE} listing "${listing.title}"`);
    if (dryRun) return;
    for (const [type, list] of [
      ['phoneScreenshots', files],
      ['featureGraphic', [graphic]],
    ]) {
      await request(`${base}/${type}`, { method: 'DELETE' });
      for (const f of list) {
        console.log(`play: ${type} ${path.basename(f)}`);
        await request(`${upload}/${type}?uploadType=media`, {
          method: 'POST',
          file: opaque(f, tmp),
        });
      }
    }
    await request(`${PLAY_API}/${PACKAGE}/edits/${edit.id}:commit`, { method: 'POST', json: {} });
    console.log('play: committed');
    edit.id = null;
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
    // An edit not committed (dry run or failure) is thrown away.
    if (edit.id)
      await request(`${PLAY_API}/${PACKAGE}/edits/${edit.id}`, { method: 'DELETE' }).catch(
        () => {},
      );
  }
}

function pushApple(files) {
  if (spawnSync('asc', ['--version'], { stdio: 'pipe' }).status !== 0)
    throw new Error('asc not found: brew install asc');
  const version = /^version:\s*([^\s+]+)/m.exec(
    fs.readFileSync(path.join(root, 'app', 'pubspec.yaml'), 'utf8'),
  )[1];
  // asc reads one folder per locale.
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'shannon-asc-'));
  try {
    fs.mkdirSync(path.join(tmp, LOCALE));
    for (const f of files) fs.copyFileSync(f, path.join(tmp, LOCALE, path.basename(f)));
    const a = [
      'screenshots',
      'upload',
      '--app',
      ASC_APP_ID,
      '--version',
      version,
      '--platform',
      'IOS',
      '--path',
      tmp,
      '--device-type',
      'IPHONE_69',
      '--replace',
    ];
    if (dryRun) a.push('--dry-run');
    console.log(`$ asc ${a.join(' ')}`);
    const r = spawnSync('asc', a, { stdio: 'inherit' });
    if (r.status !== 0) throw new Error(`asc failed (${r.status})`);
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
}

try {
  const stores = only ? [only] : ['play', 'apple'];
  const files = Object.fromEntries(stores.map((s) => [s, shots(s)]));
  if (files.play) await pushPlay(files.play);
  if (files.apple) pushApple(files.apple);
  console.log(dryRun ? 'Dry run: nothing uploaded.' : 'Done.');
} catch (e) {
  console.error(e.message);
  process.exit(1);
}
