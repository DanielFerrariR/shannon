// Store devices: the phone's logical size (dp/pt) at 3x, its status bar and
// bottom bar heights, which compose.mjs draws, and the store image size.
// The app is captured at the size between the two bars.

export const DEVICES = [
  {
    id: 'play',
    label: 'Pixel 9 Pro XL',
    os: 'android',
    width: 448,
    height: 997,
    statusBar: 34,
    bottomBar: 16,
    out: { width: 1344, height: 2992 },
  },
  {
    id: 'apple',
    label: 'iPhone 6.9"',
    os: 'ios',
    width: 440,
    height: 956,
    statusBar: 59,
    bottomBar: 34,
    out: { width: 1320, height: 2868 },
  },
];

export const SCALE = 3;

/** The app's viewport on [device]: the screen between the bars. */
export const appSize = (d) => ({ width: d.width, height: d.height - d.statusBar - d.bottomBar });
