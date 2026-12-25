#!/usr/bin/env python3
"""Renders the game's sounds and music into godot/audio/.

    pip install -r tools/audio/requirements.txt
    python3 tools/audio/render.py                    # everything, about a minute
    python3 tools/audio/render.py --only groan,siege # what starts with these names
    python3 tools/audio/render.py --check            # render again and compare with the committed files

Writes sfx/*.ogg, music/*.ogg and the index sounds.json. Needs ffmpeg
with libvorbis and Node (the Ogg headers are emptied by clean.mjs); the
first time it downloads the recordings (field.py, about 230 MB). Every
sound is a function of its name: the same code gives the same files."""
import json
import os
import subprocess
import sys
import tempfile
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from scipy.signal import resample

sys.path.insert(0, str(Path(__file__).parent))
import field  # noqa: E402
from synth import places, recorded, score, sfx  # noqa: E402
from synth.dsp import SR, balance, db, loudness, n_of  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / 'godot' / 'audio'
PEAK = 0.891
GAP = 0.06
LEAD = 4096          # a loop's file starts with the loop's last samples; it loops back past them
Q_SFX, Q_LOOP, Q_MUSIC = 2, 0, 0
OUT_SR = 32000       # rate of the files
BANK = 4.0           # seconds × channels a bank may hold: the web copies the whole file at every start


def rng(name):
    h = 2166136261
    for c in name.encode():
        h = ((h ^ c) * 16777619) & 0xFFFFFFFF
    return np.random.default_rng(h)


def trim(x, floor=4e-4):
    """Drops the silent tail."""
    m = np.max(np.abs(np.atleast_2d(x)), axis=0)
    k = np.nonzero(m > floor * m.max())[0]
    end = min(x.shape[-1], (k[-1] if len(k) else 0) + n_of(.01))
    x = np.array(x[..., :end])
    f = min(end, n_of(.006))
    x[..., -f:] *= np.linspace(1, 0, f)
    return x


def level(x, target, sec=.06):
    return x * db(target - loudness(x, sec))


def to_out(x):
    """To the files' rate, `x` taken as a circle (exact for loops)."""
    x = np.atleast_2d(x)
    return resample(x, round(x.shape[1] * OUT_SR / SR), axis=1)


def encode(x, path, q):
    """Peak-normalised Vorbis; returns the gain that restores the level."""
    peak = float(np.max(np.abs(x))) or 1.0
    pcm = (x * (PEAK / peak)).T.astype('<f4').tobytes()
    path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(OUT_SR), '-ac', str(x.shape[0]), '-i', '-', '-map_metadata', '-1',
                    '-fflags', '+bitexact', '-flags:a', '+bitexact', '-c:a', 'libvorbis', '-q:a', str(q), str(path)], input=pcm, check=True)
    return dict(db=round(20 * np.log10(peak / PEAK), 2), ch=x.shape[0], len=round(x.shape[1] / OUT_SR, 4))


def bank(out, name, parts):
    """Variations back to back, GAP apart, in as many files as BANK asks.
    Returns the banks and, for each part, its [bank, index]."""
    banks, refs, group, size = {}, [], [], 0.0

    def flush():
        b = name if not banks else f'{name}~{len(banks)}'
        ch = max(np.atleast_2d(p).shape[0] for p in group)
        y, at, o = np.zeros((ch, sum(p.shape[-1] + n_of(GAP) for p in group))), [], 0
        for p in group:
            y[:, o:o + p.shape[-1]] = p
            at.append([round(o / SR, 5), round(p.shape[-1] / SR, 5)])
            refs.append([b, len(at) - 1])
            o += p.shape[-1] + n_of(GAP)
        f = f"sfx/{b.replace('.', '_').replace('~', '-')}.ogg"
        banks[b] = dict(file=f, **encode(to_out(y), out / f, Q_SFX), at=at)

    for p in parts:
        s = p.shape[-1] / SR * np.atleast_2d(p).shape[0]
        if group and size + s > BANK:
            flush()
            group, size = [], 0.0
        group.append(p)
        size += s
    flush()
    return banks, refs


def loop_file(out, f, x, q):
    x = to_out(x)
    e = encode(np.concatenate([x[:, -LEAD:], x], axis=1), out / f, q)
    return dict(file=f, **e, loop_offset=round(LEAD / OUT_SR, 6))


# ── Jobs: each returns its piece of the index ────────────────────
def job(a):
    out, kind, name = a
    np.seterr(all='ignore')
    if kind in ('gun', 'reload', 'bank'):
        parts = []                                          # (event, samples)
        if kind == 'gun':
            for sp, n in [('out', sfx.GUN_N[name])] + ([] if name == 'mg' else [('in', sfx.GUN_IN)]):
                for k in range(n):
                    r = rng(f'shot.{name}.{sp}.{k}')
                    parts.append((f'shot.{name}.{sp}', level(recorded.shot(r, name, sp == 'in', k), sfx.SHOT_LOUD[name] + r.uniform(-.6, .6))))
            if name in ('pistol', 'smg', 'mg', 'shotgun', 'hunting', 'sniper'):
                parts += [(f'shotx.{name}', level(recorded.shotx(rng(f'shotx.{name}.{k}'), name), sfx.SHOT_LOUD[name] - 14)) for k in range(sfx.GUN_N[name])]
            name = 'shot.' + name
        elif kind == 'reload':
            name = 'reload.' + name
            for k in range(4):
                parts += [(f'{name}.{i}', level(x, -33)) for i, x in enumerate(recorded.reload_layers(rng(f'{name}.{k}'), name[7:]))]
        else:
            for ev in [e for e in sfx.SOUNDS if bank_of(e) == name]:
                n, fn, lev = sfx.SOUNDS[ev]
                parts += [(ev, level(fn(rng(f'{ev}.{k}'), k), lev)) for k in range(n)]
        banks, refs = bank(out, name, [trim(x) for _, x in parts])
        events = {}
        for (ev, _), ref in zip(parts, refs):
            events.setdefault(ev, {'v': []})['v'].append(ref)
        return dict(banks=banks, events=events)
    if kind == 'loop':
        sec, fn, lev = places.LOOPS[name]
        x = fn(rng('loop.' + name), sec)
        return dict(loop={name: loop_file(out, f'sfx/loop_{name}.ogg', level(x, lev, None), Q_LOOP)})
    fn, lev = {'music': score.MUSIC, 'sting': score.STINGS, 'cue': score.CUES}[kind][name]
    x = level(balance(fn(rng(f'{kind}.{name}'))), lev, None)
    x = squeeze(x)
    f = f"music/{'cue_' if kind == 'cue' else ''}{name.replace('.', '_')}.ogg"
    if kind == 'music':
        return dict(music={name: loop_file(out, f, x, Q_MUSIC)})
    return {kind: {name: dict(file=f, **encode(to_out(x), out / f, Q_MUSIC))}}


def squeeze(x, over=14.0):
    """Holds peaks to `over` dB above the average, so the drums do not
    decide how loud the rest may be."""
    top = np.sqrt(np.mean(x ** 2)) * db(over)
    return np.tanh(x / top) * top


def bank_of(ev):
    return '.'.join(ev.split('.')[:2]) if ev.startswith('chatter.') else ev


def jobs(only):
    J = [('gun', g) for g in recorded.GUN] + [('reload', c) for c in sfx.RELOADS] + [('bank', b) for b in dict.fromkeys(map(bank_of, sfx.SOUNDS))]
    J += [('loop', n) for n in places.LOOPS] + [('music', n) for n in score.MUSIC] + [('sting', n) for n in score.STINGS] + [('cue', n) for n in score.CUES]
    pre = {'gun': 'shot.', 'reload': 'reload.', 'loop': 'loop.', 'cue': 'cue.'}
    if only:
        J = [j for j in J if any((pre.get(j[0], '') + j[1]).startswith(o) for o in only)]
    heavy = {'music': 0, 'cue': 1, 'loop': 2}
    return sorted(J, key=lambda j: heavy.get(j[0], 3))


# Gunshot voice length for the voice gate, and when the layers of a
# reload start: [seconds, fraction of the reload time].
GATE = {'pistol': .17, 'revolver': .3, 'smg': .11, 'rifle': .26, 'ak': .32, 'mg': .24, 'shotgun': .56, 'dbarrel': .68, 'hunting': .4, 'sniper': .44}
RELOAD_AT = {
    'pistol': [[0, 0], [0, .45], [0, .8]], 'revolver': [[0, 0], *[[0, round(.35 + k * .06, 2)] for k in range(6)], [0, .86]],
    'shotgun': [*[[.08, round(k * .175, 3)] for k in range(4)], [0, .78]], 'break': [[0, 0], [0, .4], [0, .55], [0, .85]],
    'bolt': [[0, 0], [0, .5], [0, .78]], 'rifle': [[0, 0], [0, .42], [0, .74]],
}


def render(out, only=None):
    field.ready()
    idx = dict(banks={}, events={}, shot={g: {'gate': v} for g, v in GATE.items()}, reload={c: {'at': a} for c, a in RELOAD_AT.items()}, loop={}, music={}, sting={}, cue={})
    if only and (GAME / 'sounds.json').exists():
        old = json.loads((GAME / 'sounds.json').read_text())
        for k in idx:
            if isinstance(idx[k], dict):
                idx[k] = {**old.get(k, {}), **idx[k]}
    todo = jobs(only)
    files = []
    with Pool(min(4, os.cpu_count() or 1)) as p:
        for i, part in enumerate(p.imap_unordered(job, [(out, *j) for j in todo], 1)):
            for k, v in part.items():
                idx[k].update(v)
                files += [e['file'] for e in v.values() if 'file' in e]
    subprocess.run(['node', str(Path(__file__).parent / 'clean.mjs'), *[str(out / f) for f in files]], check=True)
    for k in ('banks', 'events', 'loop', 'music', 'sting', 'cue'):
        idx[k] = dict(sorted(idx[k].items()))
    (out / 'sounds.json').write_text(json.dumps(idx, separators=(',', ':')) + '\n')
    return idx, files


def pcm(f):
    return np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', str(f), '-f', 'f32le', '-'], capture_output=True, check=True).stdout, '<f4')


def main():
    only = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else None
    if '--check' not in sys.argv:
        idx, files = render(GAME, only)
        if not only:
            keep = {e['file'] for k in ('banks', 'loop', 'music', 'sting', 'cue') for e in idx[k].values()}
            for f in [*GAME.glob('sfx/*.ogg'), *GAME.glob('music/*.ogg')]:
                if str(f.relative_to(GAME)) not in keep:
                    f.unlink()
                    Path(str(f) + '.import').unlink(missing_ok=True)
        size = sum((GAME / f).stat().st_size for f in files)
        print(f'{len(files)} files, {size / 1e6:.2f} MB')
        return
    with tempfile.TemporaryDirectory() as t:
        idx, files = render(Path(t), only)
        bad = 0
        for f in files:
            a, b = pcm(Path(t) / f), pcm(GAME / f) if (GAME / f).exists() else np.zeros(1)
            if len(a) != len(b) or 10 * np.log10(np.sum(b ** 2) / (np.sum((a - b) ** 2) + 1e-20) + 1e-20) < 25:
                print('differs:', f)
                bad += 1
    print('audio files up to date' if not bad else f'{bad} files differ: run tools/audio/render.py')
    sys.exit(bool(bad))


if __name__ == '__main__':
    main()
