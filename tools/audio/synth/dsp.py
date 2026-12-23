"""Building blocks of the sound synthesis: noise, envelopes, filters,
struck bodies, spaces and dynamics. Everything is arrays of samples at SR;
every random choice comes from the generator passed in, so a sound is a
function of its seed."""
import numpy as np
from numba import njit
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
TAU = 2 * np.pi


def n_of(sec):
    return max(1, int(round(sec * SR)))


def tt(sec):
    return np.arange(n_of(sec)) / SR


def db(x):
    return 10 ** (x / 20)


# ── Noise ────────────────────────────────────────────────────────
def white(r, sec):
    return r.standard_normal(n_of(sec)) * 0.5


def colored(r, sec, slope):
    """Noise falling `slope` dB per octave (3 pink, 6 brown)."""
    n = n_of(sec)
    m = max(n, 2048)
    s = np.fft.rfft(r.standard_normal(m))
    f = np.fft.rfftfreq(m, 1 / SR)
    f[0] = f[1]
    s *= (np.maximum(f, 20) / 1000) ** (-slope / 6.02)
    s[np.fft.rfftfreq(m, 1 / SR) < 18] = 0
    x = np.fft.irfft(s, m)[:n]
    return x / (np.std(x) + 1e-12) * 0.5


def wander(r, sec, rate, depth=1.0):
    """Slow random curve around 0, about `depth` RMS, changing `rate` times a second."""
    n = n_of(sec)
    k = max(4, int(sec * rate) + 4)
    p = r.standard_normal(k)
    x = np.linspace(1, k - 2, n)
    i = np.floor(x).astype(int)
    u = x - i
    u = u * u * (3 - 2 * u)
    return depth * (p[i] * (1 - u) + p[np.minimum(i + 1, k - 1)] * u)


# ── Envelopes ────────────────────────────────────────────────────
def exp_env(sec, tau, att=0.0005):
    t = tt(sec)
    e = np.exp(-t / tau)
    a = n_of(att)
    e[:a] *= np.linspace(0, 1, a)
    f = min(len(e), n_of(0.004))
    e[-f:] *= np.linspace(1, 0, f)
    return e


def curve(sec, pts, smooth=True):
    """Curve through [(time, value)…]; times are fractions of `sec`."""
    t = np.linspace(0, 1, n_of(sec))
    x, y = zip(*pts)
    v = np.interp(t, x, y)
    if smooth:
        w = max(3, n_of(min(0.012, sec * 0.04)))
        k = np.hanning(w + 2)[1:-1]
        v = np.convolve(np.pad(v, (w, w), mode='edge'), k / k.sum(), 'same')[w:-w]
    return v


# ── Filters ──────────────────────────────────────────────────────
def _nq(f):
    return min(max(f, 15), SR * 0.47)


def lp(x, f, order=2):
    return sosfilt(butter(order, _nq(f), 'low', fs=SR, output='sos'), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, _nq(f), 'high', fs=SR, output='sos'), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [_nq(lo), max(_nq(hi), _nq(lo) * 1.02)], 'band', fs=SR, output='sos'), x)


@njit(cache=True)
def _svf(x, f, q, mode, sr):
    y = np.empty_like(x)
    a = b = 0.0
    for i in range(len(x)):
        g = np.tan(np.pi * min(max(f[i], 10.0), sr * 0.47) / sr)
        k = 1.0 / q[i]
        a1 = 1.0 / (1.0 + g * (g + k))
        v3 = x[i] - b
        v1 = a1 * a + g * a1 * v3
        v2 = b + g * a1 * a + g * g * a1 * v3
        a = 2 * v1 - a
        b = 2 * v2 - b
        y[i] = v2 if mode == 0 else (v1 * k if mode == 1 else x[i] - k * v1 - v2)
    return y


def svf(x, f, q=0.707, mode='low'):
    """Filter whose cutoff (and q) may move: scalars or arrays."""
    n = len(x)
    fa = np.broadcast_to(np.asarray(f, float), (n,)).copy()
    qa = np.broadcast_to(np.asarray(q, float), (n,)).copy()
    return _svf(np.asarray(x, float), fa, qa, {'low': 0, 'band': 1, 'high': 2}[mode], SR)


def tilt(x, f, gain_db):
    """Shelf: raises (or lowers) what is above `f`."""
    h = hp(x, f, 1)
    return x + h * (db(gain_db) - 1)


# ── Oscillators ──────────────────────────────────────────────────
def phase(f, n=None):
    f = np.asarray(f, float)
    if f.ndim == 0:
        f = np.full(n, float(f))
    return np.cumsum(f) / SR


def sine(f, n=None, ph=0.0):
    return np.sin(TAU * (phase(f, n) + ph))


@njit(cache=True)
def _blep_saw(ph0, inc):
    n = len(inc)
    y = np.empty(n)
    p = ph0
    for i in range(n):
        d = inc[i]
        v = 2 * p - 1
        if p < d:
            u = p / d
            v -= u + u - u * u - 1
        elif p > 1 - d:
            u = (p - 1) / d
            v -= u * u + u + u + 1
        y[i] = v
        p += d
        if p >= 1:
            p -= 1
    return y


def saw(f, n=None, ph=0.0):
    f = np.asarray(f, float)
    if f.ndim == 0:
        f = np.full(n, float(f))
    return _blep_saw(ph % 1.0, f / SR)


# ── Struck bodies ────────────────────────────────────────────────
def modal(sec, modes, r=None, detune=0.0, att=0.0003):
    """Sum of decaying partials: modes = [(Hz, decay s, level)…]."""
    t = tt(sec)
    y = np.zeros(len(t))
    for f, d, a in modes:
        if r is not None and detune:
            f = f * (1 + r.uniform(-detune, detune))
        if f > SR * 0.45:
            continue
        p = r.uniform(0, TAU) if r is not None else 0.0
        y += a * np.exp(-t / d) * np.sin(TAU * f * t + p)
    k = n_of(att)
    y[:k] *= np.linspace(0, 1, k)
    e = min(len(y), n_of(0.005))
    y[-e:] *= np.linspace(1, 0, e)
    return y


def metal(r, sec, f0, bright=1.0, ring=0.08, n=9, spread=1.0):
    """A struck piece of steel: inharmonic partials (plate-like), the high
    ones dying first, over the click of the contact."""
    ratios = np.array([1, 1.58, 2.24, 2.92, 3.46, 4.31, 5.12, 6.27, 7.4, 8.9, 10.7, 12.6])[:n]
    ratios = 1 + (ratios - 1) * spread
    modes = [(f0 * k * r.uniform(0.97, 1.03), ring * r.uniform(0.7, 1.3) / (1 + 0.35 * i),
              r.uniform(0.5, 1.0) / (1 + i * (0.55 / bright))) for i, k in enumerate(ratios)]
    y = modal(sec, modes, r)
    c = hp(white(r, 0.004), 2500) * exp_env(0.004, 0.0009, 0.0001) * bright
    y[:len(c)] += c[:len(y)] * 0.9
    return y


def thump(sec, f0, f1, tau, drop=0.03):
    """Pitch falling fast from f0 to f1: skin, ground, chest."""
    t = tt(sec)
    f = f1 + (f0 - f1) * np.exp(-t / drop)
    return np.sin(TAU * np.cumsum(f) / SR) * exp_env(sec, tau, 0.0008)


def grains(r, sec, count, make, density=None):
    """`count` small sounds scattered in time (density: maps 0..1 → 0..1)."""
    n = n_of(sec)
    y = np.zeros(n)
    for _ in range(count):
        u = r.random()
        if density:
            u = density(u)
        g = make(u)
        i = int(u * n)
        g = g[:n - i]
        y[i:i + len(g)] += g
    return y


# ── Putting together ─────────────────────────────────────────────
def mix(*parts):
    """parts: (start s, signal[, level]); mono or (2, n) arrays."""
    ps = [(p[0], np.asarray(p[1]), p[2] if len(p) > 2 else 1.0) for p in parts]
    st = any(p[1].ndim == 2 for p in ps)
    n = max(n_of(a) * (a > 0) + p.shape[-1] for a, p, _ in ps)
    y = np.zeros((2, n) if st else n)
    for a, p, g in ps:
        i = n_of(a) if a > 0 else 0
        y[..., i:i + p.shape[-1]] += p * g
    return y


def pan(x, p):
    """Mono to stereo, equal power, p −1 … 1."""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)]) * 1.1


def sat(x, drive=1.0):
    """Soft clipping, against the sound's own peak: loud parts flatten and
    gain harmonics, the level stays."""
    p = np.max(np.abs(x)) + 1e-12
    return np.tanh(x / p * drive) / np.tanh(drive) * p


def loudest(x, sec=0.05):
    """RMS of the loudest `sec` of a sound."""
    m = np.mean(np.atleast_2d(x) ** 2, axis=0)
    k = min(n_of(sec), len(m))
    c = np.cumsum(np.concatenate([[0], m]))
    return np.sqrt(np.max(c[k:] - c[:-k]) / k)


def norm(x, peak=0.89):
    return x * (peak / (np.max(np.abs(x)) + 1e-12))


def fade(x, a=0.002, b=0.01):
    x = np.array(x, float)
    i, j = min(n_of(a), x.shape[-1]), min(n_of(b), x.shape[-1])
    x[..., :i] *= np.linspace(0, 1, i)
    x[..., -j:] *= np.linspace(1, 0, j) ** 1.5
    return x


@njit(cache=True)
def _follow(x, att, rel):
    e = np.empty_like(x)
    v = 0.0
    for i in range(len(x)):
        a = abs(x[i])
        c = att if a > v else rel
        v = a + (v - a) * c
        e[i] = v
    return e


def squash(x, thresh_db=-18, ratio=3.0, att=0.004, rel=0.12, makeup=0.0):
    """Compressor (stereo channels linked)."""
    k = np.max(np.abs(x), axis=0) if x.ndim == 2 else x
    e = 20 * np.log10(_follow(np.asarray(k, float), np.exp(-1 / (att * SR)), np.exp(-1 / (rel * SR))) + 1e-9)
    g = np.minimum(0, (thresh_db - e) * (1 - 1 / ratio))
    return x * 10 ** ((g + makeup) / 20)


# ── Spaces ───────────────────────────────────────────────────────
_IR = {}


def space(name):
    """Impulse response (2, n) of a place, made from scattered echoes and a
    decaying tail whose highs die first, as air and walls do."""
    if name in _IR:
        return _IR[name]
    r = np.random.default_rng(sum(ord(c) * (i + 7) for i, c in enumerate(name)))
    P = {
        # sec, decay of the lows/highs, pre-delay, early echoes [(s, level)], top
        'street': dict(sec=2.8, lo=0.62, hi=0.16, pre=0.028, taps=[(0.031, .5), (0.067, .42), (0.118, .5), (0.171, .3), (0.262, .34), (0.41, .2), (0.63, .12)], top=5200, smear=0.012),
        'far':    dict(sec=3.4, lo=0.95, hi=0.12, pre=0.01, taps=[(0.09, .6), (0.21, .5), (0.37, .4), (0.62, .3), (0.95, .16)], top=2200, smear=0.03),
        'room':   dict(sec=0.7, lo=0.14, hi=0.07, pre=0.002, taps=[(0.004, .7), (0.0091, .6), (0.013, .55), (0.021, .5), (0.029, .4), (0.043, .3)], top=7000, smear=0.0015),
        'hall':   dict(sec=3.6, lo=0.85, hi=0.38, pre=0.018, taps=[(0.019, .3), (0.033, .28), (0.052, .22), (0.081, .2)], top=8000, smear=0.004),
        'plate':  dict(sec=1.6, lo=0.4, hi=0.3, pre=0.001, taps=[], top=11000, smear=0.001),
    }[name]
    n = n_of(P['sec'])
    t = np.arange(n) / SR
    out = []
    bands = [(20, 250, 1.0), (250, 1000, .75), (1000, 3000, .4), (3000, P['top'], .0)]
    for c in range(2):
        y = np.zeros(n)
        for lo, hi, k in bands:
            tau = P['hi'] + (P['lo'] - P['hi']) * k
            y += bp(r.standard_normal(n), lo, hi) * np.exp(-t / tau)
        y *= 1 - np.exp(-t / 0.012)
        y[:n_of(P['pre'])] = 0
        y /= np.sqrt(np.sum(y ** 2)) + 1e-12
        for at, g in P['taps']:
            i = n_of(at * r.uniform(0.94, 1.06))
            m = n_of(P['smear'] * 4)
            tap = lp(r.standard_normal(m), P['top']) * np.exp(-np.arange(m) / (P['smear'] * SR))
            tap *= g * 0.55 / (np.sqrt(np.sum(tap ** 2)) + 1e-12)
            y[i:i + m] += tap[:n - i]
        y[-n_of(0.2):] *= np.linspace(1, 0, n_of(0.2))
        out.append(y)
    _IR[name] = np.stack(out)
    return _IR[name]


def reverb(x, name, wet, dry=1.0, cut=None, sec=None):
    """`x` (mono or stereo) in a place. `wet`: loudest moment of the echo
    against that of the sound itself; `sec` shortens the tail."""
    ir = space(name)
    if sec:
        ir = fade(ir[:, :n_of(sec)], 0.0001, min(0.3, sec * 0.5))
    s = np.stack([x, x]) if x.ndim == 1 else x
    w = np.stack([fftconvolve(s[c], ir[c]) for c in range(2)])
    if cut:
        w = lp(w, cut)
    w = hp(w, 70)
    w *= wet * loudest(s) / (loudest(w) + 1e-12)
    w[:, :s.shape[1]] += s * dry
    return w


def seamless(x, loop_sec, xf=0.4):
    """Loop of `loop_sec` from a longer take: its end blends into what came
    before its start."""
    L, X = n_of(loop_sec), n_of(xf)
    y = x[..., X:X + L].copy()
    u = np.linspace(0, 1, X)
    y[..., L - X:] = x[..., L:L + X] * np.cos(u * np.pi / 2) + x[..., :X] * np.sin(u * np.pi / 2)
    return y


def wrap(x, loop_sec):
    """Loop of `loop_sec` from a one-pass render: whatever rings past the
    end is added back at the start."""
    L = n_of(loop_sec)
    y = x[..., :L].copy()
    i = L
    while i < x.shape[-1]:
        p = x[..., i:i + L]
        y[..., :p.shape[-1]] += p
        i += L
    return y


# ── Mastering ────────────────────────────────────────────────────
def weigh(x):
    """Roughly how the ear (and a small speaker) weighs a sound."""
    x = hp(x, 110, 1)
    return x + hp(x, 1700, 1) * 0.6


def loudness(x, sec=0.06):
    """Weighted level (dB) of the loudest `sec`; None: of the whole."""
    w = weigh(x)
    v = loudest(w, sec) if sec else np.sqrt(np.mean(w ** 2))
    return 20 * np.log10(v + 1e-12)


def balance(x, slope=-4.0, amount=0.7, limit=9.0, lo=45, hi=11000):
    """Pulls the long-term spectrum towards a straight fall of `slope` dB
    per octave, in broad strokes: no band moves more than `limit` dB."""
    m = np.atleast_2d(x)
    n = m.shape[1]
    s = np.fft.rfft(m, axis=1)
    f = np.fft.rfftfreq(n, 1 / SR)
    p = np.mean(np.abs(s) ** 2, axis=0)
    c = lo * 2 ** np.arange(0, np.log2(hi / lo) + .01, 1.0)
    lev = np.array([10 * np.log10(np.sum(p[(f >= a / 1.414) & (f < a * 1.414)]) + 1e-20) for a in c])
    want = (slope + 3.0) * np.arange(len(c))               # an octave band of a −3 dB/oct noise is flat
    d = want - lev
    d -= np.median(d)
    d = np.clip(d * amount, -limit, limit)
    g = np.interp(np.log2(np.maximum(f, 1)), np.log2(c), d, d[0], d[-1])
    y = np.fft.irfft(s * 10 ** (g / 20), n, axis=1)
    return y if x.ndim == 2 else y[0]
