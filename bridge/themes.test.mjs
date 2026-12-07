import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {
  applyColors,
  configEntries,
  isSafeThemeName,
  parseThemeSetting,
  readMacThemes,
} from './themes.mjs';

test('reads light and dark names, or one name for both', () => {
  assert.deepEqual(parseThemeSetting('light:Catppuccin Latte,dark:Catppuccin Mocha'), {
    light: 'Catppuccin Latte',
    dark: 'Catppuccin Mocha',
  });
  assert.deepEqual(parseThemeSetting('Retro Legends'), {
    light: 'Retro Legends',
    dark: 'Retro Legends',
  });
  assert.deepEqual(parseThemeSetting('dark:Nord'), { light: 'Nord', dark: 'Nord' });
  assert.equal(parseThemeSetting(''), null);
});

test('refuses theme names that are paths', () => {
  for (const n of [
    '../../etc/passwd',
    '/etc/hosts',
    'a/b',
    'a\\b',
    '.hidden',
    '',
    'x'.repeat(201),
    null,
  ]) {
    assert.equal(isSafeThemeName(n), false, String(n));
  }
  assert.equal(isSafeThemeName('Catppuccin Latte'), true);
});

test('parses a theme file and skips comments and bad colors', () => {
  const t = applyColors(
    { palette: [] },
    configEntries(
      '# c\nbackground = #eff1f5\nforeground = 4c4f69\npalette = 1=#d20f39\npalette = 99=#000000\ncursor-color = nope\n',
    ),
  );
  assert.equal(t.background, '#EFF1F5');
  assert.equal(t.foreground, '#4C4F69');
  assert.equal(t.palette[1], '#D20F39');
  assert.equal(t.palette.length, 2);
  assert.equal(t.cursor, undefined);
});

test('finds both themes by name and applies config overrides', () => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'shannon-themes-'));
  try {
    const themes = path.join(home, '.config/ghostty/themes');
    fs.mkdirSync(themes, { recursive: true });
    fs.writeFileSync(
      path.join(themes, 'Day'),
      'background = #ffffff\nforeground = #111111\npalette = 2=#00aa00\n',
    );
    fs.writeFileSync(path.join(themes, 'Night'), 'background = #000000\nforeground = #eeeeee\n');
    const cmux = path.join(home, 'Library/Application Support/com.cmuxterm.app');
    fs.mkdirSync(cmux, { recursive: true });
    fs.writeFileSync(
      path.join(cmux, 'config.ghostty'),
      'theme = light:Day,dark:Night\npalette = 1=#ff0000\n',
    );
    const r = readMacThemes(home);
    assert.equal(r.light.name, 'Day');
    assert.equal(r.light.theme.background, '#FFFFFF');
    assert.equal(r.light.theme.palette.length, 16);
    assert.equal(r.light.theme.palette[1], '#FF0000');
    assert.equal(r.light.theme.palette[2], '#00AA00');
    assert.equal(r.dark.theme.palette[1], '#FF0000');
    assert.equal(r.dark.theme.palette[0], '#EEEEEE');
  } finally {
    fs.rmSync(home, { recursive: true, force: true });
  }
});
