#!/usr/bin/env node
// Frames the raw captures (store/capture.mjs) as HTML rendered by Playwright,
// so no image library is needed:
//   store/out/<device>/NN-id.png   store images: headline, phone, status bar
//   with --readme: docs/banner.png (1280×640), docs/feature-graphic.png
//   (1024×500) and docs/screenshots/NN-id.png (framed, no headline, on a
//   transparent background)

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from '@playwright/test';
import { DEVICES } from './devices.mjs';
import { SCENES } from './scenes.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.join(here, '..');
const readme = process.argv.includes('--readme');

const BRAND = { bg: '#141414', bg2: '#262321', text: '#F5F2EF', accent: '#E8925A' };
const dataUrl = (file, type = 'image/png') =>
  `data:${type};base64,${fs.readFileSync(file).toString('base64')}`;
const FONT = dataUrl(path.join(here, 'fonts', 'DejaVuSans-Bold.ttf'), 'font/ttf');
const escape = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
const rawShot = (device, i, scene) =>
  path.join(here, 'out', 'raw', device.id, `${String(i + 1).padStart(2, '0')}-${scene.id}.png`);

const ICONS = {
  // Signal bars, Wi-Fi and battery, drawn in the status bar's text color.
  android:
    '<svg viewBox="0 0 24 24"><path d="M12 20 1 8.5A16 16 0 0 1 23 8.5z"/></svg>' +
    '<svg viewBox="0 0 24 24"><path d="M2 22 22 2v20z"/></svg>' +
    '<svg viewBox="0 0 24 24"><rect x="7" y="3" width="10" height="19" rx="1.5"/><rect x="10" y="1" width="4" height="2"/></svg>',
  ios:
    '<svg viewBox="0 0 26 18"><rect x="0" y="12" width="4.5" height="6" rx="1"/><rect x="7" y="8" width="4.5" height="10" rx="1"/><rect x="14" y="4" width="4.5" height="14" rx="1"/><rect x="21" y="0" width="4.5" height="18" rx="1"/></svg>' +
    '<svg viewBox="0 0 24 18"><path d="M12 18 7.5 13.2a6.5 6.5 0 0 1 9 0zM4.6 10.2a10.7 10.7 0 0 1 14.8 0l2.3-2.4a14 14 0 0 0-19.4 0zM0 5.5l2.3 2.3a15 15 0 0 1 19.4 0L24 5.5a18.3 18.3 0 0 0-24 0z"/></svg>' +
    '<svg viewBox="0 0 40 18"><rect x="1" y="1" width="33" height="16" rx="5" fill="none" stroke="currentColor" stroke-width="1.6" opacity=".5"/><rect x="4" y="4" width="27" height="10" rx="2.5"/><rect x="36" y="6" width="2.5" height="6" rx="1" opacity=".5"/></svg>',
};

/**
 * A phone [width] px wide showing [shot]: the frame, the status bar and the
 * bottom bar in the app's own top and bottom colors (read from the shot when
 * the page loads, see sampleBars).
 */
function phone(device, shot, width) {
  const k = width / device.width; // px per dp
  const bezel = Math.round(9 * k);
  const radius = Math.round((device.os === 'ios' ? 62 : 44) * k);
  const statusText =
    device.os === 'ios'
      ? `<span class="time" style="font-size:${17 * k}px;margin-left:${44 * k}px">9:41</span>
         <span class="island" style="width:${124 * k}px;height:${36 * k}px;top:${11 * k}px"></span>
         <span class="icons" style="height:${12 * k}px;gap:${6 * k}px;margin-right:${34 * k}px">${ICONS.ios}</span>`
      : `<span class="time" style="font-size:${14 * k}px;margin-left:${24 * k}px">9:41</span>
         <span class="punch" style="width:${22 * k}px;height:${22 * k}px;top:${7 * k}px"></span>
         <span class="icons" style="height:${15 * k}px;gap:${3 * k}px;margin-right:${20 * k}px">${ICONS.android}</span>`;
  const handle =
    device.os === 'ios'
      ? `width:${140 * k}px;height:${5 * k}px;bottom:${8 * k}px`
      : `width:${108 * k}px;height:${4 * k}px;bottom:${6 * k}px`;
  return `<div class="phone" style="width:${width}px;padding:${bezel}px;border-radius:${radius + bezel}px">
  <div class="screen" style="border-radius:${radius}px">
    <div class="bar status" style="height:${device.statusBar * k}px">${statusText}</div>
    <img src="${dataUrl(shot)}" style="width:${width}px;display:block">
    <div class="bar bottom" style="height:${device.bottomBar * k}px"><span class="handle" style="${handle}"></span></div>
  </div>
</div>`;
}

const PAGE_CSS = `
@font-face { font-family: Headline; src: url("${FONT}"); font-weight: 700; }
html, body { margin: 0; overflow: hidden; }
body { background: radial-gradient(120% 80% at 50% 0%, ${BRAND.bg2}, ${BRAND.bg}); font-family: Headline, sans-serif; }
.phone { box-sizing: content-box; background: #0A0A0A; box-shadow: 0 0 0 2px #3A3633, 0 40px 80px rgba(0,0,0,.55); }
.screen { overflow: hidden; position: relative; }
.bar { position: relative; display: flex; align-items: center; justify-content: space-between; color: #fff; }
.time { font-family: -apple-system, "SF Pro Text", Roboto, sans-serif; font-weight: 600; }
.icons { display: flex; align-items: center; }
.icons svg { height: 100%; width: auto; fill: currentColor; }
.island, .punch { position: absolute; left: 50%; transform: translateX(-50%); background: #000; border-radius: 999px; }
.handle { position: absolute; left: 50%; transform: translateX(-50%); border-radius: 999px; background: currentColor; opacity: .7; }
.headline { color: ${BRAND.text}; text-align: center; line-height: 1.12; }
.headline .accent { color: ${BRAND.accent}; }
`;

/** Paints each bar in the color of the shot's edge next to it. */
async function sampleBars(page) {
  await page.evaluate(async () => {
    for (const screen of document.querySelectorAll('.screen')) {
      const img = screen.querySelector('img');
      await img.decode();
      const c = document.createElement('canvas');
      c.width = img.naturalWidth;
      c.height = img.naturalHeight;
      const g = c.getContext('2d');
      g.drawImage(img, 0, 0);
      const paint = (bar, y) => {
        const [r, gr, b] = g.getImageData(4, y, 1, 1).data;
        bar.style.background = `rgb(${r},${gr},${b})`;
        bar.style.color = 0.299 * r + 0.587 * gr + 0.114 * b > 150 ? '#111' : '#fff';
      };
      paint(screen.querySelector('.status'), 2);
      paint(screen.querySelector('.bottom'), c.height - 2);
    }
  });
}

/** Renders [html] to [out]; [transparent] leaves out the page background. */
async function render(browser, html, { width, height }, out, { transparent = false } = {}) {
  const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: 1 });
  const bg = transparent ? 'background:transparent;' : '';
  await page.setContent(
    `<!DOCTYPE html><html><head><meta charset="utf-8"><style>${PAGE_CSS}</style></head><body style="${bg}width:${width}px;height:${height}px">${html}</body></html>`,
  );
  await page.evaluate(() => document.fonts.ready);
  await sampleBars(page);
  fs.mkdirSync(path.dirname(out), { recursive: true });
  await page.screenshot({ path: out, omitBackground: transparent });
  await page.close();
  console.log(path.relative(process.cwd(), out));
}

/** A store image: two-line headline on top, the phone below. */
function plate(device, scene, shot) {
  const { width: W, height: H } = device.out;
  const headH = Math.round(H * 0.2);
  const phoneH = H - headH - Math.round(H * 0.035);
  const screenH = (phoneH / (device.height + 18)) * device.height; // minus the bezels
  const screenW = Math.round((screenH / device.height) * device.width);
  const [a, b] = scene.headline.map(escape);
  return `<div class="headline" style="height:${headH}px;display:flex;flex-direction:column;justify-content:center;font-size:${Math.round(W * 0.078)}px;padding-top:${Math.round(H * 0.015)}px">
    <div>${a}</div><div class="accent">${b}</div></div>
  <div style="display:flex;justify-content:center">${phone(device, shot, screenW)}</div>`;
}

/** The README banner and the Play feature graphic: logo, pitch, 3 phones. */
function hero(device, shots, { width, height }) {
  const phoneW = Math.round(height * 0.33);
  const logo = dataUrl(path.join(root, 'docs', 'logo.png'));
  const s = height / 640;
  const phones = shots
    .map(
      (shot, i) =>
        `<div style="position:absolute;left:${i * phoneW * 0.74}px;top:${(i === 1 ? 0 : 0.07) * height}px;z-index:${i === 1 ? 2 : 1}">${phone(device, shot, phoneW)}</div>`,
    )
    .join('');
  return `<div style="display:flex;height:100%;align-items:center;padding-left:${64 * s}px;gap:${40 * s}px;box-sizing:border-box">
    <div style="width:${width * 0.4}px;flex:none">
      <img src="${logo}" style="width:${96 * s}px;border-radius:${22 * s}px">
      <div class="headline" style="text-align:left;font-size:${64 * s}px;margin-top:${18 * s}px">Shannon</div>
      <div class="headline" style="text-align:left;font-size:${30 * s}px;margin-top:${14 * s}px;line-height:1.25">Claude Code on your phone,<br><span class="accent">through cmux on your Mac</span></div>
    </div>
    <div style="position:relative;flex:1;height:100%;margin-top:${height * 0.12}px">${phones}</div>
  </div>`;
}

const browser = await chromium.launch({ channel: 'chrome' });
try {
  for (const device of DEVICES) {
    for (const [i, scene] of SCENES.entries()) {
      const shot = rawShot(device, i, scene);
      if (!fs.existsSync(shot)) throw new Error(`missing ${shot}: run pnpm store:capture`);
      const name = `${String(i + 1).padStart(2, '0')}-${scene.id}.png`;
      if (!readme) {
        await render(
          browser,
          plate(device, scene, shot),
          device.out,
          path.join(here, 'out', device.id, name),
        );
      } else if (device.id === 'play') {
        const w = 560;
        const d = { width: w + 40, height: Math.round((w / device.width) * device.height) + 60 };
        await render(
          browser,
          `<div style="display:flex;justify-content:center;padding-top:16px">${phone(device, shot, w - 18)}</div>`,
          d,
          path.join(root, 'docs', 'screenshots', name),
          // Only the phone and its shadow, on GitHub's light or dark page.
          { transparent: true },
        );
      }
    }
  }
  if (readme) {
    const play = DEVICES.find((d) => d.id === 'play');
    const pick = ['question', 'chat', 'terminal'].map((id) => {
      const i = SCENES.findIndex((s) => s.id === id);
      return rawShot(play, i, SCENES[i]);
    });
    for (const [file, size] of [
      ['banner.png', { width: 1280, height: 640 }],
      ['feature-graphic.png', { width: 1024, height: 500 }],
    ]) {
      await render(browser, hero(play, pick, size), size, path.join(root, 'docs', file));
    }
  }
} finally {
  await browser.close();
}
