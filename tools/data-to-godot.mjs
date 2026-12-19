#!/usr/bin/env node
// Converts the game's data tables (src/data/*.js) into GDScript constant
// files for the Godot build (godot/data/tables/*.gd), so the numbers stay
// single-source while both builds exist.
//
//   node tools/data-to-godot.mjs           write the files
//   node tools/data-to-godot.mjs --check   exit 1 if a file is stale
//
// Every exported value that is not a function becomes a `const` with the
// same name. Functions are ported by hand in godot/data/d_<module>.gd,
// which extends the generated file (so `DWeapons.WPN` and
// `DWeapons.wbase()` sit side by side). A Set becomes an Array, Infinity
// becomes INF. Object keys keep their order.
import { readFileSync, writeFileSync, existsSync, readdirSync, mkdirSync } from 'node:fs';
import { dirname, join, basename } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const SRC = join(ROOT, 'src', 'data');
const OUT = join(ROOT, 'godot', 'data', 'tables');

const snake = s => s.replace(/([a-z0-9])([A-Z])/g, '$1_$2').toLowerCase();

function num(v) {
  if (v === Infinity) return 'INF';
  if (v === -Infinity) return '-INF';
  if (Number.isInteger(v)) return String(v);
  const s = String(v);
  return s.includes('.') || s.includes('e') ? s : s + '.0';
}

const str = s => JSON.stringify(s);

function lit(v, ind, path) {
  const pad = '\t'.repeat(ind + 1), end = '\t'.repeat(ind);
  if (v === null || v === undefined) return 'null';
  if (typeof v === 'number') return num(v);
  if (typeof v === 'string') return str(v);
  if (typeof v === 'boolean') return v ? 'true' : 'false';
  if (typeof v === 'function') throw new Error(`${path}: functions inside data are not converted`);
  if (v instanceof Set) v = [...v];
  if (Array.isArray(v)) {
    if (v.length === 0) return '[]';
    const items = v.map((x, i) => lit(x, ind + 1, `${path}[${i}]`));
    const one = `[${items.join(', ')}]`;
    if (one.length <= 100 && !one.includes('\n')) return one;
    return `[\n${items.map(x => pad + x).join(',\n')},\n${end}]`;
  }
  const keys = Object.keys(v);
  if (keys.length === 0) return '{}';
  const items = keys.map(k => `${str(k)}: ${lit(v[k], ind + 1, `${path}.${k}`)}`);
  const one = `{${items.join(', ')}}`;
  if (one.length <= 100 && !one.includes('\n')) return one;
  return `{\n${items.map(x => pad + x).join(',\n')},\n${end}}`;
}

export async function build() {
  const out = {};
  for (const f of readdirSync(SRC).filter(f => f.endsWith('.js')).sort()) {
    const mod = await import(pathToFileURL(join(SRC, f)).href);
    const name = snake(basename(f, '.js'));
    const consts = [], fns = [];
    for (const [k, v] of Object.entries(mod)) {
      if (typeof v === 'function') { fns.push(k); continue; }
      consts.push(`const ${k} = ${lit(v, 0, k)}`);
    }
    out[`${name}.gd`] = [
      `# Generated from src/data/${f} by tools/data-to-godot.mjs — do not edit.`,
      `# Functions (${fns.join(', ') || 'none'}) are ported in data/d_${name}.gd.`,
      '',
      ...consts, '',
    ].join('\n');
  }
  return out;
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const files = await build();
  const check = process.argv.includes('--check');
  let stale = 0;
  if (!check) mkdirSync(OUT, { recursive: true });
  for (const [f, text] of Object.entries(files)) {
    const p = join(OUT, f);
    const cur = existsSync(p) ? readFileSync(p, 'utf8') : null;
    if (cur === text) continue;
    if (check) { console.error(`stale: godot/data/tables/${f} (run npm run data:godot)`); stale++; }
    else { writeFileSync(p, text); console.log(`wrote godot/data/tables/${f}`); }
  }
  process.exit(stale ? 1 : 0);
}
