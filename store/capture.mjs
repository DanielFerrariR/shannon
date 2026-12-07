#!/usr/bin/env node
// Captures every scene on every store device from the web build served by
// the mock Mac (started here unless `pnpm mock:web` already runs), into
// store/out/raw/<device>/<NN>-<id>.png. Each scene starts from a fresh page,
// with the Mac's selection and the theme set first. Build the web apps first
// (pnpm web:build, pnpm web:build:unpaired).
//
//   node store/capture.mjs [--only <scene id>]

import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from '@playwright/test';
import { DEVICES, SCALE, appSize } from './devices.mjs';
import { SCENES } from './scenes.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const BASE = 'http://127.0.0.1:8090';
const only = process.argv.includes('--only')
  ? process.argv[process.argv.indexOf('--only') + 1]
  : null;

const up = async () => (await fetch(`${BASE}/`).catch(() => null))?.ok;
let mock = null;
if (!(await up())) {
  mock = spawn(process.execPath, [path.join(here, '..', 'mock', 'serve.mjs'), '--web'], {
    stdio: 'inherit',
  });
  for (let i = 0; i < 50 && !(await up()); i++) await new Promise((r) => setTimeout(r, 200));
  if (!(await up())) throw new Error('the mock Mac did not start');
}

const browser = await chromium.launch({ channel: 'chrome' });
try {
  for (const device of DEVICES) {
    const dir = path.join(here, 'out', 'raw', device.id);
    fs.mkdirSync(dir, { recursive: true });
    for (const [i, scene] of SCENES.entries()) {
      if (only && scene.id !== only) continue;
      const size = appSize(device);
      const context = await browser.newContext({
        viewport: size,
        deviceScaleFactor: SCALE,
        isMobile: true,
        hasTouch: false,
        colorScheme: scene.theme === 'light' ? 'light' : 'dark',
      });
      const page = await context.newPage();
      if (scene.ws) {
        const q = new URLSearchParams({ ws: scene.ws, surface: scene.surface ?? '' });
        await fetch(`${BASE}/__mock/select?${q}`, { method: 'POST' });
      }
      const url = scene.unpaired ? `${BASE}/unpaired/` : `${BASE}/`;
      await page.goto(url);
      await page.evaluate(
        (t) => localStorage.setItem('flutter.theme_choice', JSON.stringify(t)),
        scene.theme ?? 'dark',
      );
      await page.reload();
      await page.waitForSelector('flutter-view', { timeout: 30000 });
      await page.waitForTimeout(4000);
      await scene.act?.(page, size);
      await page.waitForTimeout(1200);
      const file = path.join(dir, `${String(i + 1).padStart(2, '0')}-${scene.id}.png`);
      await page.screenshot({ path: file });
      console.log(path.relative(process.cwd(), file));
      await context.close();
    }
  }
} finally {
  await browser.close();
  mock?.kill();
}
