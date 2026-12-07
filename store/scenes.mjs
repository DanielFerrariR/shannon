// The store screenshots: what each shows, its headline, and how to get there
// in the web build running against the mock Mac (ADR-0012). Steps get the
// Playwright page and the viewport's logical size; taps are by position,
// because Flutter web draws on a canvas.

import { IDS } from '../mock/world.mjs';

/** Taps the composer and types [text] into it. */
async function typeInComposer(page, { width, height }, text) {
  await page.mouse.click(width / 2, height - 40);
  await page.waitForTimeout(400);
  await page.keyboard.type(text, { delay: 60 });
}

export const SCENES = [
  {
    id: 'chat',
    headline: ['Claude Code', 'on your phone'],
    ws: IDS.wsSync,
    surface: IDS.claudeSync,
  },
  {
    id: 'question',
    headline: ['Claude asks,', 'you tap'],
    ws: IDS.wsPush,
    surface: IDS.claudePush,
  },
  {
    id: 'commands',
    headline: ['Slash commands', 'and @ files'],
    ws: IDS.wsSync,
    surface: IDS.claudeSync,
    act: (page, size) => typeInComposer(page, size, '/'),
  },
  {
    id: 'sidebar',
    headline: ['Every workspace,', 'at a glance'],
    ws: IDS.wsSync,
    surface: IDS.claudeSync,
    act: async (page) => {
      await page.mouse.click(28, 28);
      await page.waitForTimeout(800);
    },
  },
  {
    id: 'terminal',
    headline: ['Real terminals,', 'sized for the phone'],
    ws: IDS.wsSync,
    surface: IDS.testsSync,
  },
  {
    id: 'markdown',
    headline: ['Read the plan', 'as a page'],
    ws: IDS.wsSync,
    surface: IDS.planSync,
  },
  {
    id: 'light',
    headline: ['Your cmux theme,', 'light or dark'],
    ws: IDS.wsSite,
    surface: IDS.claudeSite,
    theme: 'light',
  },
  {
    id: 'pairing',
    headline: ['Only your Mac,', 'over Tailscale'],
    unpaired: true,
  },
];
