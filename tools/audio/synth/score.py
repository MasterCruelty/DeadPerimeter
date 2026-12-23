"""The music: instruments built from the same blocks as the effects, and
the pieces written for them. One theme (THEME, D minor) runs through all
of it: alone on the piano in the title, in the brass at the wall, in
major when the convoy gets out."""
import numpy as np

from .dsp import SR, bp, colored, curve, exp_env, fade, hp, lp, metal, mix, modal, n_of, pan, reverb, sat, saw, sine, squash, svf, thump, tilt, tt, wander, white, wrap

_C = {}


def cached(fn):
    def f(*a, **k):
        key = (fn.__name__, a, tuple(sorted(k.items())))
        if key not in _C:
            _C[key] = fn(np.random.default_rng(_seed(key)), *a, **k)
        return _C[key]
    return f


def _seed(key):
    h = 2166136261
    for c in repr(key).encode():
        h = ((h ^ c) * 16777619) & 0xFFFFFFFF
    return h


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


# ── Instruments ──────────────────────────────────────────────────
@cached
def strings(r, m, sec, vel=.6, att=.35, rel=.6, trem=0.0, players=7):
    """A section: every player a little apart in pitch, time and vibrato."""
    L = sec + rel
    n = n_of(L)
    t = np.arange(n) / SR
    out = np.zeros((2, n))
    for p in range(players):
        vib = 1 + .0038 * np.sin(2 * np.pi * r.uniform(4.6, 5.9) * t + r.uniform(0, 6)) * np.minimum(1, t / .7)
        f = hz(m) * 2 ** (r.normal(0, 7) / 1200) * vib * (1 + wander(r, L, 3, .0012))
        x = saw(f, ph=r.random()) + bp(white(r, L), 1500, 6000) * .05
        a = att * r.uniform(.75, 1.3)
        e = np.minimum(1, t / max(a, .01)) ** 1.4 * np.where(t < sec, 1, np.exp(-(t - sec) / (rel * .33)))
        if trem:
            e = e * (1 - trem * .6 + trem * .6 * np.abs(np.sin(np.pi * (t * r.uniform(11.5, 14) + r.random()))))
        out += pan(x * e, (p / max(1, players - 1) - .5) * 1.3)
    cut = 500 + 4200 * vel ** 1.5 + hz(m) * 1.5
    y = np.stack([lp(c, cut) for c in out])
    # The wooden body.
    y = y + bp(y, 260, 340) * .5 + bp(y, 950, 1300) * .35
    return fade(y / players ** .5 * vel * .22, .002, .02)


@cached
def spiccato(r, m, vel=.7, sec=.2):
    """Bow bounced off the string: the engine of the action tracks."""
    L = sec + .18
    n = n_of(L)
    t = np.arange(n) / SR
    out = np.zeros((2, n))
    for p in range(4):
        x = saw(hz(m) * 2 ** (r.normal(0, 6) / 1200), n, r.random())
        e = np.minimum(1, t / .008) * np.exp(-t / (sec * .55))
        out += pan(np.roll(x * e, int(r.integers(0, 260))), r.uniform(-.6, .6))
    y = np.stack([svf(c, 350 + (1200 + 4800 * vel) * np.exp(-t / .06) + hz(m), .9) for c in out])
    y = y + bp(y, 260, 360) * .5
    y += bp(white(r, L), 1800, 6500) * np.exp(-t / .012) * .5 * vel
    return fade(y * vel * .3, .0005, .02)


@cached
def brass(r, m, sec, vel=.7, att=.09, rel=.35, players=4):
    L = sec + rel
    n = n_of(L)
    t = np.arange(n) / SR
    e = np.minimum(1, t / att) ** 1.2 * (1 - .18 * np.clip((t - att) / .4, 0, 1)) * np.where(t < sec, 1, np.exp(-(t - sec) / (rel * .35)))
    out = np.zeros((2, n))
    for p in range(players):
        f = hz(m) * 2 ** (r.normal(0, 5) / 1200) * (1 - .012 * np.exp(-t / .04)) * (1 + .003 * np.sin(2 * np.pi * r.uniform(4.5, 5.5) * t) * np.minimum(1, t / .8))
        out += pan(saw(f, ph=r.random()), r.uniform(-.55, .55))
    cut = hz(m) * 1.5 + (400 + 5200 * vel ** 1.6) * e ** 1.7
    y = np.stack([svf(c, cut, .85) for c in out]) * e
    y = y + bp(y, 420, 720) * .5
    return fade(sat(y, 1.0 + vel) / players ** .5 * vel * .3, .002, .02)


@cached
def choir(r, m, sec, vowel='ah', vel=.6, att=.9, rel=1.2):
    from .voice import VOWEL, BW
    L = sec + rel
    n = n_of(L)
    t = np.arange(n) / SR
    e = np.minimum(1, t / att) ** 1.3 * np.where(t < sec, 1, np.exp(-(t - sec) / (rel * .33)))
    out = np.zeros((2, n))
    for p in range(8):
        vib = 1 + .006 * np.sin(2 * np.pi * r.uniform(4.8, 6) * t + r.uniform(0, 6))
        x = lp(saw(hz(m) * 2 ** (r.normal(0, 9) / 1200) * vib, ph=r.random()), 3200, 1) + bp(white(r, L), 800, 5000) * .12
        out += pan(x, r.uniform(-.9, .9))
    F = VOWEL[vowel]
    k = 1.0 if m < 60 else .86
    y = sum(np.stack([svf(c, F[i] / k, F[i] / k / (BW[i] * 1.6), 'band') for c in out]) * g for i, g in enumerate([1, .6, .3, .16]))
    return fade(y * e * vel * .16, .002, .02)


@cached
def piano(r, m, vel=.6, sec=3.5):
    """Felted hammers on slightly stiff strings, two decays per partial."""
    f = hz(m)
    B = .00032 * 2 ** ((m - 60) / 12)
    t = tt(sec)
    y = np.zeros((2, len(t)))
    for k in range(1, 15):
        fk = f * k * np.sqrt(1 + B * k * k)
        if fk > 9000:
            break
        a = np.exp(-k * (.62 - .38 * vel)) * (1 if k > 1 else .85)
        d = 2.6 * 2 ** (-(m - 60) / 22) / (1 + .32 * (k - 1))
        e = .72 * np.exp(-t / (d * .28)) + .28 * np.exp(-t / d)
        p = r.uniform(0, 6)
        y += np.stack([np.sin(2 * np.pi * fk * .99985 * t + p), np.sin(2 * np.pi * fk * 1.00025 * t + p + .5)]) * a * e
    y *= np.minimum(1, t / .0035)
    k = lp(white(r, .05), 900) * exp_env(.05, .012) * .5 * vel
    y[:, :len(k)] += k
    side = np.clip((m - 60) / 40, -.5, .5)
    return fade(y * np.array([[1 - side * .5], [1 + side * .5]]) * vel * .22, .0005, .3)


@cached
def taiko(r, vel=.8, size=1.0):
    """A skin a metre wide: the pitch sags, the shell knocks, the room moves."""
    sec = 1.5
    f = 58 / size * r.uniform(.98, 1.02)
    y = thump(sec, f * 2.6, f, .3, .022) + modal(sec, [(f * 1.59, .16, .5), (f * 2.14, .12, .35), (f * 2.65, .09, .28), (f * 3.5, .05, .2)], r, .01) * .7
    s = bp(white(r, .06), 500, 3600) * exp_env(.06, .012, .0004) * (.3 + .9 * vel)
    y = mix((0, y), (0, s), (0, modal(.08, [(410, .014, 1), (830, .008, .6)], r, .03), .35 * vel))
    return pan(sat(y, 1.2 + vel) * vel * .8, r.uniform(-.25, .25))


@cached
def boom(r, vel=1.0):
    """The low hit under a cut: felt first, heard after."""
    y = thump(3.2, 96, 29, .8, .06) + lp(colored(r, 3.2, 5), 110) * exp_env(3.2, .6, .004) * .7 + lp(white(r, 3.2), 900) * exp_env(3.2, .05) * .7
    return np.stack([y, y]) * vel * .8


@cached
def snare(r, vel=.6):
    y = modal(.3, [(188, .05, 1), (332, .035, .7), (470, .02, .4)], r, .02) * .6 + bp(white(r, .3), 1500, 9000) * exp_env(.3, .075, .0006)
    return pan(y * vel * .45, .12)


@cached
def tick(r, vel=.5, f=5200):
    y = hp(white(r, .08), f) * exp_env(.08, .016, .0004) + metal(r, .08, f * .8, .5, .01, 4) * .2
    return pan(y * vel * .3, r.uniform(-.5, .5))


@cached
def anvil(r, vel=.6, f=520):
    y = metal(r, 1.4, f, 1.3, .28, 11, 1.1)
    return pan(sat(y, 1.8) * vel * .3, r.uniform(-.4, .4))


@cached
def cymbal(r, sec=2.2, swell=False):
    x = sum(np.sign(sine(f * r.uniform(.98, 1.02), n_of(sec), r.random())) for f in [263, 400, 421, 474, 587, 845]) * .12 + white(r, sec)
    x = np.stack([hp(x, 3800), hp(np.roll(x, 311), 4100)])
    u = np.linspace(0, 1, x.shape[1])
    return fade(x * (u ** 2.6 if swell else np.exp(-u * 5)) * .3, .001, .02 if swell else .3)


@cached
def bass(r, m, sec, vel=.7, cut=420):
    n = n_of(sec + .08)
    t = np.arange(n) / SR
    y = sine(hz(m), n) * .9 + svf(saw(hz(m), n) + saw(hz(m) * 1.004, n), cut * (.5 + np.exp(-t / .1)), 1.4) * .5
    y *= np.minimum(1, t / .006) * np.where(t < sec, 1, np.exp(-(t - sec) / .02))
    return np.stack([y, y]) * vel * .32


@cached
def growl_bass(r, m, sec, vel=.7):
    """Low strings through a driven stack: the bosses' own colour."""
    n = n_of(sec + .15)
    t = np.arange(n) / SR
    out = []
    for d in (-1, 1):
        x = sum(saw(hz(m + k) * 2 ** (d * c / 1200), n, r.random()) for k, c in [(0, 5), (0, -7), (7, 4)])
        x = sat(hp(x, 90), 7) * np.minimum(1, t / .004)
        out.append(bp(x, 80, 2900 + 1500 * vel) + bp(x, 700, 1500) * .5)
    y = np.stack(out) * np.where(t < sec, np.exp(-t / (sec * 2.2)), np.exp(-(t - sec) / .03))
    return fade(y / 3 * vel * .5, .001, .02)


@cached
def braam(r, m, sec=3.0, vel=1.0):
    return sum(brass(m + k, sec, vel, .05, .8) * g for k, g in [(0, 1), (-12, .9), (7, .5)])


@cached
def drone(r, m, sec, bright=.4, cold=.5):
    """A bed that is never still: a few strings of one note breathing apart."""
    n = n_of(sec)
    out = np.zeros((2, n))
    for k, g in [(0, 1), (0, .8), (12, .4), (7, .3), (19, .14 * cold)]:
        x = saw(hz(m + k) * (1 + wander(r, sec, .4, .0016)), ph=r.random())
        c = 90 + (260 + 900 * bright) * np.clip(1 + .7 * wander(r, sec, .16, 1.0), .15, 3)
        out += pan(svf(x, c, 1.1) * g * np.clip(1 + .4 * wander(r, sec, .25, 1.0), .1, 2), r.uniform(-.8, .8))
    s = sine(hz(m - 12) if m > 34 else hz(m), n) * .5
    air = bp(colored(r, sec, 3), 300, 2600) * np.clip(.5 + .5 * wander(r, sec, .2, 1.0), 0, 2) * .09 * cold
    return (out * .5 + s + air) * .22


@cached
def bowed_metal(r, f, sec=5.0, vel=.5):
    """A rod drawn over a rusty plate, somewhere in the dark."""
    t = tt(sec)
    e = np.sin(np.pi * np.linspace(0, 1, len(t)) ** 1.4) ** 1.5
    y = np.zeros(len(t))
    for k in (1, 1.517, 2.093, 2.741, 3.62, 4.87):
        y += np.sin(2 * np.pi * np.cumsum(f * k * (1 + wander(r, sec, 1.4, .004))) / SR + r.uniform(0, 6)) / k * np.clip(1 + wander(r, sec, 3, .6), 0, 3)
    return pan(y * e * vel * .09, r.uniform(-.8, .8))


@cached
def riser(r, sec=3.0, m=50):
    u = np.linspace(0, 1, n_of(sec))
    x = svf(white(r, sec), 300 + 6500 * u ** 2.5, 1.6, 'band') * u ** 2.2 * .5
    s = sum(saw(hz(m + k) * 2 ** (u ** 2 * 1.0), ph=r.random()) for k in (0, .13, 7)) * u ** 2.4 * .08
    return np.stack([x + s, np.roll(x, 400) + s])


@cached
def heart(r, vel=.8):
    y = mix((0, thump(.3, 95, 44, .07, .02)), (.24, thump(.3, 80, 38, .06, .02), .65))
    return np.stack([y, y]) * vel * .8


# ── The page ─────────────────────────────────────────────────────
class Page:
    """A piece being written: signals laid on a dry and a hall bus, times
    in beats (or seconds with sec=True)."""

    def __init__(self, bpm, beats, tail=5.0):
        self.b = 60.0 / bpm
        self.len = beats * self.b
        self.n = n_of(self.len + tail)
        self.dry = np.zeros((2, self.n))
        self.wet = np.zeros((2, self.n))

    def add(self, at, x, g=1.0, hall=.3, sec=False):
        i = int(round((at if sec else at * self.b) * SR))
        if i < 0:
            x, i = x[..., -i:], 0
        x = x[..., :max(0, self.n - i)]
        self.dry[:, i:i + x.shape[-1]] += x * g
        self.wet[:, i:i + x.shape[-1]] += x * g * hall

    def out(self, loop=True, warmth=0.0, tail=3.0):
        from scipy.signal import fftconvolve
        from .dsp import space
        ir = space('hall')
        w = np.stack([fftconvolve(self.wet[c], ir[c]) for c in range(2)]) * 1.1
        w = hp(w, 140)
        y = w
        y[:, :self.n] += self.dry
        y = hp(y, 28)
        y = wrap(y, self.len) if loop else fade(y[:, :n_of(self.len + tail)], .002, min(tail, 2.5))
        y = squash(y, -20 + 20 * np.log10(np.max(np.abs(y)) + 1e-9), 2.0, .02, .25)
        return tilt(y, 2500, warmth)


# ── Material ─────────────────────────────────────────────────────
CH = {'Dm': (38, (50, 57, 62, 65)), 'Bb': (34, (46, 53, 58, 62)), 'Gm': (31, (43, 50, 58, 62)), 'A': (33, (45, 52, 57, 61)), 'C': (36, (48, 55, 60, 64)),
      'F': (29, (41, 53, 57, 60)), 'Eb': (39, (51, 55, 58, 63)), 'D': (38, (50, 57, 62, 66)), 'G': (31, (43, 50, 59, 62)), 'Am': (33, (45, 52, 57, 60)), 'E0': (40, (52, 55, 58, 61))}
# The theme: (beats, note) over Dm Bb Gm A | Dm Bb C Dm, two bars each.
THEME = [(2, 69), (1, 65), (1, 64), (3, 62), (1, 64), (2, 65), (1, 62), (1, 65), (3, 70), (1, 69), (2, 67), (1, 70), (1, 69), (3, 67), (1, 65), (2, 64), (1, 65), (1, 64), (4, 61),
         (2, 69), (1, 74), (1, 72), (3, 69), (1, 65), (2, 74), (1, 72), (1, 70), (3, 65), (1, 67), (2, 67), (1, 72), (1, 70), (2, 67), (2, 64), (1.5, 65), (.5, 64), (2, 62), (4, 62)]
THEME_CH = ['Dm', 'Bb', 'Gm', 'A', 'Dm', 'Bb', 'C', 'Dm']


def melody(p, notes, play, at=0.0, stretch=1.0, shift=0, g=1.0, hall=.4):
    for d, m in notes:
        if m:
            p.add(at, play(m + shift, d * stretch), g, hall)
        at += d * stretch
    return at


def title(r):
    p = Page(64, 64)
    p.add(0, drone(26, p.len + 1, .25, .8), .5, .2)
    for i, c in enumerate(THEME_CH):
        root, tones = CH[c]
        for k, m in enumerate(tones):
            p.add(i * 8 - .3, strings(m, 8 * p.b, .3 + .16 * (i >= 4), 1.4, 1.6), .55, .5)
        p.add(i * 8, bass(root, 7.5 * p.b, .5, 160), .5, .1)
        # Left hand, broken and quiet.
        for k, s in enumerate([0, 2, 3, 2, 1, 2, 3, 2]):
            p.add(i * 8 + k, piano(tones[s], .3 + .08 * (k == 0), 3.0), .55, .45)
        if i >= 4:
            p.add(i * 8, choir(tones[2], 8 * p.b, 'u', .5, 1.6, 1.6), .5, .7)
            p.add(i * 8, choir(tones[3], 8 * p.b, 'o', .4, 1.6, 1.6), .4, .7)
        if i % 2 == 0:
            p.add(i * 8, boom(.5), .35, .4)
    melody(p, THEME, lambda m, d: piano(m, .62, 4.0), g=1.0, hall=.6)
    # A lone violin answers in the second half.
    melody(p, THEME[19:], lambda m, d: strings(m, d * p.b, .5, .16, .4, 0.0, 2), at=32, g=.55, hall=.8)
    for b, f in [(6, 311), (22, 415), (45, 277)]:
        p.add(b, bowed_metal(f, 6.0, .35), .6, .9)
    return p.out(warmth=-1)


def command(r):
    p = Page(60, 48)
    ch = ['Dm', 'Dm', 'Bb', 'F', 'Gm', 'A', 'Dm', 'Bb', 'F', 'C', 'Gm', 'A']
    p.add(0, drone(38, p.len + 1, .12, .4), .35, .2)
    for i, c in enumerate(ch):
        root, t = CH[c]
        for m in t[:3]:
            p.add(i * 4 - .2, strings(m, 4 * p.b, .24, 1.2, 1.5, 0.0, 5), .55, .5)
        for b in (0, 1.5, 2.5):
            p.add(i * 4 + b, bass(root + 12 * (b == 2.5), .28, .45 if b else .6, 260), .5, .08)
        for b in range(8):                                  # the clock on the wall
            p.add(i * 4 + b * .5, tick(.3 if b % 2 else .5, 6400), .3, .15)
    for at, m, v in [(2, 69, .4), (3, 65, .35), (4, 64, .4), (8, 65, .4), (9, 62, .3), (11, 65, .3), (14, 60, .35), (16, 62, .4), (18, 58, .3), (20, 57, .4), (23, 61, .3), (26, 69, .45), (27, 74, .45), (28, 72, .4), (30, 65, .3), (33, 69, .4),
                     (34, 67, .3), (36, 64, .4), (38, 67, .35), (40, 62, .4), (42, 65, .35), (44, 64, .4), (46, 61, .35)]:
        p.add(at, piano(m, v, 4.0), .8, .7)
    p.add(24, strings(50, 8, .4, 1.5, 1.5, 0.0, 3), .5, .5)
    p.add(32, strings(48, 7, .4, 1.5, 1.5, 0.0, 3), .5, .5)
    return p.out(warmth=-2)


SIEGE_CH = ['Dm', 'Dm', 'Bb', 'C', 'Dm', 'Gm', 'Bb', 'A']
BOSS_CH = ['Dm', 'Eb', 'Dm', 'Eb', 'Gm', 'Eb', 'E0', 'A']
OST = [0, 0, 12, 0, 7, 0, 12, 3]


def siege(r, level, boss=False):
    p = Page(100, 64)
    ch = BOSS_CH if boss else SIEGE_CH
    p.add(0, drone(38, p.len + 1, .2 + .15 * level, .7), .5, .2)
    for i, c in enumerate(ch):
        root, t = CH[c]
        lo = root if root >= 33 else root + 12
        minor3 = 3 if c in ('Dm', 'Gm', 'E0', 'Am') else 4
        for m in t[:3] if level < 2 else t:
            p.add(i * 8 - .15, strings(m, 8 * p.b, .3 + .14 * level, .7, .8, .35 if level == 2 else 0.0), .5, .4)
        for bar in range(2):
            b0 = i * 8 + bar * 4
            if level == 0:
                p.add(b0, taiko(.55, 1.2), .7, .5)
                p.add(b0 + .75, taiko(.32, 1.2), .6, .5)
                for k in range(4):
                    p.add(b0 + k + .5, tick(.35, 5200), .3, .3)
                p.add(b0, bass(lo, 1.0, .5, 220), .6, .1)
                if bar == 1:
                    p.add(b0 + 3, spiccato(lo + 12, .35), .5, .6)
                    p.add(b0 + 3.5, spiccato(lo + 12 + minor3, .35), .5, .6)
            else:
                step = .5 if level == 1 else .25
                for k in range(int(4 / step)):
                    o = OST[k % 8]
                    o = minor3 if o == 3 else o
                    acc = .85 if k % (4 if level == 2 else 4) == 0 else .5
                    p.add(b0 + k * step, spiccato(lo + 12 + o, acc * (.8 if level == 1 else .9)), .72, .3)
                    if level == 2 and k % 2 == 0:
                        p.add(b0 + k * step, spiccato(lo + 24 + o, acc * .7), .4, .35)
                hits = [(0, .9), (1.5, .6), (2.5, .75), (3.5, .45)] if level == 1 else [(0, 1.0), (.75, .6), (1.5, .8), (2, .7), (2.5, .9), (3.25, .6), (3.5, .75)]
                for b, v in hits:
                    p.add(b0 + b, taiko(v, 1.0 if b in (0, 2.5) else .78), .85, .4)
                for k in range(8):
                    p.add(b0 + k * .5, tick(.6 if k % 2 else .3), .35, .15)
                if level == 2:
                    for b in (1, 3):
                        p.add(b0 + b, snare(.7), .5, .4)
                    p.add(b0 + (2.5 if bar else 0), anvil(.5, 540), .32, .5)
                for k in range(8):
                    p.add(b0 + k * .5, bass(lo, .2, .75 if k % 4 == 0 else .55, 380 + 260 * level), .62, .05)
            if boss:
                p.add(b0, growl_bass(lo if lo < 44 else lo - 12, .5, .9), .55, .15)
                p.add(b0 + 1.5, growl_bass(lo if lo < 44 else lo - 12, .22, .7), .5, .15)
                p.add(b0 + 2.5, growl_bass((lo if lo < 44 else lo - 12) + (1 if bar else 0), .6, .8), .5, .15)
        if boss and i % 2 == 0:
            p.add(i * 8, braam(38, 2.6, .85), .42, .6)
            p.add(i * 8 + 4, brass(68, .5, .7, .03), .3, .7)
            p.add(i * 8 + 4, brass(62, .5, .7, .03), .3, .7)
        if boss:
            p.add(i * 8, choir(t[3], 8 * p.b, 'a', .6, .8, .8), .4, .7)
            p.add(i * 8, choir(t[2] - 12, 8 * p.b, 'o', .6, .8, .8), .4, .7)
    if level == 1 and not boss:
        for i in (2, 3, 6, 7):
            p.add(i * 8, brass(CH[ch[i]][1][1], 3.6, .45, .5, .6), .45, .6)
    if level == 2 and not boss:
        # The theme in long notes over the charge.
        at = 0
        for d, m in [(6, 69), (2, 65), (4, 64), (4, 62), (6, 65), (2, 70), (8, 67), (6, 69), (2, 72), (6, 70), (2, 69), (6, 65), (2, 67), (8, 64)]:
            p.add(at, brass(m - 12, d * p.b * .95, .75, .07, .3), .62, .5)
            p.add(at, brass(m, d * p.b * .95, .5, .1, .3), .3, .6)
            at += d
        for i in range(8):
            p.add(i * 8, choir(CH[ch[i]][1][3], 8 * p.b, 'a', .5, .8, .8), .35, .7)
        p.add(60, cymbal(4 * p.b, True), .5, .3)
        p.add(0, cymbal(2.4), .45, .4)
    return p.out(warmth=0)


def siege_low(r, level):
    """The wall is giving way: two notes a semitone apart, shivering."""
    p = Page(100, 8)
    for m, g in [(74, .5), (75, .45), (62, .3)]:
        p.add(0, strings(m, p.len + .6, .55 + .1 * level, .01, .4, 1.0, 6), g, .5)
    for b in range(0, 8, 2):
        p.add(b, heart(.9), .8, .1)
    return p.out()


SORTIE_CH = ['Dm', 'Dm', 'Eb', 'Dm', 'Bb', 'Gm', 'Eb', 'A']


def sortie(r, level):
    p = Page(76, 64)
    p.add(0, drone(38, p.len + 1, .1 + .12 * level, 1.0), .7, .25)
    for b, f, v in [(1, 247, .5), (9, 370, .35), (17, 196, .55), (27, 523, .25), (34, 294, .5), (43, 415, .35), (52, 233, .55), (58, 622, .2)]:
        p.add(b, bowed_metal(f, 5.5, v), .8, 1.0)
    for b, m, v in [(4, 74, .3), (5.5, 75, .25), (20, 69, .3), (30, 81, .2), (31, 80, .2), (38, 74, .3), (39.5, 77, .25), (50, 70, .3), (60, 73, .28), (61.5, 74, .25)]:
        p.add(b, piano(m, v, 4.0), .75, 1.1)                 # keys in an empty flat
    for i, c in enumerate(SORTIE_CH):
        root, t = CH[c]
        lo = root if root >= 33 else root + 12
        for m in t[:2 + (level > 0)]:
            p.add(i * 8 - .3, strings(m, 8 * p.b, .2 + .1 * level, 2.0, 2.0, .3 * (level == 2)), .5, .6)
        p.add(i * 8, boom(.4), .3, .5)
        if level == 0:
            p.add(i * 8 + 4, heart(.35), .5, .3)
            continue
        for bar in range(2):
            b0 = i * 8 + bar * 4
            for k in range(8):
                if level == 2 or k in (0, 3, 6):
                    p.add(b0 + k * .5, bass(lo, .22, .7 if k == 0 else .5, 300 + 200 * level), .7, .08)
            for k in range(16 if level == 2 else 8):
                q = 4 / (16 if level == 2 else 8)
                p.add(b0 + k * q, tick(.55 if k % 4 == 2 else .28, 6000), .32, .25)
            for b, v in ([(0, .6), (2.75, .4)] if level == 1 else [(0, .95), (1.5, .6), (2.5, .8), (3.25, .5), (3.75, .55)]):
                p.add(b0 + b, taiko(v, 1.1), .85, .5)
            if level == 2:
                for k in range(8):
                    p.add(b0 + k * .5, spiccato(lo + 12 + [0, 12, 1, 12, 0, 12, 3, 1][k], .75 if k % 4 == 0 else .5), .65, .35)
                p.add(b0 + 1, snare(.5), .4, .5)
                p.add(b0 + 3, snare(.55), .4, .5)
        if level == 2 and i % 2:
            p.add(i * 8, brass(lo + 12, 2.8, .65, .25, .6), .5, .6)
    return p.out(warmth=-1)


FINALE_CH = ['Dm', 'Bb', 'F', 'C', 'Dm', 'Bb', 'Gm', 'A']


def finale(r, level):
    p = Page(116, 64)
    p.add(0, drone(38, p.len + 1, .4, .6), .4, .2)
    p.add(0, cymbal(2.4), .5, .4)
    for i, c in enumerate(FINALE_CH):
        root, t = CH[c]
        lo = root if root >= 33 else root + 12
        th = 3 if c in ('Dm', 'Gm') else 4
        for m in t:
            p.add(i * 8 - .1, strings(m, 8 * p.b, .5, .4, .6), .5, .4)
        for bar in range(2):
            b0 = i * 8 + bar * 4
            for k in range(16):
                o = [0, 7, 12, 7, 12 + th, 12, 7, 12][k % 8]
                p.add(b0 + k * .25, spiccato(lo + 12 + o, .85 if k % 4 == 0 else .5), .55, .3)
            for b, v in ([(0, .9), (1, .5), (1.5, .7), (2.5, .8), (3, .5)] if level == 0 else [(0, 1.0), (.5, .5), (1, .7), (1.5, .8), (2, .8), (2.5, 1.0), (3, .7), (3.25, .5), (3.5, .8)]):
                p.add(b0 + b, taiko(v, .95), .85, .35)
            for b in (1, 3):
                p.add(b0 + b, snare(.8), .55, .35)
            for k in range(8):
                p.add(b0 + k * .5, tick(.6 if k % 2 else .35), .35, .1)
                p.add(b0 + k * .5, bass(lo, .18, .8 if k % 4 == 0 else .6, 650), .65, .05)
            if level:
                p.add(b0, growl_bass(lo if lo < 44 else lo - 12, .9, .7), .35, .15)
                p.add(b0 + 2.5, growl_bass(lo if lo < 44 else lo - 12, .5, .7), .35, .15)
        if level:
            p.add(i * 8, choir(t[3], 8 * p.b, 'a', .6, .5, .6), .45, .7)
            p.add(i * 8, choir(t[2], 8 * p.b, 'a', .6, .5, .6), .4, .7)
    at = 0
    for d, m in [(3, 69), (1, 74), (3, 72), (1, 69), (3, 70), (1, 74), (4, 77), (3, 72), (1, 69), (4, 72), (3, 67), (1, 72), (4, 76),
                 (3, 69), (1, 74), (3, 72), (1, 69), (3, 70), (1, 74), (4, 77), (3, 74), (1, 70), (4, 67), (4, 69), (4, 73)]:
        p.add(at, brass(m - 12, d * p.b * .93, .75, .05, .25), .62, .5)
        if level:
            p.add(at, brass(m, d * p.b * .93, .6, .05, .25), .4, .5)
        at += d
    return p.out(warmth=0)


# ── Marks ────────────────────────────────────────────────────────
def victory(r):
    p = Page(66, 9, 5)
    for i, c in enumerate([('Bb', 0, 1.8), ('C', 2, 1.8), ('D', 4, 4.6)]):
        root, t = CH[c[0]]
        for m in t:
            p.add(c[1], strings(m, c[2] * p.b, .6, .25, 1.2), .6, .5)
            p.add(c[1], brass(m, c[2] * p.b, .55 + .1 * (i == 2), .15, 1.0), .42, .6)
        p.add(c[1], bass(root, c[2] * p.b, .7, 300), .5, .1)
        p.add(c[1], taiko(.8, 1.1), .8, .6)
    p.add(4, boom(.9), .6, .5)
    p.add(4, cymbal(3.5), .6, .5)
    for m in (62, 66, 69):
        p.add(4, choir(m, 5 * p.b, 'a', .7, .5, 1.5), .5, .8)
    for at, m in [(0, 70), (1, 74), (2, 72), (3, 76), (4, 78), (5.5, 81)]:
        p.add(at, brass(m - 12, .9 * p.b * (1 if at < 4 else 1.6), .75, .05, .5), .55, .6)
        p.add(at, piano(m, .7), .5, .7)
    return p.out(False, tail=1.6)[:, :n_of(9.8)]


def defeat(r):
    p = Page(56, 9, 5)
    p.add(0, boom(1.0), .8, .6)
    p.add(0, braam(26 + 12, 2.5, .7), .5, .7)
    p.add(0, drone(26, 11, .15, 1.0), .6, .3)
    for at, d, m in [(1.5, 1.5, 69), (3, 1, 65), (4, 1, 64), (5, 4, 61)]:
        p.add(at, strings(m, d * p.b, .5, .25, 1.0, 0.0, 3), .8, .8)
        p.add(at, piano(m - 12, .45, 4.0), .7, .8)
    for m in (45, 52):
        p.add(5, strings(m, 4 * p.b, .4, .8, 1.5), .6, .6)
    return p.out(False, tail=2.6)


def wave_cleared(r):
    p = Page(100, 4, 3)
    for at, d, ms in [(0, .9, (50, 57, 62, 65)), (1, .9, (48, 55, 60, 67)), (2, 1.8, (50, 57, 62, 66, 69))]:
        for m in ms:
            p.add(at, brass(m, d * p.b, .6, .04, .5), .5, .5)
            p.add(at, strings(m + 12, d * p.b, .4, .06, .7), .35, .5)
        p.add(at, taiko(.8), .8, .5)
    return p.out(False, tail=1.6)


def title_hit(r):
    p = Page(60, 3, 4)
    p.add(0, boom(1.0), 1.0, .6)
    p.add(0, taiko(1.0, 1.2), .9, .7)
    p.add(0, braam(38, 2.4, .9), .6, .7)
    p.add(0, anvil(.8, 410), .4, .8)
    for m in (62, 65, 69):
        p.add(0, choir(m, 2.4, 'a', .7, .15, 1.6), .5, .9)
    return p.out(False, tail=2.5)


# ── Cutscenes: scored to the second ──────────────────────────────
def cue_intro(r):
    """0 city asleep · 7 the outbreak · 16 police line · 26.5 it falls ·
    32 the convoy · 38.5 Fort Omega · 43.2 the title."""
    p = Page(60, 50, 2)
    A = lambda t, x, g=1.0, h=.4: p.add(t, x, g, h, True)
    A(0, drone(38, 8.5, .1, .8), .4)
    for t, m in [(1.0, 69), (2.6, 65), (3.5, 64), (4.4, 62)]:
        A(t, piano(m, .42, 4.0), .9, .9)
    A(3.0, bowed_metal(311, 5.0, .4), .7, 1.0)
    A(4.4, riser(2.7, 50), .7, .3)
    A(7.1, boom(1.0), .9, .5)
    A(7.1, braam(38, 1.6, .7), .5, .6)
    # Panic: semitones, a pulse that will not settle.
    for m in (62, 63, 68):
        A(7.2, strings(m, 8.6, .55, .8, .4, 1.0), .4, .5)
    A(7.1, drone(26, 9.5, .35, 1.0), .7)
    for k in range(int(8.8 / .3)):
        A(7.2 + k * .3, spiccato(38 + [0, 0, 1, 0, 0, 3, 0, 1][k % 8], .55 + .3 * (k % 8 == 0) + k * .006), .6 + k * .012, .3)
    for t in (8.4, 10.6, 12.1, 13.8, 15.2):
        A(t, taiko(.75, 1.1), .8, .5)
    A(13.6, riser(2.4, 55), .7, .3)
    # Containment: marching order, for as long as it lasts.
    A(16.0, taiko(1.0, 1.1), 1.0, .6)
    A(16.0, cymbal(2.4), .5, .4)
    beat = .5
    for k in range(20):
        t0 = 16.0 + k * beat
        A(t0, taiko(.85 if k % 4 == 0 else .5, 1.0), .75, .4)
        A(t0 + .25, snare(.45), .35, .3)
        for q in range(2):
            A(t0 + q * .25, spiccato([38, 38, 34, 36, 33][k // 4] + 12 + [0, 7][q] + 12 * (k % 2), .7), .6, .3)
        A(t0, bass([38, 38, 34, 36, 33][k // 4], .3, .7, 420), .6, .05)
    for t, d, m in [(16, 1.5, 57), (17.5, .5, 53), (18, 2, 52), (20, 1.5, 58), (21.5, .5, 57), (22, 2, 55), (24, 2.3, 61)]:
        A(t, brass(m, d * .95, .7, .06, .3), .6, .5)
        A(t, brass(m + 12, d * .95, .45, .08, .3), .3, .6)
    A(23.6, riser(2.9, 57), .8, .3)
    # Collapse: everything stops at once; one voice left.
    A(26.5, boom(1.0), 1.1, .6)
    A(26.5, braam(37, 2.2, .8), .5, .7)
    A(26.6, drone(26, 7.0, .15, 1.0), .6)
    for t, d, m in [(27.4, 1.6, 74), (29.0, .8, 70), (29.8, 2.6, 69)]:
        A(t, choir(m, d, 'a', .7, .35, 1.0), .7, 1.0)
        A(t, strings(m - 12, d, .5, .3, .9, 0.0, 3), .5, .8)
    # The convoy: a pulse, wheels, the theme gathering.
    for k in range(26):
        t0 = 32.0 + k * .25
        A(t0, spiccato([38, 34, 41, 36][min(3, k // 8)] + 12 + [0, 7, 12, 7][k % 4], .4 + .01 * k), .55, .3)
        if k % 4 == 0:
            A(t0, taiko(.5 + .012 * k, 1.1), .7, .5)
            A(t0, bass([38, 34, 41, 36][min(3, k // 8)], .7, .6, 260), .6, .05)
    for t, d, ms in [(32, 2, (50, 57, 65)), (34, 2, (46, 53, 62)), (36, 2, (53, 57, 65)), (38, 1.2, (48, 55, 64))]:
        for m in ms:
            A(t, strings(m, d, .4, .5, .8), .5, .5)
    # The fort: the theme, whole, in the brass.
    A(38.5, taiko(.8, 1.2), .9, .6)
    for t, d, ms in [(38.6, 2.3, (50, 57, 62, 65)), (40.9, 2.2, (46, 53, 58, 65))]:
        for m in ms:
            A(t, strings(m, d, .5, .5, .8), .5, .5)
    for t, d, m in [(38.8, 1.0, 69), (39.8, .5, 65), (40.3, .5, 64), (40.8, 1.2, 62), (42.0, .5, 65), (42.5, .6, 67)]:
        A(t, brass(m - 12, d * .97, .6, .1, .4), .65, .6)
    A(41.2, riser(2.0, 50), .6, .3)
    A(43.2, boom(1.0), 1.2, .6)
    A(43.2, taiko(1.0, 1.2), 1.1, .7)
    A(43.2, cymbal(4.0), .6, .5)
    for m in (38, 50, 57, 62, 65, 69):
        A(43.2, brass(m, 3.6, .75, .05, 1.8), .5, .7)
        A(43.2, strings(m, 4.6, .6, .1, 2.2), .45, .6)
    for m in (62, 65, 69):
        A(43.2, choir(m, 4.2, 'a', .8, .2, 2.2), .55, .9)
    for t, m in [(47.6, 69), (48.5, 62)]:
        A(t, piano(m, .4, 4.0), .8, 1.0)
    return p.out(False, tail=1.5)


def cue_defeat(r):
    """0 the breach · 5 overrun · 12 last stand · 18.5 silence, and a voice
    on the radio nobody answers, to 36."""
    p = Page(60, 36, 2)
    A = lambda t, x, g=1.0, h=.4: p.add(t, x, g, h, True)
    A(0, boom(1.0), 1.0, .6)
    A(0, drone(26, 19, .3, 1.0), .7)
    for t in (.4, 1.2, 2.2, 3.1, 3.9, 4.5):
        A(t, taiko(.9, 1.2), .8, .5)
    for m in (50, 51, 57):
        A(.2, strings(m, 4.8, .5, 1.5, .4, 1.0), .45, .5)
    A(2.8, riser(2.2, 50), .6, .3)
    for k in range(int(7 / .25)):
        t0 = 5.0 + k * .25
        A(t0, spiccato([38, 39, 38, 36][k // 8] + 12 + [0, 12, 1, 12][k % 4], .8), .6, .3)
        if k % 2 == 0:
            A(t0, bass([38, 39, 38, 36][k // 8], .22, .7, 480), .6, .05)
        if k % 8 in (0, 3, 6):
            A(t0, taiko(.9, 1.0), .85, .4)
    for t, d, m in [(5, 1.8, 62), (7, 1.8, 63), (9, 1.8, 62), (11, 1.0, 60)]:
        A(t, brass(m, d, .7, .08, .3), .5, .5)
        A(t, brass(m - 5, d, .7, .08, .3), .4, .5)
    # Last stand: the theme once more, too slow, too alone.
    A(12.0, boom(.9), .8, .6)
    for t, d, m in [(12.2, 1.6, 69), (13.8, .8, 65), (14.6, .8, 64), (15.4, 2.8, 62)]:
        A(t, strings(m, d, .7, .2, .8), .8, .7)
        A(t, brass(m - 12, d, .5, .15, .5), .45, .7)
    for t, ms in [(12, (50, 57, 65)), (14, (46, 53, 62)), (16, (43, 50, 58))]:
        for m in ms:
            A(t, strings(m, 2.0, .45, .4, .8), .5, .5)
    A(18.5, boom(1.0), 1.0, .7)
    A(18.7, drone(26, 17.5, .06, 1.0), .5)
    for t, m, v in [(20.5, 69, .4), (22.1, 65, .35), (23.7, 64, .35), (25.5, 61, .4), (29.5, 69, .3), (31.2, 65, .28), (33.0, 62, .3)]:
        A(t, piano(m, v, 4.5), .8, 1.1)
    A(24, bowed_metal(233, 7.0, .5), .7, 1.0)
    for m in (50, 57, 65):
        A(27, strings(m, 7.0, .25, 3.0, 2.0), .5, .7)
    return p.out(False, tail=1.5)


def cue_extraction(r, good):
    """The roof · 9.8 lift-off · 16.2 the card."""
    p = Page(60, 21, 2)
    A = lambda t, x, g=1.0, h=.4: p.add(t, x, g, h, True)
    if not good:
        A(0, drone(26, 21, .12, 1.0), .7)
        A(0, boom(.8), .7, .6)
        for t, d, m in [(1, 2, 69), (3, 1.2, 65), (4.2, 1.2, 64), (5.4, 3.5, 61), (9.5, 2, 65), (11.5, 1.4, 62), (12.9, 3.2, 58)]:
            A(t, strings(m, d, .45, .4, 1.2, 0.0, 3), .8, .9)
        for t, ms in [(1, (50, 57)), (5.4, (45, 52)), (9.5, (46, 53)), (12.9, (43, 50))]:
            for m in ms:
                A(t, strings(m, 4.0, .3, 1.0, 1.4), .6, .6)
        A(8, bowed_metal(277, 6.0, .5), .7, 1.0)
        A(16.2, boom(1.0), 1.0, .7)
        for m in (38, 50, 53, 57):
            A(16.2, strings(m, 3.6, .35, .3, 2.0), .6, .7)
        A(17.2, piano(62, .4, 4.5), .9, 1.0)
        return p.out(False, tail=1.5)
    A(0, drone(38, 10, .3, .5), .5)
    seq = [(0, 38), (2.45, 34), (4.9, 41), (7.35, 36)]
    for t0, root in seq:
        for k in range(8):
            A(t0 + k * 2.45 / 8, spiccato(root + 12 + [0, 7, 12, 7, 12, 7, 12, 7][k], .45 + t0 * .04), .55, .35)
        A(t0, taiko(.5 + t0 * .05, 1.1), .8, .5)
        for m in (root + 12, root + 19, root + 24):
            A(t0, strings(m, 2.4, .35 + t0 * .03, .5, .6), .5, .5)
    for t, d, m in [(1, 1.8, 69), (2.8, .8, 65), (3.6, 1.2, 64), (4.9, 2.2, 69), (7.35, 1.2, 67), (8.5, 1.2, 72)]:
        A(t, strings(m, d, .5, .2, .6, 0.0, 3), .7, .7)
    A(8.0, riser(1.8, 50), .5, .3)
    # Off the ground: the theme turns to major.
    A(9.8, boom(.9), .9, .6)
    A(9.8, cymbal(3.0), .5, .5)
    for t, d, c in [(9.8, 2.1, 'Bb'), (11.9, 2.1, 'C'), (14.0, 2.2, 'Gm'), (16.2, 4.5, 'D')]:
        root, ms = CH[c]
        for m in ms:
            A(t, strings(m, d, .6, .25, .9), .55, .55)
            A(t, brass(m, d, .5, .2, .6), .35, .6)
        A(t, choir(ms[3], d, 'a', .6, .4, 1.2), .5, .8)
        A(t, bass(root, d, .6, 220), .5, .05)
        A(t, taiko(.85, 1.1), .9, .6)
    for t, d, m in [(9.8, 1.4, 74), (11.2, .7, 77), (11.9, 1.4, 76), (13.3, .7, 72), (14.0, 1.2, 74), (15.2, 1.0, 79), (16.2, 4.2, 78)]:
        A(t, brass(m - 12, d, .75, .06, .5), .6, .6)
        A(t, strings(m, d, .6, .12, .8), .55, .6)
    A(16.2, boom(.9), .9, .6)
    A(16.2, cymbal(4.0), .55, .5)
    return p.out(False, tail=1.5)


def cue_evac(r):
    p = Page(60, 5.4, 2)
    A = lambda t, x, g=1.0, h=.4: p.add(t, x, g, h, True)
    for k in range(18):
        A(k * .25, spiccato([38, 34, 36][k // 8] + 12 + [0, 7, 12, 7][k % 4], .5 + .02 * k), .55, .35)
        if k % 4 == 0:
            A(k * .25, taiko(.6 + .02 * k, 1.1), .8, .5)
    for t, d, ms in [(0, 2, (50, 57, 65)), (2, 2, (46, 53, 62)), (4, 1.5, (48, 55, 64))]:
        for m in ms:
            A(t, strings(m, d, .45, .3, .7), .55, .5)
    for t, d, m in [(.5, 1, 57), (1.5, .5, 53), (2, 1.5, 58), (4, 1.4, 60)]:
        A(t, brass(m, d, .55, .08, .5), .5, .6)
    return p.out(False, tail=1.4)


def cue_transmission(r):
    """Under the captain's voice: a loop that keeps out of its way."""
    p = Page(60, 24)
    p.add(0, drone(38, p.len + 1, .1, .5), .6, .2)
    for i, c in enumerate(['Dm', 'Bb', 'Gm', 'A']):
        root, t = CH[c]
        for m in t[:3]:
            p.add(i * 6 - .3, strings(m, 6, .22, 1.8, 1.8), .6, .5)
        for b in range(6):
            p.add(i * 6 + b, bass(root if root >= 33 else root + 12, .25, .5 if b % 2 else .65, 200), .5, .05)
            p.add(i * 6 + b + .5, tick(.35, 6400), .25, .2)
        p.add(i * 6 + 2, piano(t[3], .3, 4.5), .7, .9)
    return p.out(warmth=-2)


# name in sounds.json → (piece, loudness, loops?)
MUSIC = {
    'title': (title, -27), 'command': (command, -31),
    **{f'siege.{k}': ((lambda r, k=k: siege(r, k)), [-33, -31, -28.5][k]) for k in range(3)},
    **{f'siege.{k}b': ((lambda r, k=k: siege(r, k, True)), [-31, -29.5, -28][k]) for k in range(3)},
    **{f'sortie.{k}': ((lambda r, k=k: sortie(r, k)), [-33, -30.5, -28][k]) for k in range(3)},
    'finale.0': ((lambda r: finale(r, 0)), -28), 'finale.1': ((lambda r: finale(r, 1)), -26.5),
    **{f'siege.low.{k}': ((lambda r, k=k: siege_low(r, k)), [-37, -36, -35][k]) for k in range(3)},
    'transmission': (cue_transmission, -32),
}
STINGS = {'victory': (victory, -23), 'defeat': (defeat, -24)}
CUES = {'intro': (cue_intro, -27), 'defeat': (cue_defeat, -25), 'extraction': ((lambda r: cue_extraction(r, True)), -24), 'extraction_failure': ((lambda r: cue_extraction(r, False)), -27), 'evac': (cue_evac, -27)}
