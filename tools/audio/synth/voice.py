"""Throats: a source-filter voice. Vocal folds open and close cycle by
cycle (with the unevenness of real ones, and the period doubling of a
growl), breath hisses through the opening, and a chain of moving
resonances, the mouth and throat, shapes it."""
import numpy as np
from numba import njit

from .dsp import SR, bp, colored, curve, exp_env, fade, hp, lp, n_of, sat, tilt, tt, wander, white

# Formants Hz of an adult throat (17 cm); longer throats scale down.
VOWEL = {
    'a':  (740, 1180, 2550, 3500, 4400), 'ah': (680, 1070, 2450, 3400, 4300), 'o':  (500, 860, 2400, 3350, 4300),
    'u':  (330, 760, 2250, 3300, 4200), 'e':  (500, 1750, 2480, 3500, 4400), 'i':  (300, 2200, 2950, 3600, 4500),
    'ae': (700, 1620, 2450, 3500, 4400), 'er': (470, 1300, 1700, 3300, 4200), 'uh': (560, 1150, 2400, 3400, 4300),
    'm':  (260, 1050, 2150, 3100, 4100), 'closed': (230, 700, 2100, 3100, 4100),
}
BW = (75, 95, 140, 220, 300)


@njit(cache=True)
def _folds(f0, oq, jit, shim, sub, press, rnd, sr):
    """Glottal flow per sample. sub: how much every other cycle weakens;
    press: how abruptly the folds shut."""
    n = len(f0)
    flow = np.zeros(n)
    p, amp, k, per = 0.0, 1.0, 0, 1.0
    for i in range(n):
        p += f0[i] * per / sr
        if p >= 1:
            p -= 1
            k += 1
            q = rnd[(k * 2) % len(rnd)]
            w = rnd[(k * 2 + 1) % len(rnd)]
            per = 1 + jit[i] * q
            if k % 2:
                amp = (1 + shim[i] * w) * (1 - sub[i])
                per *= 1 + 0.12 * sub[i]
            else:
                amp = 1 + shim[i] * w
            amp = max(0.0, amp)
        o = oq[i]
        tp = o * 0.66
        if p < tp:
            g = 0.5 * (1 - np.cos(np.pi * p / tp))
        elif p < o:
            u = (p - tp) / (o - tp)
            g = np.cos(np.pi / 2 * u ** (1 + press))
        else:
            g = 0.0
        flow[i] = g * amp
    return flow


@njit(cache=True)
def _tract(x, F, B, sr):
    y = x.copy()
    for k in range(F.shape[0]):
        y1 = y2 = 0.0
        for i in range(len(y)):
            r = np.exp(-np.pi * B[k, i] / sr)
            c = -r * r
            b = 2 * r * np.cos(2 * np.pi * min(F[k, i], sr * 0.46) / sr)
            v = (1 - b - c) * y[i] + b * y1 + c * y2
            y2 = y1
            y1 = v
            y[i] = v
    return y


def voice(r, sec, f0, vowels, size=1.0, breath=0.15, jitter=0.01, shimmer=0.05, sub=0.0, oq=0.6, press=0.6,
          env=None, rough=0.0, rough_hz=70.0, drive=0.0, wob=0.02, bw=1.0, edge=0.0):
    """One utterance.
    f0      Hz, or [(time 0..1, Hz)…]
    vowels  [(time 0..1, name)…]; the mouth moves between them
    size    throat length against an adult's (1.3: a much bigger body)
    sub     period doubling 0..1 (growl); rough: flutter of the false folds
    drive   overdrive of the whole throat; edge: extra bite above 2 kHz
    """
    n = n_of(sec)
    arr = lambda v: curve(sec, v) if isinstance(v, (list, tuple)) else np.full(n, float(v))
    f = arr(f0) * (1 + wander(r, sec, 7, wob) + wander(r, sec, 23, wob * 0.4))
    f = np.maximum(f, 20)
    flow = _folds(f, np.clip(arr(oq), 0.2, 0.95), arr(jitter), arr(shimmer), np.clip(arr(sub), 0, 0.95), press,
                  r.standard_normal(4096), SR)
    src = np.diff(flow, prepend=0.0) * SR / np.maximum(f, 40) * 0.16
    src = lp(src, 12000, 1)
    # Breath: louder while the folds are open.
    hiss = bp(white(r, sec), 300, 9000, 1) * (0.25 + flow)
    src = src + hiss * arr(breath) * 1.6
    if np.any(np.asarray(rough) if not isinstance(rough, (list, tuple)) else 1):
        # False folds: a second, uneven flutter that chops the voice.
        ph = np.cumsum(rough_hz * (1 + wander(r, sec, 12, 0.18))) / SR
        chop = 0.5 + 0.5 * np.cos(2 * np.pi * ph)
        chop = chop ** 1.7 * (1 + wander(r, sec, 40, 0.25))
        d = np.clip(arr(rough), 0, 1)
        src = src * (1 - d + d * chop * 1.5)
    F = np.empty((5, n))
    B = np.empty((5, n))
    for k in range(5):
        F[k] = curve(sec, [(a, VOWEL[v][k]) for a, v in vowels]) / size * (1 + wander(r, sec, 5, 0.015))
        B[k] = BW[k] * bw * (1 + 0.6 * np.mean(arr(breath)))
    if drive:
        src = sat(src, 1 + drive)
    y = _tract(src, F, B, SR)
    y = tilt(hp(y, 60, 1), 1600, 7)
    if edge:
        y = y + hp(sat(y, 3.0), 2200) * edge * 0.7
    e = curve(sec, env or [(0, 0), (0.08, 1), (0.6, 0.85), (1, 0)])
    y = fade(y * e, 0.003, 0.02)
    return y / (np.sqrt(np.mean(y ** 2)) + 1e-9) * 0.16


def gargle(r, sec, rate=18, wet=0.7):
    """Fluid in the throat: bubbles bursting unevenly, as a gain curve and
    their own plops."""
    n = n_of(sec)
    g = np.ones(n)
    plops = np.zeros(n)
    t = 0.0
    while t < sec:
        i = n_of(t)
        d = r.uniform(0.018, 0.05)
        m = min(n - i, n_of(d))
        if m > 8:
            u = np.linspace(0, 1, m)
            g[i:i + m] *= 1 - wet * np.sin(np.pi * u) ** 0.7
            f = r.uniform(280, 900)
            k = np.sin(2 * np.pi * np.cumsum(f * (1 + 1.3 * u)) / SR) * np.exp(-u * 4) * np.minimum(1, u * 12)
            plops[i:i + m] += k * r.uniform(0.2, 1.0)
        t += r.exponential(1 / rate) + 0.012
    return g, plops


# ── Radio speech ─────────────────────────────────────────────────
# Words nobody can make out: syllables with the build of real speech.
ONSETS = ['s', 't', 'k', 'p', 'd', 'n', 'm', 'r', 'f', 'sh', 'l', 'w', 'b', 'g', '']


def _cons(r, c, sec, size):
    n = n_of(sec)
    if c in ('s', 'sh', 'f'):
        lo, hi, a = {'s': (4200, 9000, .09), 'sh': (2100, 6000, .1), 'f': (1400, 9000, .035)}[c]
        return bp(white(r, sec), lo / size, hi) * curve(sec, [(0, 0), (.4, 1), (1, .2)]) * a * 2.4
    if c in ('t', 'k', 'p', 'd', 'b', 'g'):
        f = {'t': 3600, 'd': 3000, 'k': 1900, 'g': 1600, 'p': 900, 'b': 700}[c]
        y = np.zeros(n)
        i = int(n * 0.62)
        m = n - i
        y[i:] = bp(white(r, sec), f * 0.6, f * 1.7)[:m] * np.exp(-np.arange(m) / SR / 0.009) * (0.5 if c in 'tkp' else 0.28)
        return y
    return np.zeros(n)


def babble(r, syllables, f0=115, size=1.0, pace=1.0, urgent=False):
    """A spoken phrase without words: consonants, gliding vowels, stress,
    and the fall of a sentence."""
    words, left = [], syllables
    while left > 0:
        k = min(left, int(r.integers(1, 4)))
        words.append(k)
        left -= k
    segs = []          # (sec, vowel, f0 factor, level, consonant)
    i = 0
    for w in words:
        stress = int(r.integers(0, w))
        for s in range(w):
            c = str(r.choice(ONSETS))
            u = i / max(1, syllables - 1)
            decl = 1.12 - 0.26 * u + (0.22 if urgent else 0.0)
            st = s == stress
            segs.append((c, (0.045 if c else 0.012) * pace, r.uniform(0.085, 0.13) * (1.35 if st else 0.9) * pace,
                         str(r.choice(['a', 'e', 'i', 'o', 'uh', 'er', 'ae', 'u'])), decl * (1.13 if st else 0.98) * r.uniform(0.97, 1.03), 1.0 if st else 0.7))
            i += 1
        segs.append(None)
    total = sum(0.05 * pace if s is None else s[1] + s[2] for s in segs) + 0.08
    n = n_of(total)
    pts_f, pts_v, pts_e = [], [], [(0, 0)]
    cons = np.zeros(n)
    t = 0.02
    for s in segs:
        if s is None:
            pts_e.append(((t + 0.02) / total, 0.05 if r.random() < 0.5 else 0.3))
            t += 0.05 * pace
            continue
        c, cd, vd, v, k, a = s
        nas = c in ('m', 'n', 'l', 'w', 'r')
        x = _cons(r, c, cd + 0.02, size)
        i = n_of(t)
        cons[i:i + len(x)] += x[:n - i]
        pts_e += [(t / total, 0.35 if nas else 0.04), ((t + cd) / total, 0.45 * a if nas else 0.1)]
        pts_v.append(((t + cd * 0.5) / total, {'m': 'm', 'n': 'm', 'w': 'u', 'r': 'er', 'l': 'er'}.get(c, 'uh')))
        pts_v += [((t + cd + vd * 0.35) / total, v), ((t + cd + vd * 0.75) / total, v)]
        pts_f += [((t + cd) / total, f0 * k * 0.97), ((t + cd + vd * 0.4) / total, f0 * k)]
        pts_e += [((t + cd + vd * 0.25) / total, a), ((t + cd + vd * 0.8) / total, a * 0.8)]
        t += cd + vd
    pts_e.append((1, 0))
    pts_f = [(0, pts_f[0][1])] + pts_f + [(1, f0 * (0.98 if urgent else 0.8))]
    y = voice(r, total, pts_f, pts_v, size=size, breath=0.12, jitter=0.012, shimmer=0.06, oq=0.55, press=1.0,
              env=pts_e, wob=0.012, drive=0.8 if urgent else 0.2)
    return y[:n] + cons[:len(y)] * 1.1


def radio(r, x, noise=0.03, drive=2.6, lo=380, hi=3100):
    """Through a field radio: narrow, driven, with static breathing under it."""
    y = bp(x, lo, hi, 3)
    y = y / (np.std(y) + 1e-9) * 0.22
    y = sat(y, drive) * 0.5
    y = bp(y, lo * 0.9, hi * 1.15, 2)
    s = bp(white(r, len(x) / SR), 500, 4200) * noise * (1 + wander(r, len(x) / SR, 9, 0.5))
    m = min(len(s), len(y))
    return y[:m] + s[:m]


def click_noise(r, sec, level=0.3):
    """Squelch tail: the burst of static as a carrier opens or drops."""
    return bp(white(r, sec), 900, 5200) * exp_env(sec, sec * 0.45, 0.001) * level


__all__ = ['voice', 'gargle', 'babble', 'radio', 'click_noise', 'VOWEL', 'colored', 'tt']
