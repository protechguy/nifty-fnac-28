// Checks for the 3D demo (docs/demo/FNAC-28-demo.html).
// The page exposes its state as window.fnac: S (screen), SET (settings), sim (readings), statusText().
// Other names used inside evaluate() (meshes, project, pz, ...) are globals of the page's own script.
import { test as base, expect } from '@playwright/test';

const DEMO = new URL('../../docs/demo/FNAC-28-demo.html', import.meta.url).href;
const ROOT = new URL('../../docs/index.html', import.meta.url).href;
const KEYS = { '<': 'ArrowLeft', '>': 'ArrowRight', O: 'Enter' };

class Demo {
  constructor(page) { this.page = page; }

  async open() {
    await this.page.goto(DEMO);
    await this.shows('Demo · Simplified');
  }

  // Tap the three buttons in order: '<' previous, 'O' OK, '>' next.
  async tap(sequence) {
    for (const c of sequence) {
      await this.page.keyboard.down(KEYS[c]);
      await this.page.waitForTimeout(40);
      await this.page.keyboard.up(KEYS[c]);
      await this.page.waitForTimeout(60);
    }
  }

  // Long press. The demo counts a press as long after 720 ms.
  async hold(c, ms = 1000) {
    await this.page.keyboard.down(KEYS[c]);
    await this.page.waitForTimeout(ms);
    await this.page.keyboard.up(KEYS[c]);
    await this.page.waitForTimeout(80);
  }

  // Wait until the status line equals a string or matches a pattern.
  async shows(expected, message) {
    const status = expect.poll(() => this.page.evaluate(() => window.fnac.statusText()), message);
    await (expected instanceof RegExp ? status.toMatch(expected) : status.toBe(expected));
  }

  volts() { return this.page.evaluate(() => window.fnac.sim.v); }

  // Wait for a view change to finish.
  async settled() { await expect.poll(() => this.page.evaluate(() => anim === null)).toBe(true); }
}

// Every test also fails on a console error, an uncaught exception or any network request.
const test = base.extend({
  demo: async ({ page }, use) => {
    const problems = [];
    page.on('console', m => { if (m.type() === 'error') problems.push(`console: ${m.text()}`); });
    page.on('pageerror', e => problems.push(`exception: ${e.message}`));
    page.on('request', r => { if (!/^(file|data|blob):/.test(r.url())) problems.push(`network: ${r.url()}`); });
    await use(new Demo(page));
    expect(problems, 'no errors and no network requests').toEqual([]);
  },
});

test('starts up', async ({ page, demo }) => {
  await page.goto(DEMO);
  expect(await page.evaluate(() => window.fnac.statusText()), 'boot splash shows first').toContain('Starting');
  await demo.shows('Demo · Simplified', 'starts on the Simplified page');
  expect(await page.evaluate(() => window.fnac.gl), 'WebGL in use').toBeTruthy();
  await expect(page.locator('html'), 'dark theme from system').toHaveClass(/dark/);
  const vertices = await page.evaluate(() => meshes.reduce((n, m) => n + m.verts.length / 8, 0));
  expect(vertices, 'mesh indices fit 16 bits').toBeLessThan(65536);
});

test('site root forwards to the demo', async ({ page, demo }) => {
  await page.goto(ROOT);
  await expect(page).toHaveURL(DEMO);
  await demo.shows('Demo · Simplified');
});

test('main pages', async ({ page, demo }) => {
  await demo.open();
  await demo.tap('O');
  await demo.shows(/Flipped/, 'OK flips the Simplified reading');
  await demo.tap('O>');
  await demo.shows(/^Demo · Monitoring · Group 1/, 'next goes to Monitoring');
  await page.keyboard.down(KEYS['>']);
  await demo.shows(/Group 2/, 'hold next switches timing group before it is released');
  await page.keyboard.up(KEYS['>']);
  await page.waitForTimeout(80);
  await demo.shows(/Group 2/, 'and releasing it does nothing more');
  await expect.poll(() => page.evaluate(() => window.fnac.S.groups[2].t), 'group 2 is timing').toBeGreaterThan(1);
  await demo.hold('O');
  expect(await page.evaluate(() => window.fnac.S.groups[2].t), 'hold OK resets the group').toBeLessThan(0.9);
  await demo.tap('>');
  await demo.shows(/Waveform · U \/ I curve/, 'next goes to Waveform');

  // Screen readers announce the status line, so it must not change while the curve moves.
  await page.waitForTimeout(500);
  await page.evaluate(() => {
    window.statusChanges = 0;
    new MutationObserver(() => window.statusChanges++)
      .observe(document.getElementById('status'), { childList: true, characterData: true, subtree: true });
  });
  await page.waitForTimeout(2500);
  expect(await page.evaluate(() => window.statusChanges), 'status line stays quiet while the curve runs').toBe(0);

  await demo.tap('O');
  await demo.shows(/Paused/, 'OK pauses the curve');
  await demo.tap('O');
  await demo.hold('O');
  await demo.shows(/P curve/, 'hold OK switches the waveform mode');
  const timeBase = () => page.evaluate(() => window.fnac.S.tb);
  await demo.hold('>');
  expect(await timeBase(), 'hold next raises the time base').toBe(4);
  await demo.hold('<');
  await demo.hold('<');
  expect(await timeBase(), 'hold previous lowers the time base').toBe(2);
  await demo.tap('>');
  await demo.shows('Demo · Application', 'next goes to Application');
});

// Application page > Fast charge > accept the warning.
async function openFastCharge(demo) {
  await demo.open();
  await demo.tap('>>>O');
  await demo.shows('Demo · Application · Fast charge', 'OK selects an application');
  await demo.tap('O');
  await demo.shows(/Warning/, 'Fast charge shows the warning');
  await demo.tap('O');
  await demo.shows(/Automatic Detection/, 'OK accepts into the protocol list');
}

test('fast charge triggers', async ({ page, demo }) => {
  await openFastCharge(demo);
  await demo.tap('>O');
  await demo.shows('Demo · QC2.0 · Wait', 'QC2.0 opens in Wait');
  await demo.tap('>>');
  await demo.shows('Demo · QC2.0 · 9 V', 'next twice triggers 9 V');
  await expect.poll(() => demo.volts(), 'readings follow the trigger').toBeGreaterThan(8.8);
  expect(await demo.volts()).toBeLessThan(9.1);
  await demo.hold('O');
  await demo.shows(/QC2\.0 5V/, 'hold OK leaves the trigger page');
  await expect.poll(() => demo.volts(), 'voltage returns to 5 V after leaving').toBeLessThan(5.2);

  await demo.tap('>O>');
  await demo.shows(/5\.0 V$/, 'QC3.0 starts at 5.0 V');
  await demo.tap('>');
  await demo.shows(/5\.2 V$/, 'next adds 0.2 V');
  await demo.hold('>', 1500);
  expect(await page.evaluate(() => window.fnac.S.trig.sel), 'hold next raises quickly').toBeGreaterThanOrEqual(6.5);
  await demo.hold('O');

  await demo.tap('>>O>');
  await demo.shows(/No response/, 'SCP gets no response from the demo charger');
});

test('fast charge detection and SVOOC', async ({ demo }) => {
  await openFastCharge(demo);
  await demo.tap('O');
  await demo.shows(/Testing/, 'automatic detection runs');
  await demo.tap('<O');
  await demo.shows(/Testing/, 'buttons are ignored while detecting');
  await demo.shows(/Finished/, 'detection finishes');
  await demo.hold('O');
  await demo.tap('<<O');
  await demo.shows('Demo · SVOOC 1.0 · No response', 'SVOOC 1.0 page');
  await demo.tap('O');
  await demo.shows(/SVOOC 1\.0/, 'OK leaves SVOOC');
  await demo.hold('O');
  await demo.shows(/^Demo · Application/, 'hold OK leaves Fast charge');
});

test('toolbox', async ({ page, demo }) => {
  await demo.open();
  await demo.tap('>>>O>');
  await demo.shows(/Toolbox$/, 'next moves the app selection');
  await demo.tap('O');
  await demo.shows(/Toolbox · Cable Resistance/, 'Toolbox opens');
  await demo.tap('O');
  await demo.shows('Demo · Cable resistance', 'Cable resistance opens');
  await page.waitForTimeout(800);
  await demo.tap('O');
  await page.waitForTimeout(2500);
  const ohms = await page.evaluate(() => (window.fnac.S.cable.v - window.fnac.sim.v) / window.fnac.sim.i);
  expect(ohms, 'cable resistance is about 0.12 Ω').toBeGreaterThan(0.1);
  expect(ohms, 'cable resistance is about 0.12 Ω').toBeLessThan(0.14);
  await demo.hold('O');
  await demo.tap('>>>O<');
  await demo.shows(/On$/, 'Soft APPLE 2.4A turns on');
});

test('settings', async ({ page, demo }) => {
  const settings = () => page.evaluate(() => ({ unit: window.fnac.SET.unit, bright: window.fnac.SET.bright }));
  await demo.open();
  await demo.tap('>>>O>>');
  await demo.shows(/Settings$/);
  await demo.tap('O');
  await demo.shows(/Settings · System Settings/, 'Settings opens');
  await demo.tap('OO');
  await demo.shows(/Display bright \(editing\)/, 'editing display brightness');
  await demo.hold('<', 1500);
  expect((await settings()).bright, 'hold previous dims quickly').toBeLessThanOrEqual(74);
  await demo.tap('O>>>O>O');
  expect((await settings()).unit, 'temperature switches to °F').toBe('F');
  await demo.hold('O');
  await demo.tap('>O');
  await demo.shows('Demo · Factory reset', 'factory reset asks first');
  await demo.tap('O');
  await expect.poll(settings, 'factory reset restores settings').toEqual({ unit: 'C', bright: 80 });
  await demo.shows(/^Demo · Settings/, 'returns to Settings after the reset');
});

test('mouse: labels, 3D buttons and reset', async ({ page, demo }) => {
  await demo.open();
  await page.locator('.pin', { hasText: 'Next' }).click();
  await demo.shows(/^Demo · Monitoring/, 'clicking the Next label presses next');

  // pins[1..3] are the previous, OK and next buttons; pins[n].slice(0, 3) is a point on the cap.
  const point = n => page.evaluate(i => project(pins[i].slice(0, 3)), n);
  await page.mouse.move(...await point(2));
  await expect(page.locator('#tip'), 'hovering the 3D OK button explains it').toContainText('Reset the current timing group');
  await page.mouse.click(...await point(1));
  await demo.shows('Demo · Simplified', 'clicking the 3D previous button goes back a page');

  await demo.tap('>');
  await demo.shows(/^Demo · Monitoring/);
  await page.keyboard.press('r');
  await demo.shows('Demo · Simplified', 'R resets the demo');
});

test('help and theme', async ({ page, demo }) => {
  await demo.open();
  await page.locator('#about').click();
  const help = page.locator('#help');
  await expect(help, 'help dialog opens').toBeVisible();
  await expect(help.locator('a[href$="nifty-fnac-28/blob/main/FNAC-28-manual-v1.0.pdf"]'), 'links to the repo copy of the manual').toHaveCount(1);
  await expect(help, 'keeps the 16 V limit for the PC port').toContainText('16 V or less on the USB-C power/PC port');
  await expect(help, 'says it is unofficial').toContainText('not affiliated with FNIRSI');
  await page.keyboard.press('Escape');
  await expect(help).toBeHidden();
  await page.locator('#theme').click();
  await expect(page.locator('html'), 'theme button switches to light').not.toHaveClass(/dark/);
});

test('buy link', async ({ page, context, demo }) => {
  await context.route(/^https:/, route => route.abort());
  await demo.open();
  const buy = page.locator('#buy');
  await expect(buy, 'says it is a paid link').toContainText('paid link');
  await expect(buy, 'is marked as sponsored').toHaveAttribute('rel', /sponsored/);
  await expect(page.locator('#help'), 'help has the affiliate disclosure').toContainText('As an Amazon Associate I earn from qualifying purchases');
  await page.keyboard.press('Tab');
  await buy.focus();
  const popup = page.waitForEvent('popup');
  await page.keyboard.press('Enter');
  await popup;
  await demo.shows('Demo · Simplified', 'Enter opens the link instead of pressing OK');
});

test('model matches the real unit', async ({ page, demo }) => {
  await demo.open();
  // Part 8 is the USB-A output. The back of the case is -z.
  const depth = await page.evaluate(() => {
    const lowest = m => Math.min(...meshes.filter(o => o.id === 8 && o.m === m).flatMap(o => o.verts.filter((_, i) => i % 8 === 2)));
    return { tongue: lowest(green), contacts: lowest(gold) };
  });
  expect(depth.contacts, 'USB-A output contacts face the back').toBeLessThan(depth.tongue);

  await page.keyboard.press('5');
  await demo.settled();
  expect(await page.evaluate(() => pz), 'Back view stands upright').toBeCloseTo(Math.PI / 2, 2);
  const ends = await page.evaluate(() => ({ usbA: project([-33, 0, 0]), usbC: project([31, 0, 0]) }));
  expect(ends.usbA[1], 'USB-A plug is on top').toBeLessThan(ends.usbC[1]);
  const nav = await page.locator('#nav').boundingBox();
  expect(ends.usbA[1], 'clears the top edge').toBeGreaterThan(40);
  expect(ends.usbC[1], 'clears the view bar').toBeLessThan(nav.y);

  const angles = () => page.evaluate(() => [px, py]);
  const before = await angles();
  await page.mouse.move(640, 380);
  await page.mouse.down();
  await page.mouse.move(740, 380, { steps: 5 });
  await page.mouse.up();
  const after = await angles();
  expect(Math.abs(after[0] - before[0]), 'dragging right turns the upright unit').toBeGreaterThan(0.1);
  expect(Math.abs(after[1] - before[1]), 'without tipping it').toBeLessThan(0.05);

  await page.keyboard.press('1');
  await demo.settled();
  expect(await page.evaluate(() => pz), 'Overview lies flat again').toBeCloseTo(0, 2);

  await page.locator('#silver').click();
  await expect(page.locator('#finish')).toHaveText('Silver');
  const colors = await page.evaluate(() => ({ case: body.col[0], back: cover.col[0] }));
  expect(colors.case, 'silver finish lightens the case').toBeGreaterThan(0.7);
  expect(colors.back, 'back cover stays black').toBeLessThan(0.3);
  await page.locator('#black').click();
  await expect(page.locator('#finish')).toHaveText('Black');
});

test.describe('light system theme with reduced motion', () => {
  test.use({ colorScheme: 'light', contextOptions: { reducedMotion: 'reduce' } });
  test('follows both', async ({ page, demo }) => {
    await demo.open();
    await expect(page.locator('html'), 'light theme from system').not.toHaveClass(/dark/);
    const animated = await page.evaluate(() => { document.querySelector('[data-view="2"]').click(); return anim !== null; });
    expect(animated, 'views change without animating').toBe(false);
  });
});

test.describe('phone', () => {
  test.use({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true });
  test('layout and touch', async ({ page, demo }) => {
    await demo.open();
    const nav = await page.locator('#nav').boundingBox();
    expect(nav.x, 'view bar fits').toBeGreaterThanOrEqual(0);
    expect(nav.x + nav.width, 'view bar fits').toBeLessThanOrEqual(390);
    await page.locator('.pin', { hasText: 'OK' }).tap();
    await demo.shows(/Flipped/, 'tapping a label presses the button');
  });
});

test('works without WebGL', async ({ page, demo }) => {
  await page.addInitScript(() => {
    const getContext = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function (type, ...rest) {
      return /webgl/.test(type) ? null : getContext.call(this, type, ...rest);
    };
  });
  await demo.open();
  expect(await page.evaluate(() => window.fnac.gl), '2D fallback runs').toBeFalsy();
  await demo.tap('>');
  await demo.shows(/^Demo · Monitoring/, '2D fallback still takes keys');
});
