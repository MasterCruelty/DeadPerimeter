#!/usr/bin/env node
// Side-by-side check of an actor drawn by the React painters and by the
// Godot port, at the same scale and frame.
//
//   node tools/compare/compare.mjs [--out dir] [--scale 6] [--state idle]
//        [--weapon rifle] [--name Alpha] [--id 201] [--now 0]
//
// Writes <out>/react.png, <out>/godot.png and <out>/side-by-side.png
// (React left, Godot right). Needs Playwright with Chromium (PLAYWRIGHT
// and CHROMIUM env vars override where they are) and godot on PATH.
import { createServer } from 'vite';
import { execFileSync } from 'node:child_process';
import { mkdirSync, writeFileSync, readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || '/opt/node-tools/node_modules/playwright');

const opt = { out: 'compare-out', scale: '6', state: 'idle', weapon: 'rifle', name: 'Alpha', id: '201', now: '0' };
const argv = process.argv.slice(2);
for (let i = 0; i < argv.length - 1; i++) if (argv[i].startsWith('--')) opt[argv[i].slice(2)] = argv[i + 1];
const out = resolve(opt.out);
mkdirSync(out, { recursive: true });

// Godot side (no GPU needed: the painter rasterises on the CPU).
const godotPng = join(out, 'godot.png');
execFileSync('godot', ['--headless', '--path', join(ROOT, 'godot'), '-s', 'res://tools/render_actor.gd', '--',
  '--out', godotPng, '--scale', opt.scale, '--state', opt.state, '--weapon', opt.weapon, '--name', opt.name, '--id', opt.id, '--now', opt.now],
  { stdio: 'inherit' });

// React side, through the Vite dev server.
const server = await createServer({ root: ROOT, logLevel: 'error', server: { port: 0, host: '127.0.0.1' } });
await server.listen();
const url = server.resolvedUrls.local[0];
const browser = await chromium.launch({ executablePath: process.env.CHROMIUM || '/opt/pw-browsers/chromium' });
try {
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  page.on('pageerror', e => console.error('page error:', e.message));
  const qs = new URLSearchParams({ scale: opt.scale, state: opt.state, weapon: opt.weapon, name: opt.name, id: opt.id, now: opt.now });
  await page.goto(`${url}tools/compare/actors.html?${qs}`);
  await page.waitForFunction(() => window.ACTOR_PNG, null, { timeout: 30000 });
  const react = await page.evaluate(() => window.ACTOR_PNG);
  writeFileSync(join(out, 'react.png'), Buffer.from(react.split(',')[1], 'base64'));

  // Montage on a neutral backdrop, labelled.
  const godot = 'data:image/png;base64,' + readFileSync(godotPng).toString('base64');
  const both = await page.evaluate(async ([a, b]) => {
    const load = src => new Promise(r => { const i = new Image(); i.onload = () => r(i); i.src = src; });
    const [ia, ib] = await Promise.all([load(a), load(b)]);
    const pad = 24, top = 36;
    const c = document.createElement('canvas');
    c.width = ia.width + ib.width + pad * 3; c.height = Math.max(ia.height, ib.height) + top + pad;
    const g = c.getContext('2d');
    g.fillStyle = '#2b2d2a'; g.fillRect(0, 0, c.width, c.height);
    g.fillStyle = '#d8e0d0'; g.font = 'bold 20px monospace';
    g.fillText('React', pad, 26); g.fillText('Godot', ia.width + pad * 2, 26);
    g.drawImage(ia, pad, top); g.drawImage(ib, ia.width + pad * 2, top);
    return c.toDataURL('image/png');
  }, [react, godot]);
  writeFileSync(join(out, 'side-by-side.png'), Buffer.from(both.split(',')[1], 'base64'));
  console.log(`wrote ${join(out, 'side-by-side.png')}`);
} finally {
  await browser.close();
  await server.close();
}
