#!/usr/bin/env node
// Converts the game's dictionaries (src/i18n) into the data file the
// Godot build reads (godot/i18n/translations.json), so the text stays
// single-source while both builds exist.
//
//   node tools/i18n-to-godot.mjs           write the file
//   node tools/i18n-to-godot.mjs --check   exit 1 if the file is stale
//
// The output keeps the semantics of src/i18n/index.js: English text is
// the key, `{name}` placeholders, and `ctx|Word` keys whose context is
// dropped when no translation exists. Keys are sorted so the file only
// changes when a translation changes.
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
export const OUT = join(ROOT, 'godot', 'i18n', 'translations.json');

const sorted = obj => Object.fromEntries(Object.keys(obj).sort().map(k => [k, obj[k]]));

// Builds the data from a source folder laid out like src/i18n: an
// index.js exporting LANGS, and <lang>/index.js default-exporting the
// dictionary of every language other than English.
export async function build(srcDir = join(ROOT, 'src', 'i18n')) {
  const { LANGS } = await import(pathToFileURL(join(srcDir, 'index.js')).href);
  const dicts = {};
  for (const l of LANGS) {
    if (l.id === 'en') continue;
    const file = join(srcDir, l.id, 'index.js');
    if (!existsSync(file)) throw new Error(`missing dictionary ${relative(ROOT, file)}`);
    const d = (await import(pathToFileURL(file).href)).default;
    for (const [k, v] of Object.entries(d)) {
      if (typeof v !== 'string') throw new Error(`${l.id}: "${k}" is not a string`);
    }
    dicts[l.id] = sorted(d);
  }
  return {
    format: 1,
    langs: LANGS.map(l => ({ id: l.id, label: l.label, speech: l.speech })),
    dicts,
  };
}

export const serialize = data => JSON.stringify(data, null, 1) + '\n';

async function main() {
  const check = process.argv.includes('--check');
  const text = serialize(await build());
  if (check) {
    const cur = existsSync(OUT) ? readFileSync(OUT, 'utf8') : '';
    if (cur !== text) {
      console.error(`${relative(ROOT, OUT)} is stale: run node tools/i18n-to-godot.mjs`);
      process.exit(1);
    }
    console.log(`${relative(ROOT, OUT)} is up to date`);
    return;
  }
  writeFileSync(OUT, text);
  const n = Object.values(JSON.parse(text).dicts).map(d => Object.keys(d).length);
  console.log(`wrote ${relative(ROOT, OUT)} (${n.join(', ')} keys)`);
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) await main();
