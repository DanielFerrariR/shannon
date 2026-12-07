#!/usr/bin/env node
// Builds the release-signed Play bundle for the version in app/pubspec.yaml
// into dist/aab/shannon-v<version>.aab, for uploading to Play Console by hand
// (ADR-0013). Uploads nothing. CI still builds and publishes the APK.

import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const app = path.join(root, 'app');
const version = /^version:\s*(\S+)/m.exec(
  fs.readFileSync(path.join(app, 'pubspec.yaml'), 'utf8'),
)?.[1];
if (!version) throw new Error('no version in app/pubspec.yaml');
const name = version.split('+')[0];

// Without the key the build falls back to debug signing, which Play refuses.
if (!fs.existsSync(path.join(app, 'android', 'key.properties'))) {
  console.error(
    'app/android/key.properties is missing: the bundle would be debug-signed. Nothing built.',
  );
  process.exit(1);
}

const r = spawnSync('flutter', ['build', 'appbundle', '--release'], { cwd: app, stdio: 'inherit' });
if (r.status !== 0) process.exit(r.status ?? 1);

const out = path.join(root, 'dist', 'aab', `shannon-v${name}.aab`);
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.copyFileSync(
  path.join(app, 'build', 'app', 'outputs', 'bundle', 'release', 'app-release.aab'),
  out,
);
const notes = path.join('docs', 'release-notes', `${name}.txt`);
console.log(`\nBundle: ${path.relative(process.cwd(), out)} (${version})`);
console.log(
  fs.existsSync(path.join(root, notes))
    ? `Release notes to paste: ${notes}`
    : `No release notes yet: ${notes}`,
);
