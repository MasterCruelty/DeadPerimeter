// Draws one actor with the React painters, large, for side-by-side
// checks against the Godot port (see compare.mjs). Served by the Vite
// dev server: /tools/compare/actors.html?actor=soldier&scale=6&now=0
import { sprite } from '../../src/render/actors/paint.js';
import { rigGeom, standPose, walkPose, paintLeg, paintTorso, paintHead } from '../../src/render/actors/humanoid.js';
import { drawSoldierBody, lookSeed, actorKind, IDLE_FRAMES, WALK_FRAMES } from '../../src/render/actors/people.js';
import { humanLook } from '../../src/render/actors/humanoid.js';

const q = new URLSearchParams(location.search);
const k = Number(q.get('scale') || 6), now = Number(q.get('now') || 0);
const state = q.get('state') || 'idle';
const s = { name: q.get('name') || 'Alpha', id: Number(q.get('id') || 201), weapon: q.get('weapon') || 'rifle', state, facing: 1, walkPhase: 0, ammo: 30 };
if (state === 'aim') { s.state = 'idle'; s.shootAt = now - 200; }
if (state === 'shoot') s.shootAt = now - 40;

// The game caches the body at 1.5 x devicePixelRatio. Warm the cache
// with the same key at this scale so the body is as sharp as the arms,
// which the game draws live.
const seed = lookSeed(s), kind = actorKind(s);
const look = humanLook(kind, seed);
const key = `${kind}|${seed}|`;
const aim = state === 'aim' || state === 'shoot';
const walk = state === 'walk';
const p = walk ? ((now / 300) / (Math.PI * 2)) % 1 : ((now / 900) / (Math.PI * 2)) % 1;
const frame = Math.floor(p * (walk ? WALK_FRAMES : IDLE_FRAMES));
const anim = walk ? 'walk' : aim ? 'aim' : 'idle';
const pose = walk ? walkPose(frame / WALK_FRAMES) : aim ? standPose(frame / IDLE_FRAMES, { lean: 0.13, head: 0.2 }) : standPose(frame / IDLE_FRAMES);
sprite(`h|${key}|${anim}|${frame}`, { w: 70, h: 80, ox: 30, oy: 74 }, T => {
  const G = rigGeom(pose);
  paintLeg(T, G, G.legB, look, true); paintTorso(T, G, look); paintLeg(T, G, G.legF, look, false); paintHead(T, G, look);
}, k / (window.devicePixelRatio || 1));

// Same frame as the Godot renderer: x -40..60, y -80..8.
const c = document.getElementById('c');
c.width = 100 * k; c.height = 88 * k;
const g = c.getContext('2d');
g.setTransform(k, 0, 0, k, 40 * k, 80 * k);
drawSoldierBody(g, s, now);
window.ACTOR_PNG = c.toDataURL('image/png');
