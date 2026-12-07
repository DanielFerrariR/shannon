#!/usr/bin/env node
// Checks docs/release-notes/: each {version}.txt is one <en-US> block that
// fits Google Play's 500 characters.
import fs from 'node:fs';
import path from 'node:path';

const dir = path.join(import.meta.dirname, '..', 'docs', 'release-notes');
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
  const m = fs.readFileSync(path.join(dir, name), 'utf8').match(/^<en-US>\n([\s\S]*?)\n<\/en-US>\n?$/);
  if (!m) {
    fail('must be a single <en-US> … </en-US> block');
    continue;
  }
  const text = m[1].trim();
  if (!text) fail('is empty');
  if ([...text].length > PLAY_MAX) fail(`${[...text].length} characters, Play allows ${PLAY_MAX}`);
}
if (bad) process.exit(1);
