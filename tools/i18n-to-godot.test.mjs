// Tests of the dictionary converter: node --test tools/
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, writeFileSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { build, serialize, OUT } from './i18n-to-godot.mjs';

function fixture(dict) {
  const dir = mkdtempSync(join(tmpdir(), 'i18n-'));
  writeFileSync(join(dir, 'index.js'), `export const LANGS = [
  { id: 'en', label: 'English', flag: 'x', speech: 'en' },
  { id: 'it', label: 'Italiano', flag: 'y', speech: 'it' },
];\n`);
  mkdirSync(join(dir, 'it'));
  writeFileSync(join(dir, 'it', 'index.js'), `export default ${JSON.stringify(dict)};\n`);
  return dir;
}

test('keeps keys, placeholders and context keys, sorted', async () => {
  const data = await build(fixture({ 'Wave {n}/{max}': 'Ondata {n}/{max}', 'ammo|LOW': 'SCARSE', 'BEGIN': 'INIZIA' }));
  assert.equal(data.format, 1);
  assert.deepEqual(data.langs, [{ id: 'en', label: 'English', speech: 'en' }, { id: 'it', label: 'Italiano', speech: 'it' }]);
  assert.deepEqual(Object.keys(data.dicts.it), ['BEGIN', 'Wave {n}/{max}', 'ammo|LOW']);
  assert.equal(data.dicts.it['Wave {n}/{max}'], 'Ondata {n}/{max}');
  assert.equal(data.dicts.it['ammo|LOW'], 'SCARSE');
  assert.equal(data.dicts.en, undefined, 'English is the key, no dictionary');
});

test('output is stable', async () => {
  const dir = fixture({ b: '2', a: '1' });
  assert.equal(serialize(await build(dir)), serialize(await build(dir)));
});

test('rejects values that are not strings', async () => {
  await assert.rejects(build(fixture({ a: 1 })), /not a string/);
});

test('the committed file matches src/i18n', async () => {
  assert.equal(readFileSync(OUT, 'utf8'), serialize(await build()),
    'run node tools/i18n-to-godot.mjs');
});
