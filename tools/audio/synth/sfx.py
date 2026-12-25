"""The synthesized sound effects: kit, steps, places, menus, radio. A
function per sound: takes a random generator (its seed decides the
variation) and returns samples, mono or (2, n). SOUNDS lists name →
(variations, function, loudness), those cut from recordings
(recorded.py) included."""
import numpy as np

from . import recorded
from .dsp import (SR, bp, colored, curve, exp_env, fade, grains, hp, lp, metal, mix, modal, n_of, pan, reverb, sat, saw, sine,
                  svf, thump, tt, wander, white)
from .voice import babble, click_noise, radio, voice


# ── Parts ────────────────────────────────────────────────────────
def scrape(r, sec, f0, f1, level=.3, grit=60):
    """Steel sliding on steel: noise through a moving resonance, juddering."""
    n = n_of(sec)
    x = white(r, sec)
    j = 1 + .6 * np.maximum(0, wander(r, sec, grit, 1.0))
    y = svf(x, np.geomspace(f0, f1, n), 3.2, 'band') + svf(x, np.geomspace(f0 * 2.3, f1 * 2.3, n), 5, 'band') * .5
    return y * j * curve(sec, [(0, 0), (.2, 1), (.75, .8), (1, 0)]) * level


def latch(r, f=2300, weight=.5, bright=1.0):
    """A part locking home."""
    return mix((0, metal(r, .16, f * r.uniform(.96, 1.04), bright, .022), .8), (.0015, metal(r, .12, f * .52, .8, .03), .5),
               (0, thump(.09, 380, 150, .02), weight), (0, hp(white(r, .01), 1500) * exp_env(.01, .0025), .5))


def cloth(r, sec, level=.12):
    x = bp(white(r, sec), 700, 6500, 1)
    return x * np.maximum(0, .3 + wander(r, sec, 26, .5)) * curve(sec, [(0, 0), (.25, 1), (.7, .7), (1, 0)]) * level


def casing(r):
    """Brass on asphalt: tings closer and closer, then a short roll."""
    y, t, gap, v = [], 0.0, r.uniform(.11, .17), 1.0
    f = r.uniform(3700, 4900)
    while gap > .012 and len(y) < 9:
        y.append((t, metal(r, .16, f * r.uniform(.98, 1.03), .8, .05 * v + .012, 6, .8), v * r.uniform(.6, 1)))
        t += gap
        gap *= r.uniform(.5, .68)
        v *= .66
    return reverb(mix(*y), 'street', .05, sec=.3)[0]


def body_fall(r, heavy=1.0):
    """Knees, then the rest, with cloth and gear."""
    d = lambda f, v: mix((0, thump(.22, f * 2.4, f, .05, .02), v), (0, lp(white(r, .14), 700) * exp_env(.14, .035), v * 1.1), (0, cloth(r, .16, .25), v))
    y = mix((0, d(95 / heavy, .55)), (r.uniform(.1, .16), d(70 / heavy, 1.0)), (r.uniform(.27, .34), d(110 / heavy, .3)), (.12, grains(r, .3, 4, lambda u: metal(r, .05, r.uniform(1800, 3600), .6, .012, 5) * .1)))
    return sat(y, 1.2)


def whoosh(r, sec, f0, f1, level=.5, q=1.1):
    n = n_of(sec)
    u = np.linspace(0, 1, n)
    f = f0 + (f1 - f0) * np.sin(np.pi * u ** .8) ** 1.5
    x = colored(r, sec, 2.0)
    y = svf(x, f, q, 'band') + svf(x, f * 2.1, q * 1.4, 'band') * .35
    return y * np.sin(np.pi * u ** .75) ** 2.2 * level


def _pop(r):
    d = r.uniform(.006, .016)
    u = np.linspace(0, 1, n_of(d))
    return np.sin(2 * np.pi * np.cumsum(r.uniform(300, 1100) * (1 + u * r.uniform(-.4, 1.4))) / SR) * np.sin(np.pi * u)


def _snap(r):
    d = r.uniform(.004, .012)
    return bp(white(r, d), 900, 6500) * exp_env(d, d * .3, .0002) * 1.6


# ── The living ───────────────────────────────────────────────────
def scream(r):
    """Terror: a voice pushed past what it can hold, so it breaks and roughens."""
    fem = r.random() < .62
    b = r.uniform(620, 820) if fem else r.uniform(380, 480)
    sec = r.uniform(.9, 1.7)
    v = str(r.choice(['a', 'ae', 'a', 'e']))
    y = voice(r, sec, [(0, b * .7), (.1, b * 1.35), (.35, b * r.uniform(1.4, 1.65)), (.7, b * r.uniform(1.2, 1.5)), (1, b * .7)], [(0, 'uh'), (.1, v), (.8, v), (1, 'uh')], size=.84 if fem else .97, breath=.3, jitter=.02, shimmer=.12,
              sub=[(0, 0), (.25, .1), (.5, r.uniform(.2, .6)), (1, .5)], rough=[(0, .1), (.3, .6), (1, .75)], rough_hz=r.uniform(60, 110), drive=3.0, wob=.018, edge=.8, oq=.5, press=1.6, bw=1.5, env=[(0, 0), (.06, .8), (.3, 1), (.8, .8), (1, 0)])
    p = r.uniform(-.7, .7)
    return fade(reverb(pan(y, p), 'street', .5, .8, sec=1.4)[:, :n_of(sec + .9)], .003, .6)


# ── Kit, steps, places ───────────────────────────────────────────
def step(r, floor):
    """Heel, then sole. floor: asphalt grit, boards, tiles, metal."""
    heel = {'street': (120, .9), 'wood': (150, 1.3), 'tile': (190, .8), 'metal': (170, 1.0)}[floor]
    y = [(0, thump(.09, heel[0] * 2, heel[0], .018), heel[1] * .7), (0, lp(white(r, .03), 2600) * exp_env(.03, .006), .55)]
    if floor == 'street':
        y += [(.01, grains(r, .16, 26, lambda u: _snap(r) * r.uniform(.03, .16) * (1 - u * .6))), (.07, bp(white(r, .06), 900, 5200) * exp_env(.06, .015, .006), .22)]
    elif floor == 'wood':
        y += [(0, modal(.16, [(118, .03, 1), (236, .024, .7), (410, .014, .5)], r, .06), .6), (.075, modal(.08, [(190, .014, 1), (520, .008, .4)], r, .06), .35)]
    elif floor == 'tile':
        y += [(0, modal(.05, [(1250, .006, .6), (2400, .004, .5)], r, .08), .5), (.07, bp(white(r, .05), 1800, 7000) * exp_env(.05, .009, .004), .25)]
    else:
        y += [(0, modal(.35, [(210, .07, 1), (395, .06, .8), (690, .045, .6), (1240, .03, .4)], r, .05), .45), (.08, modal(.15, [(430, .03, 1), (900, .02, .5)], r, .05), .25)]
    y.append((.02, cloth(r, .12, .1)))
    if r.random() < .5:
        y.append((.05, metal(r, .05, r.uniform(2600, 4600), .5, .01, 5), .06))
    return mix(*y)


def door(r):
    """A steel door shouldered open: handle, hinge, frame."""
    creak = _creak(r, .55, 310, 520)
    return reverb(mix((0, latch(r, 1300, .6), .8), (.09, creak, .32), (.1, whoosh(r, .5, 120, 420, .35)), (.62, thump(.3, 190, 58, .07), 1.0), (.62, base_sheet(r), .28)), 'room', .3, sec=.5)[0]


def _creak(r, sec, f0, f1):
    """Stick and slip: a rusty hinge."""
    rate = curve(sec, [(0, 28), (.4, 75), (.8, 48), (1, 20)]) * (1 + wander(r, sec, 9, .2))
    ph = np.cumsum(rate) / SR
    tick = np.diff(np.floor(ph), prepend=0) * r.uniform(.6, 1, len(ph))
    f = f0 + (f1 - f0) * curve(sec, [(0, 0), (.5, 1), (1, .4)])
    y = sum(svf(tick, f * k, 26, 'band') * a for k, a in [(1, 1), (2.13, .8), (3.4, .6), (5.2, .35)])
    return y / (np.max(np.abs(y)) + 1e-9) * curve(sec, [(0, 0), (.1, 1), (.8, .7), (1, 0)])


def base_sheet(r):
    return modal(.7, [(96, .15, 1), (167, .13, .8), (281, .1, .6), (452, .08, .45), (760, .05, .3)], r, .04)


def pickup(r):
    """Gear into the pack: a tin or a magazine, the strap, the flap."""
    y = [(0, cloth(r, .2, .5)), (.05, metal(r, .12, r.uniform(1500, 2300), .8, .03, 7), .4), (.09, thump(.07, 330, 170, .018), .5), (.15, cloth(r, .14, .4)), (.2, latch(r, 3300, .1), .25)]
    return mix(*y)


def crackle(r):
    """Embers."""
    y = grains(r, .7, int(r.integers(14, 26)), lambda u: _snap(r) * r.uniform(.05, .8) ** 1.5 * (1 - u * .4))
    return mix((0, y), (0, bp(colored(r, .7, 4), 60, 500) * curve(.7, [(0, 0), (.2, 1), (1, 0)]), .12))


def ricochet(r):
    f = r.uniform(1900, 3400)
    sec = r.uniform(.35, .6)
    u = np.linspace(0, 1, n_of(sec))
    whine = np.sin(2 * np.pi * np.cumsum(f * (1 - .55 * u ** .6) * (1 + .012 * np.sin(2 * np.pi * 38 * u * sec))) / SR) * np.exp(-u * 4) * .22
    n = svf(white(r, sec), f * (1 - .5 * u ** .6), 9, 'band') * np.exp(-u * 4) * .5
    return reverb(mix((0, metal(r, .07, 2400, 1.3, .014), .8), (0, _snap(r), .9), (.005, whine + n), (.02, grains(r, .2, 7, lambda u: _snap(r) * .15))), 'street', .15, sec=.5)[0]


def whiz(r):
    """Passing close: the crack is behind it, this is the air."""
    sec = .22
    u = np.linspace(-1, 1, n_of(sec))
    env = 1 / (1 + (u * 7) ** 2)
    f = 3400 - 1500 * np.tanh(u * 6)
    return (svf(white(r, sec), f, 5, 'band') + svf(white(r, sec), f * 1.9, 6, 'band') * .4) * env


def pin(r):
    return mix((0, metal(r, .14, 3600, 1.1, .035, 7), .7), (.02, scrape(r, .05, 3000, 4600, .3)), (.13, metal(r, .3, 2500, 1.2, .07, 8), .8), (.135, thump(.04, 500, 300, .01), .3))


def roll(r):
    return mix((0, cloth(r, .3, .8)), (.05, whoosh(r, .25, 180, 700, .4)), (.17, body_fall(r, .9), .6), (.2, grains(r, .25, 14, lambda u: _snap(r) * .1)), (.24, metal(r, .06, 2300, .6, .014), .15))


def swap(r):
    return mix((0, cloth(r, .16, .5)), (.05, scrape(r, .06, 900, 1700, .2)), (.11, latch(r, 2000, .5), .7), (.13, cloth(r, .12, .3)), (.17, metal(r, .06, 3100, .8, .012), .25))


def siren(r):
    """A patrol car's wail through a horn, coming and going between blocks."""
    sec = 3.6
    t = tt(sec)
    ph = r.uniform(0, .3)
    f = 620 + 780 * (.5 - .5 * np.cos(2 * np.pi * (t / 1.8 + ph))) ** .8
    dop = 1 + .035 * np.tanh((sec * .5 - t) * 1.4)
    x = saw(f * dop) * .6 + sine(f * dop * 2) * .25
    x = bp(sat(x, 2.0), 480, 3400, 2)
    x *= curve(sec, [(0, 0), (.12, .8), (.5, 1), (.85, .7), (1, 0)])
    p = np.tanh((t - sec / 2) * 1.2) * .7 * r.choice([-1, 1])
    a = (p + 1) * np.pi / 4
    return fade(reverb(np.stack([x * np.cos(a), x * np.sin(a)]), 'street', .55, .75, sec=1.6)[:, :n_of(sec + .9)], .01, .8)


# ── Radio ────────────────────────────────────────────────────────
def chatter(r, pitch, syl, urgent):
    f = {'low': 92, 'mid': 118, 'high': 188}[pitch]
    size = {'low': 1.06, 'mid': 1.0, 'high': .87}[pitch]
    b = babble(r, syl + 2, f * (1.22 if urgent else 1.0), size, .84 if urgent else 1.0, urgent)
    y = mix((0, click_noise(r, .045, .5)), (.05, radio(r, np.concatenate([b, np.zeros(n_of(.06))]))), )
    return mix((0, y), (len(y) / SR - .02, click_noise(r, .11, .55)))


def squelch(r):
    return mix((0, thump(.02, 1400, 900, .004), .35), (.002, click_noise(r, r.uniform(.06, .12), .6)))


# ── Menus: the fort's own equipment ──────────────────────────────
def ui(r, kind):
    key = lambda f, v=1.0: mix((0, _snap(r), .25 * v), (0, modal(.05, [(f, .006, 1), (f * 2.7, .004, .5)], r, .01), .5 * v), (.028, modal(.04, [(f * 1.3, .004, .6)], r, .01), .28 * v))
    if kind == 'click':
        return key(620)
    if kind == 'hover':
        return modal(.03, [(1500, .003, 1), (2900, .002, .4)], r, .02) * .5
    if kind == 'confirm':                                   # a heavy switch, and the relay behind it
        return mix((0, latch(r, 1100, .9), .8), (.05, key(480)), (.07, modal(.25, [(100, .06, 1), (200, .05, .5), (300, .04, .3)]), .35))
    if kind == 'deny':
        t = tt(.17)
        z = np.sign(np.sin(2 * np.pi * 118 * t)) * exp_env(.17, .2)
        z = bp(z, 200, 2200)
        return mix((0, key(350)), (.02, z, .22))
    if kind == 'build':                                     # ratchet and hammer
        return mix(*[(i * .045, metal(r, .05, 2600, .9, .01), .4) for i in range(4)], (.24, latch(r, 900, 1.2), 1.0), (.42, latch(r, 1000, 1.2), .8))
    if kind == 'beep':                                      # end of a Central Command message
        return radio(r, sine(1450.0, n_of(.13)) * curve(.13, [(0, 0), (.05, 1), (.95, 1), (1, 0)]))
    if kind == 'heal':                                      # tape off the roll, a pack torn open
        tear = hp(white(r, .28), 1500) * np.maximum(0, wander(r, .28, 90, 1.0)) * curve(.28, [(0, 0), (.1, 1), (.9, .8), (1, 0)])
        return mix((0, tear, .5), (.32, cloth(r, .25, .6)))
    return key(620)


# ── Musical marks, on the score's own instruments (score.py) ─────
def lazy(name):
    def f(r):
        from . import score
        return getattr(score, name)(r)
    return f


GUN_N = {'pistol': 6, 'revolver': 5, 'smg': 6, 'rifle': 7, 'ak': 6, 'mg': 6, 'shotgun': 5, 'dbarrel': 4, 'hunting': 4, 'sniper': 4}
GUN_IN = 3
RELOADS = ['pistol', 'revolver', 'shotgun', 'break', 'bolt', 'rifle']

# name: (variations, sound, loudness dB: loudest 60 ms, weighted)
SOUNDS = {
    'shell': (8, casing, -40), 'pin': (3, pin, -33), 'roll': (4, roll, -30), 'swap': (4, swap, -32),
    'pickup': (6, pickup, -31), 'squelch': (5, squelch, -31), 'siren': (4, siren, -24), 'scream': (10, scream, -23), 'crackle': (8, crackle, -31),
    'door': (4, door, -25), 'ricochet': (8, ricochet, -33), 'whiz': (6, whiz, -32),
    'wclr': (1, lazy('wave_cleared'), -23), 'titleSting': (1, lazy('title_hit'), -19), 'bedKick': (3, lambda r: thump(.6, 110, 38, .16, .03), -21),
}
for _f in ['street', 'wood', 'tile', 'metal']:
    SOUNDS['step.' + _f] = (8, (lambda r, f=_f: step(r, f)), -38)
for _u, _l in [('click', -36), ('hover', -47), ('confirm', -30), ('deny', -34), ('build', -30), ('heal', -33), ('beep', -33)]:
    SOUNDS['ui.' + _u] = (3, (lambda r, k=_u: ui(r, k)), _l)
for _p in ['low', 'mid', 'high']:
    for _s in range(2, 7):
        for _u in (False, True):
            SOUNDS[f'chatter.{_p}.{_s}' + ('u' if _u else '')] = (2, (lambda r, p=_p, s=_s, u=_u: chatter(r, p, s, u)), -24 if _u else -25.5)
SOUNDS = {n: (c, (lambda r, k, f=f: f(r)), v) for n, (c, f, v) in SOUNDS.items()} | recorded.SOUNDS
SHOT_LOUD = {'pistol': -20.5, 'revolver': -18, 'smg': -21, 'rifle': -18.5, 'ak': -17.5, 'mg': -18.5, 'shotgun': -15.5, 'dbarrel': -14.5, 'hunting': -15.5, 'sniper': -14.5}
