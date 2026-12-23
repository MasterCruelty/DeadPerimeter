// Empties the comment header of the given Ogg files (no vendor string,
// no tags) and gives each a stream serial from its name.
import { readFileSync, writeFileSync } from 'node:fs';
import { basename } from 'node:path';
import { cleanVorbis } from './ogg.mjs';

const hash = s => { let h = 2166136261; for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619); return h >>> 0; };
for (const f of process.argv.slice(2)) writeFileSync(f, cleanVorbis(readFileSync(f), hash(basename(f))));
