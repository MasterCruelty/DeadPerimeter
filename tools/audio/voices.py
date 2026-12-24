#!/usr/bin/env python3
"""Records the radio voices into godot/audio/voices/ with Piper, a speech
synthesizer that runs on this computer.

    pip install -r tools/audio/requirements-voices.txt
    python3 tools/audio/voices.py            # records what is new, rewrites the files
    python3 tools/audio/voices.py --offline  # the same, with voices already downloaded

Needs Godot, ffmpeg with libvorbis and Node. The lines come from the game
(godot/tools/voice_list.gd), the voice models (about 900 MB) from the
Piper catalogue. Each line is said several times and the take a
speech recognizer understands best is kept. Models and takes stay in
tools/audio/.voices/, so only new lines are said again; Piper draws its
own random numbers, so a line said again is never quite the same."""
import difflib
import hashlib
import json
import os
import re
import subprocess
import sys
import urllib.request
from fractions import Fraction
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import pyworld
from scipy.signal import butter, resample_poly, sosfilt, sosfiltfilt

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAME = ROOT / 'godot' / 'audio'
STORE = HERE / '.voices'
CATALOGUE = 'https://huggingface.co/rhasspy/piper-voices/resolve/main/'
SR = 16000            # a radio carries nothing above 4 kHz
TAKES = 4             # twice as many for a few words, which are harder to catch
GOOD = .93            # a take this well understood is kept at once
BANK = 40.0           # seconds in a file
GAP = .06
PEAK = .891
LOUD = -21.0          # dB of the loudest 300 ms

# How a line is said (godot/tools/voice_list.gd gives each its mood):
#   tone    semitones over the voice's own pitch
#   melody  how far the voice goes up and down (1: as Piper reads it)
#   pace    length of the speech
#   push    dB between the top and the bottom of the voice: a shout is
#           bright, a tired voice is dull
#   slope   semitones gained (+) or lost (-) from the first word to the last
#   shake   semitones of tremor
#   breath  air in the voice, 0-1
#   loud    dB
MOODS = {
    'calm':  dict(tone=0, melody=1.0, pace=1.0, push=0, slope=0, shake=0, breath=0, loud=0),
    'flat':  dict(tone=-.7, melody=.6, pace=1.03, push=0, slope=0, shake=0, breath=0, loud=0),
    'cold':  dict(tone=-1.5, melody=.75, pace=1.14, push=-2, slope=-1, shake=0, breath=.08, loud=0),
    'bark':  dict(tone=2.0, melody=1.2, pace=.92, push=4, slope=-.5, shake=0, breath=0, loud=1),
    'alarm': dict(tone=3.2, melody=1.3, pace=.88, push=5, slope=.5, shake=0, breath=0, loud=1.5),
    'shout': dict(tone=5.0, melody=1.35, pace=.9, push=8, slope=0, shake=0, breath=0, loud=2.5),
    'hurt':  dict(tone=3.5, melody=1.45, pace=1.08, push=4, slope=-4, shake=.5, breath=.25, loud=1.5),
    'grim':  dict(tone=-2.2, melody=.65, pace=1.18, push=-5, slope=-2, shake=.12, breath=.15, loud=-2),
    'glad':  dict(tone=2.2, melody=1.45, pace=.97, push=2, slope=1, shake=0, breath=0, loud=.5),
}

# Voice of the game -> (model, tone, pace, drive). Tone moves pitch and
# throat together (below 1: a bigger man); pace is the length of the
# speech; drive is how hard the radio is pushed.
CAST = {
    'en': {
        'reyes': ('en_US-ljspeech-high', 1.0, 1.0, 1.4),
        'hale': ('en_US-john-medium', .94, 1.02, 2.0),
        'jun': ('en_US-bryce-medium', 1.06, .95, 1.6),
        'voss': ('en_GB-cori-high', .93, 1.06, 2.4),
        'command': ('en_US-norman-medium', .97, 1.06, 2.8),
        'm1': ('en_US-joe-medium', 1.0, .96, 2.0),
        'm2': ('en_US-mike-medium', 1.0, .96, 2.0),
        'm3': ('en_US-bryce-medium', .95, .94, 2.0),
        'f1': ('en_US-kristin-medium', 1.0, .96, 2.0),
        'f2': ('en_US-kathleen-medium', 1.05, .96, 2.0),
    },
    # One free Italian man in the catalogue: he plays them all.
    'it': {
        'reyes': ('it_IT-paola-medium', 1.0, 1.0, 1.4),
        'hale': ('it_IT-riccardo-x_low', .88, 1.1, 2.0),
        'jun': ('it_IT-riccardo-x_low', 1.1, 1.02, 1.6),
        'voss': ('it_IT-serena-high', .91, 1.08, 2.4),
        'command': ('it_IT-riccardo-x_low', .78, 1.14, 2.8),
        'm1': ('it_IT-riccardo-x_low', .82, 1.04, 2.0),
        'm2': ('it_IT-riccardo-x_low', .93, 1.0, 2.0),
        'm3': ('it_IT-riccardo-x_low', 1.04, 1.0, 2.0),
        'f1': ('it_IT-serena-high', 1.03, .98, 2.0),
        'f2': ('it_IT-paola-medium', 1.08, .98, 2.0),
    },
}
# What is written one way and said another.
SAY = {
    'en': [('0451', 'zero four five one'), ('RTB', 'are tee bee'), (r'\bLZ\b', 'ell zee'), ('SOS', 'ess oh ess'), ('civvies', 'sivvies'), ('Highway 17', 'Highway seventeen'), ('Reyes', 'Rayes')],
    'it': [('0451', 'zero quattro cinque uno'), (r'\bLZ\b', 'elle zeta')],
}


def say(text, lang):
    for a, b in SAY[lang]:
        text = re.sub(a, b, text)
    text = text.replace('—', ',').replace('…', '... ').strip(' .') + ('' if text[-1] in '!?' else '.')
    return ' '.join(w.capitalize() if w.isupper() and len(w) > 1 and '.' not in w else w for w in text.split())


def plain(s):
    return re.sub(r'[^\w ]', '', s.lower().replace('-', ' ')).strip()


def models(offline):
    need = {m for c in CAST.values() for m, *_ in c.values()}
    (STORE / 'models').mkdir(parents=True, exist_ok=True)
    for m in sorted(need):
        lang, name, quality = m.split('-')
        for ext in ('.onnx', '.onnx.json'):
            f = STORE / 'models' / (m + ext)
            if not f.exists() and not offline:
                print('downloading', f.name)
                part = f.with_suffix('.part')
                urllib.request.urlretrieve(f'{CATALOGUE}{lang[:2]}/{lang}/{name}/{quality}/{m}{ext}', part)
                part.rename(f)


def take_file(l):
    model, tone, pace, _ = CAST[l['lang']][l['voice']]
    mood = sorted(MOODS[l['mood']].items())
    return STORE / 'takes' / (hashlib.sha1(f"{model}|{tone}|{pace}|{l['lang']}|{say(l['text'], l['lang'])}|{l['gap']}|{mood}".encode()).hexdigest()[:20] + '.npy')


def pitch(x):
    """The melody every 5 ms (0 where there is no voice)."""
    f, t = pyworld.harvest(x, SR, f0_floor=65, f0_ceil=520)
    return pyworld.stonemask(x, f, t, SR), t


def act(x, mood, home):
    """Says `x` in a mood; `home` is the voice's own pitch (Hz)."""
    m = MOODS[mood]
    f, t = pitch(x)
    v = f > 0
    if v.sum() < 8:
        return x
    spec, air = pyworld.cheaptrick(x, f, t, SR), pyworld.d4c(x, f, t, SR)
    st = 12 * np.log2(f[v] / home)
    mid = np.median(st)
    # Piper wanders from line to line: most of that is taken out, so that
    # a mood sounds like itself every time.
    at = (t[v] - t[v][0]) / max(t[v][-1] - t[v][0], .1)
    new = .3 * mid + m['tone'] + (st - mid).clip(-7, 7) * m['melody'] + m['slope'] * (at - .5)
    new += m['shake'] * np.sin(2 * np.pi * 6.3 * t[v] + 1.7 * np.sin(2 * np.pi * 1.1 * t[v]))
    f[v] = home * 2 ** (new / 12)
    hz = np.linspace(0, SR / 2, spec.shape[1])
    spec *= 10 ** (m['push'] * (np.log2(hz.clip(250, 4000) / 1000) / 2) / 10)
    air = np.maximum(air, (m['breath'] * (hz / 2500).clip(0, 1)) ** .5) if m['breath'] else air
    return pyworld.synthesize(f, spec, air.clip(1e-6, 1 - 1e-6), SR)


_voice, _home, _ear = {}, {}, None


def speech(l, text, stretch=1.0, life=.45):
    """Piper's reading, at the pitch of the cast."""
    from piper import PiperVoice, SynthesisConfig
    model, tone, pace, _ = CAST[l['lang']][l['voice']]
    if model not in _voice:
        _voice[model] = PiperVoice.load(STORE / 'models' / (model + '.onnx'))
    c = list(_voice[model].synthesize(text, SynthesisConfig(length_scale=pace * tone * stretch, noise_scale=life, noise_w_scale=.55)))
    rate = c[0].sample_rate
    x = np.concatenate([a for q in c for a in (q.audio_float_array, np.zeros(int(.12 * rate)))])
    f = Fraction(tone).limit_denominator(50)
    x = resample_poly(x, f.denominator, f.numerator)              # played slower or faster, as a tape
    return (resample_poly(x, *Fraction(SR, rate).as_integer_ratio()) if rate != SR else x).astype(float)


def radio(x, drive, loud):
    """Through a field radio: no lows, no highs, an even level, a little grit."""
    win = np.convolve(np.abs(x), np.ones(160) / 160, 'same')
    k = np.nonzero(win > .012)[0]
    x = x[max(0, k[0] - 200):k[-1] + 900]
    x = sosfiltfilt(butter(2, [260, 3700], 'band', fs=SR, output='sos'), x)
    x = x + .5 * sosfilt(butter(1, [1500, 3200], 'band', fs=SR, output='sos'), x)
    env = np.sqrt(sosfiltfilt(butter(1, 12, fs=SR, output='sos'), x ** 2).clip(1e-7))
    x = x * (env / env.max() + .08) ** -.4
    x = np.tanh(x / np.sqrt(np.mean(x ** 2)) * .35 * drive) / drive
    x = sosfiltfilt(butter(3, 3900, fs=SR, output='sos'), x)
    n = min(len(x), int(.3 * SR))
    x = x * 10 ** ((LOUD + loud) / 20) / np.sqrt(np.convolve(x ** 2, np.ones(n) / n, 'valid').max())
    x[:80] *= np.linspace(0, 1, 80)
    x[-400:] *= np.linspace(1, 0, 400)
    return x


HOME = {'en': 'The road is quiet tonight. We walk back to the fort before dark.', 'it': 'La strada è tranquilla stanotte. Torniamo al forte prima del buio.'}


def on_air(l, x):
    return radio(x, CAST[l['lang']][l['voice']][3], MOODS[l['mood']]['loud'])


def listen(l, x):
    """How well a line is understood over the radio (0-1), and what was heard."""
    from faster_whisper import WhisperModel
    global _ear
    if _ear is None:
        _ear = WhisperModel('small', device='cpu', compute_type='int8', cpu_threads=1)
    heard = ''.join(s.text for s in _ear.transcribe(np.pad(on_air(l, x), 4000).astype('f4'), language=l['lang'], beam_size=1)[0])
    return max(difflib.SequenceMatcher(None, plain(heard), plain(t)).ratio() for t in (say(l['text'], l['lang']), l['text'])), heard


def record(l):
    """Says one line, listens to it, keeps the best take. Returns how well
    it was understood (0-1) and what was heard."""
    who = l['lang'], l['voice']
    if who not in _home:
        f = np.concatenate([pitch(speech(l, HOME[l['lang']]))[0] for _ in range(3)])
        _home[who] = float(np.median(f[f > 0]))
    text = say(l['text'], l['lang'])
    best = (-1.0, '', None)
    stretch = MOODS[l['mood']]['pace']
    for k in range(TAKES * (2 if len(text) < 26 else 1)):
        x = speech(l, text, stretch)
        if l['gap'] and len(x) / SR > l['gap'] - .4:                 # the next line is waiting: quicker
            stretch *= max(.8, (l['gap'] - .5) * SR / len(x))
            if k < TAKES - 1:
                continue
        x = act(x, l['mood'], _home[who])
        ok, heard = listen(l, x)
        if ok > best[0]:
            best = (ok, heard, x)
        if ok >= GOOD:
            break
    np.save(take_file(l), best[2].astype('f4'))
    return l, best[0], best[1]


def write(job):
    """One file of clips; returns its gain (dB) and where each clip is."""
    name, clips = job
    at, o, parts = [], 0, []
    for l in clips:
        y = on_air(l, np.load(take_file(l)).astype(float))
        at.append([round(o / SR, 4), round(len(y) / SR, 4)])
        parts += [y, np.zeros(int(GAP * SR))]
        o += len(y) + int(GAP * SR)
    x = np.concatenate(parts)
    peak = np.abs(x).max()
    f = GAME / 'voices' / name
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact',
                    '-c:a', 'libvorbis', '-q:a', '1', str(f)], input=(x * PEAK / peak).astype('<f4').tobytes(), check=True)
    return round(20 * np.log10(peak / PEAK), 2), at


def main():
    offline = '--offline' in sys.argv
    models(offline)
    (STORE / 'takes').mkdir(exist_ok=True)
    listing = STORE / 'lines.json'
    subprocess.run([os.environ.get('GODOT', 'godot'), '--headless', '--path', str(ROOT / 'godot'), '-s', 'res://tools/voice_lines.gd', '--', str(listing)], check=True, stdout=subprocess.DEVNULL)
    lines = json.loads(listing.read_text())
    todo = [l for l in lines if not take_file(l).exists()]
    # Together by model, so that each process loads few of them.
    todo.sort(key=lambda l: CAST[l['lang']][l['voice']][0])
    print(f'{len(lines)} lines, {len(todo)} to record', flush=True)
    with Pool(min(4, os.cpu_count() or 1)) as p:
        for i, (l, ok, heard) in enumerate(p.imap_unordered(record, todo, 8), 1):
            if ok < .8:
                print(f"{ok:.2f} {l['lang']}.{l['voice']}  {l['text']}  <- {heard.strip()}", flush=True)
            if i % 50 == 0:
                print(i, flush=True)
        files, groups = {}, {}
        for l in lines:
            groups.setdefault((l['lang'], l['voice']), []).append(l)
        for (lang, voice), g in groups.items():
            n, size = 0, 0.0
            for l in g:
                s = len(np.load(take_file(l), mmap_mode='r')) / SR
                if size and size + s > BANK:
                    n, size = n + 1, 0.0
                size += s
                files.setdefault(f'{lang}_{voice}-{n}.ogg', []).append(l)
        (GAME / 'voices').mkdir(exist_ok=True)
        done = p.map(write, files.items())
    for f in (GAME / 'voices').glob('*.ogg'):
        if f.name not in files:
            f.unlink()
            Path(f'{f}.import').unlink(missing_ok=True)
    index = dict(db={}, lines={})
    for (name, clips), (db, at) in zip(files.items(), done):
        index['db'][name] = db
        for l, a in zip(clips, at):
            index['lines'].setdefault(l['lang'], {}).setdefault(l['voice'], {})[l['text']] = [name, *a]
    subprocess.run(['node', str(HERE / 'clean.mjs'), *[str(GAME / 'voices' / f) for f in files]], check=True)
    (GAME / 'voices.json').write_text(json.dumps(index, ensure_ascii=False, separators=(',', ':')) + '\n')
    print(f"{len(files)} files, {sum((GAME / 'voices' / f).stat().st_size for f in files) / 1e6:.2f} MB")


if __name__ == '__main__':
    main()
