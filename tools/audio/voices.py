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
    fit = f"|{l['gap']}" if l['gap'] else ''
    return STORE / 'takes' / (hashlib.sha1(f"{model}|{tone}|{pace}|{l['lang']}|{say(l['text'], l['lang'])}{fit}".encode()).hexdigest()[:20] + '.npy')


_voice, _ear = {}, None


def record(l):
    """Says one line, listens to it, keeps the best take. Returns how well
    it was understood (0-1) and what was heard."""
    from faster_whisper import WhisperModel
    from piper import PiperVoice, SynthesisConfig
    global _ear
    if _ear is None:
        _ear = WhisperModel('small', device='cpu', compute_type='int8', cpu_threads=1)
    model, tone, pace, _ = CAST[l['lang']][l['voice']]
    if model not in _voice:
        _voice[model] = PiperVoice.load(STORE / 'models' / (model + '.onnx'))
    text = say(l['text'], l['lang'])
    best = (-1.0, '', None)
    f = Fraction(tone).limit_denominator(50)
    for k in range(TAKES * (2 if len(text) < 26 else 1)):
        c = list(_voice[model].synthesize(text, SynthesisConfig(length_scale=pace * tone, noise_scale=.45, noise_w_scale=.55)))
        rate = c[0].sample_rate
        x = np.concatenate([a for q in c for a in (q.audio_float_array, np.zeros(int(.12 * rate)))])
        x = resample_poly(x, f.denominator, f.numerator)          # played slower or faster, as a tape
        if rate != SR:
            x = resample_poly(x, *Fraction(SR, rate).as_integer_ratio())
        if l['gap'] and len(x) / SR > l['gap'] - .4:                 # the next line is waiting: quicker
            pace *= max(.8, (l['gap'] - .5) * SR / len(x))
            if k < TAKES - 1:
                continue
        heard = ''.join(s.text for s in _ear.transcribe(np.pad(x, 4000).astype('f4'), language=l['lang'], beam_size=1)[0])
        ok = max(difflib.SequenceMatcher(None, plain(heard), plain(t)).ratio() for t in (text, l['text']))
        if ok > best[0]:
            best = (ok, heard, x)
        if ok >= GOOD:
            break
    np.save(take_file(l), best[2].astype('f4'))
    return l, best[0], best[1]


def radio(x, drive):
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
    x = x * 10 ** (LOUD / 20) / np.sqrt(np.convolve(x ** 2, np.ones(n) / n, 'valid').max())
    x[:80] *= np.linspace(0, 1, 80)
    x[-400:] *= np.linspace(1, 0, 400)
    return x


def write(job):
    """One file of clips; returns its gain (dB) and where each clip is."""
    name, clips = job
    at, o, parts = [], 0, []
    for l in clips:
        y = radio(np.load(take_file(l)).astype(float), CAST[l['lang']][l['voice']][3])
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
