// cmux's light and dark terminal themes, so the phone can show either one
// whatever appearance the Mac is in (ADR-0011).
//
// cmux keeps the choice in Ghostty's config format (`cmux themes set`):
// `theme = light:Catppuccin Latte,dark:Catppuccin Mocha`, or one name for
// both. Theme files are found by name in Ghostty's theme folders; a name
// that looks like a path is refused, so this never reads anything but a
// theme file in those folders.

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const MAX_FILE = 64 * 1024;
let cache = { at: 0, value: null };

// Ghostty reads its own config first, then cmux's, so cmux's settings win.
function configFiles(home) {
  return [
    path.join(home, '.config/ghostty/config'),
    path.join(home, 'Library/Application Support/com.mitchellh.ghostty/config'),
    path.join(home, 'Library/Application Support/com.cmuxterm.app/config.ghostty'),
  ];
}

// Your own themes first, then those bundled with cmux.
function themeDirs(home) {
  return [
    path.join(home, '.config/ghostty/themes'),
    path.join(home, 'Library/Application Support/com.mitchellh.ghostty/themes'),
    path.join(home, 'Library/Application Support/com.cmuxterm.app/themes'),
    '/Applications/cmux.app/Contents/Resources/ghostty/themes',
    path.join(home, 'Applications/cmux.app/Contents/Resources/ghostty/themes'),
  ];
}

function readSmall(file) {
  try {
    if (fs.statSync(file).size > MAX_FILE) return null;
    return fs.readFileSync(file, 'utf8');
  } catch {
    return null;
  }
}

/** The `key = value` lines of a Ghostty config, in order. */
export function configEntries(text) {
  const out = [];
  for (const raw of (text ?? '').split('\n')) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq < 0) continue;
    let value = line.slice(eq + 1).trim();
    if (value.length >= 2 && value.startsWith('"') && value.endsWith('"'))
      value = value.slice(1, -1);
    out.push([line.slice(0, eq).trim(), value]);
  }
  return out;
}

/** `light:A,dark:B` or `A` → { light, dark }; null when empty. */
export function parseThemeSetting(value) {
  if (!value) return null;
  const parts = Object.fromEntries(
    value.split(',').map((p) => {
      const i = p.indexOf(':');
      return i < 0 ? ['', p.trim()] : [p.slice(0, i).trim(), p.slice(i + 1).trim()];
    }),
  );
  const light = parts.light || parts[''] || parts.dark;
  const dark = parts.dark || parts[''] || parts.light;
  return light && dark ? { light, dark } : null;
}

/** A theme name, never a path. */
export function isSafeThemeName(name) {
  return (
    typeof name === 'string' &&
    name.length > 0 &&
    name.length <= 200 &&
    !name.startsWith('.') &&
    !/[/\\\0]/.test(name)
  );
}

const HEX_RE = /^#?[0-9a-fA-F]{6}$/;
const hex = (v) => (HEX_RE.test(v ?? '') ? '#' + v.replace(/^#/, '').toUpperCase() : null);

const COLOR_KEYS = {
  background: 'background',
  foreground: 'foreground',
  'cursor-color': 'cursor',
  'cursor-text': 'cursorText',
  'selection-background': 'selectionBackground',
};

/** Applies a config's color lines (a theme file, or overrides) to [theme]. */
export function applyColors(theme, entries) {
  for (const [key, value] of entries) {
    if (key === 'palette') {
      const m = /^(\d{1,3})\s*=\s*(\S+)$/.exec(value);
      const i = m ? Number(m[1]) : -1;
      if (i >= 0 && i < 16 && hex(m[2])) theme.palette[i] = hex(m[2]);
    } else if (COLOR_KEYS[key] && hex(value)) {
      theme[COLOR_KEYS[key]] = hex(value);
    }
  }
  return theme;
}

function loadTheme(name, dirs, overrides) {
  if (!isSafeThemeName(name)) return null;
  for (const dir of dirs) {
    const text = readSmall(path.join(dir, name));
    if (text == null) continue;
    const theme = applyColors({ palette: [] }, configEntries(text));
    applyColors(theme, overrides);
    if (!theme.background || !theme.foreground) return null;
    // Unset palette entries would shift the rest: fill gaps from the foreground.
    theme.palette = Array.from({ length: 16 }, (_, i) => theme.palette[i] ?? theme.foreground);
    return theme;
  }
  return null;
}

/**
 * { light: { name, theme }, dark: { name, theme } }, or null when cmux has no
 * theme set or a theme can't be found. SHANNON_THEMES_HOME stands in for the
 * home folder, for testing.
 */
export function readMacThemes(home = process.env.SHANNON_THEMES_HOME || os.homedir()) {
  if (Date.now() - cache.at < 5000) return cache.value;
  const entries = configFiles(home).flatMap((f) => configEntries(readSmall(f)));
  const setting = parseThemeSetting(entries.findLast(([k]) => k === 'theme')?.[1]);
  let value = null;
  if (setting) {
    // Colors set in the config itself override both themes, as in Ghostty.
    const overrides = entries.filter(([k]) => k === 'palette' || COLOR_KEYS[k]);
    const dirs = themeDirs(home);
    const light = loadTheme(setting.light, dirs, overrides);
    const dark = loadTheme(setting.dark, dirs, overrides);
    if (light && dark) {
      value = {
        light: { name: setting.light, theme: light },
        dark: { name: setting.dark, theme: dark },
      };
    }
  }
  cache = { at: Date.now(), value };
  return value;
}
