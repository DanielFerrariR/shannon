#!/usr/bin/env node
// Checks docs/release-notes/: each {version}.txt is one <en-US> block that
// fits Google Play's 500 characters, and app/pubspec.yaml's version has one.
// Also checks that the bridge reports that version (its VERSION constant),
// so its log and /health name the release Homebrew installed.
import fs from 'node:fs';
import path from 'node:path';

const root = path.join(import.meta.dirname, '..');
const dir = path.join(root, 'docs', 'release-notes');
const PLAY_MAX = 500;
let bad = 0;
for (const name of fs.readdirSync(dir).sort()) {
  if (name === 'README.md') continue;
  const fail = (why) => {
    console.error(`docs/release-notes/${name}: ${why}`);
    bad++;
  };
  if (!/^\d+\.\d+\.\d+\.txt$/.test(name)) {
    fail('name it {version}.txt, e.g. 1.0.23.txt');
    continue;
  }
  const m = fs
    .readFileSync(path.join(dir, name), 'utf8')
    .match(/^<en-US>\n([\s\S]*?)\n<\/en-US>\n?$/);
  if (!m) {
    fail('must be a single <en-US> … </en-US> block');
    continue;
  }
  const text = m[1].trim();
  if (!text) fail('is empty');
  if ([...text].length > PLAY_MAX) fail(`${[...text].length} characters, Play allows ${PLAY_MAX}`);
}
const pubspec = fs.readFileSync(path.join(root, 'app', 'pubspec.yaml'), 'utf8');
const version = pubspec.match(/^version: *(\d+\.\d+\.\d+)\+\d+ *$/m)?.[1];
if (!version) {
  console.error('app/pubspec.yaml: needs a version like 1.0.24+24');
  bad++;
} else if (!fs.existsSync(path.join(dir, `${version}.txt`))) {
  console.error(`docs/release-notes/${version}.txt: missing, write what's new in ${version}`);
  bad++;
}
const bridge = fs.readFileSync(path.join(root, 'bridge', 'cmux-bridge.mjs'), 'utf8');
const bridgeVersion = bridge.match(/^const VERSION = '([^']*)';$/m)?.[1];
if (version && bridgeVersion !== version) {
  console.error(
    `bridge/cmux-bridge.mjs: VERSION is ${bridgeVersion ?? 'missing'}, set it to ${version} as in app/pubspec.yaml`,
  );
  bad++;
}
if (bad) process.exit(1);
