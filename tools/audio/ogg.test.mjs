// The committed sound files carry no encoder or tool tags and are valid
// Ogg streams (node --test tools/audio/ogg.test.mjs).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { cleanVorbis, crcOk, vorbisTags, readPages } from './ogg.mjs';

const AUDIO = join(dirname(fileURLToPath(import.meta.url)), '..', '..', 'godot', 'audio');
const files = ['sfx', 'music'].flatMap(d => readdirSync(join(AUDIO, d)).filter(f => f.endsWith('.ogg')).map(f => join(AUDIO, d, f)));

test('every file is listed in sounds.json', () => {
  const idx = JSON.parse(readFileSync(join(AUDIO, 'sounds.json'), 'utf8'));
  const listed = new Set([...Object.values(idx.banks), ...Object.values(idx.loop), ...Object.values(idx.music), ...Object.values(idx.sting), ...Object.values(idx.cue)].map(e => e.file));
  for (const f of files) assert.ok(listed.has(f.slice(AUDIO.length + 1)), f);
  assert.equal(listed.size, files.length);
});

test('no vendor string, no tags, checksums right', () => {
  for (const f of files) {
    const b = readFileSync(f);
    assert.deepEqual(vorbisTags(b), { vendor: '', tags: [] }, f);
    assert.ok(crcOk(b), f);
    assert.ok(!/Lavf|Lavc|libVorbis|Xiph/.test(b.toString('latin1')), f);
  }
});

test('cleaning is stable', () => {
  const b = readFileSync(files[0]);
  const serial = readPages(b)[0] && b.readUInt32LE(14);
  assert.ok(cleanVorbis(b, serial).equals(b));
});
