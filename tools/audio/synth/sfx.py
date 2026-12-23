"""Every sound effect of the game. A function per sound: takes a random
generator (its seed decides the variation) and returns samples, mono or
(2, n). SOUNDS lists name → (variations, function, loudness)."""
import numpy as np

from .dsp import (SR, bp, colored, curve, exp_env, fade, grains, hp, lp, metal, mix, modal, n_of, pan, reverb, sat, saw, sine,
                  squash, svf, thump, tilt, tt, wander, white)
from .voice import babble, click_noise, gargle, radio, voice


# ── Guns ─────────────────────────────────────────────────────────
def blast(r, dur, bright, weight, tau):
    """Muzzle blast: a pressure step that overshoots into suction, then hot
    gas tearing the air, highs gone in milliseconds, lows last."""
    n = n_of(0.35)
    t = np.arange(n) / SR
    x = t / dur
    wave = (1 - x) * np.exp(-x * 1.1)                      # Friedlander
    gas = (bp(r.standard_normal(n), 2500, 14000) * np.exp(-t / (tau * 0.16)) * 0.9 * bright
           + bp(r.standard_normal(n), 700, 3200) * np.exp(-t / (tau * 0.45)) * 0.95
           + bp(r.standard_normal(n), 140, 800) * np.exp(-t / tau) * 1.1 * weight)
    gas *= 1 - np.exp(-t / 0.0004)
    y = wave * 1.5 * weight + gas
    y[:n_of(0.0002)] *= np.linspace(0, 1, n_of(0.0002))
    return y


# dur: length of the pressure wave; bright, weight: gas highs and lows;
# tau: decay; sonic: crack of a supersonic bullet; thump: Hz, level;
# tail: how much of the street answers; act: the action cycling after it.
GUN = {
    'pistol':   dict(dur=.0011, bright=1.0, weight=.75, tau=.045, sonic=.0, thump=(150, .5),  tail=.42, act=('slide', .035), sec=1.3),
    'revolver': dict(dur=.0017, bright=1.15, weight=1.05, tau=.07, sonic=.35, thump=(110, .8), tail=.6, act=None, sec=1.8),
    'smg':      dict(dur=.0009, bright=.95, weight=.6, tau=.032, sonic=.0, thump=(165, .4), tail=.3, act=('bolt', .024), sec=.95),
    'rifle':    dict(dur=.0013, bright=1.3, weight=.9, tau=.06, sonic=.75, thump=(120, .7), tail=.55, act=('bolt', .03), sec=1.7),
    'ak':       dict(dur=.0019, bright=1.05, weight=1.2, tau=.075, sonic=.55, thump=(92, .95), tail=.6, act=('heavy', .034), sec=1.8),
    'mg':       dict(dur=.0018, bright=1.1, weight=1.15, tau=.062, sonic=.6, thump=(88, .95), tail=.45, act=('belt', .02), sec=1.4),
    'shotgun':  dict(dur=.0030, bright=.9, weight=1.5, tau=.11, sonic=.0, thump=(72, 1.2), tail=.75, act=None, sec=2.1),
    'dbarrel':  dict(dur=.0036, bright=.95, weight=1.7, tau=.14, sonic=.0, thump=(60, 1.4), tail=.85, act=None, sec=2.4),
    'hunting':  dict(dur=.0022, bright=1.2, weight=1.3, tau=.09, sonic=.9, thump=(80, 1.1), tail=.95, act=None, sec=2.6),
    'sniper':   dict(dur=.0026, bright=1.3, weight=1.5, tau=.11, sonic=1.0, thump=(62, 1.3), tail=1.1, act=None, sec=3.0),
}


def action(r, kind, at):
    """The mechanism cycling: steel on steel, too fast to count."""
    f = {'slide': 2100, 'bolt': 2500, 'heavy': 1450, 'belt': 1650}[kind] * r.uniform(.95, 1.05)
    a = metal(r, .09, f, 1.2, .012) * .5
    b = metal(r, .11, f * .8, 1.0, .018) * .7
    y = mix((at, a), (at + .03 * r.uniform(.9, 1.1), b), (at + .032, thump(.05, 420, 210, .012)), )
    if kind == 'belt':
        y = mix((0, y), (at + .055, metal(r, .05, 3400, 1.2, .01), .4), (at + .068, metal(r, .05, 4100, 1.2, .01), .3))
    return y


def shot(r, gun, indoor=False):
    g = GUN[gun]
    k = r.uniform(.93, 1.07)
    core = blast(r, g['dur'] * k, g['bright'] * r.uniform(.88, 1.1), g['weight'], g['tau'] * r.uniform(.9, 1.12))
    parts = [(0, core), (0, thump(.3, g['thump'][0] * 2.6 * k, g['thump'][0] * .55 * k, .05 + g['tau'] * .5, .018), g['thump'][1])]
    if g['sonic']:                                         # the N-wave of the bullet, a hair ahead
        n = n_of(.00035)
        crack = np.concatenate([np.linspace(0, 1, 3), np.linspace(1, -1, n), np.linspace(-1, 0, 4)])
        crack = np.concatenate([crack, hp(r.standard_normal(n_of(.02)), 4500) * np.exp(-np.arange(n_of(.02)) / SR / .003) * .55])
        parts.append((0, crack * g['sonic'] * 1.6))
    if gun == 'dbarrel':
        parts.append((.011, core * .7))
    x = mix(*parts)
    # Off the ground: the same blast again, darker, milliseconds later.
    x = mix((0, x), (r.uniform(.0032, .0048), lp(x, 3000, 1), .45))
    x = hp(sat(x, 2.2), 38)
    if g['act']:
        x = mix((0, x), (0, action(r, *g['act']), .55))
    side = x
    dry = np.stack([side, np.concatenate([np.zeros(n_of(.00025)), side])[:len(side)]])
    if indoor:
        y = reverb(dry, 'room', .42 + g['tail'] * .22, sec=.6)
        L = .75
    else:
        y = reverb(dry, 'street', .1 + g['tail'] * .2, sec=g['sec'])
        far = reverb(lp(side, 1800), 'far', g['tail'] * .16, dry=0, sec=g['sec'])
        y = mix((0, y), (0.045, far))
        L = g['sec']
    y = y[:, :n_of(L)]
    return fade(y, .0001, L * .35)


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


def shotx(r, gun):
    """What the hands and the gun do after the shot (drops out in heavy fire)."""
    if gun in ('pistol', 'smg', 'mg'):
        f = {'pistol': 2600, 'smg': 3100, 'mg': 1500}[gun]
        return mix((.05, metal(r, .08, f, 1.1, .015), .35), (.075, metal(r, .06, f * 1.3, 1.0, .012), .25))
    if gun == 'shotgun':
        return pump(r, .33)
    return mix((.42, latch(r, 2700, .2), .5), (.48, scrape(r, .09, 1500, 2900, .35)), (.57, latch(r, 1900, .4), .6),
               (.66, scrape(r, .08, 2800, 1500, .35)), (.75, latch(r, 2100, .6), .9))


def pump(r, at=0.0):
    return mix((at, scrape(r, .08, 1100, 2300, .5)), (at + .075, latch(r, 1500, .9), 1.0),
               (at + .16, scrape(r, .07, 2200, 1100, .45)), (at + .225, latch(r, 1750, 1.0), 1.15))


def cloth(r, sec, level=.12):
    x = bp(white(r, sec), 700, 6500, 1)
    return x * np.maximum(0, .3 + wander(r, sec, 26, .5)) * curve(sec, [(0, 0), (.25, 1), (.7, .7), (1, 0)]) * level


def mag(r, out=True, heavy=1.0):
    if out:
        return mix((0, latch(r, 3000, .15), .5), (.05, scrape(r, .1, 1700, 850, .3)), (.1, cloth(r, .22)), (.13, thump(.08, 240, 120, .02), .25))
    return mix((0, scrape(r, .07, 850, 1700, .3)), (.07, latch(r, 1700 / heavy, .9), 1.0), (.074, thump(.1, 300, 105, .03), .7 * heavy), (.1, cloth(r, .15, .08)))


def rounds(r, k=1):
    """Cartridges handled: brass ticking on brass."""
    return grains(r, .16, 2 + k * 2, lambda u: metal(r, .06, r.uniform(4200, 6800), .9, .012, 5) * r.uniform(.1, .28))


def reload_layers(r, cls):
    """The layers of a reload, each started by the game at its moment."""
    if cls == 'pistol':
        return [mag(r), mag(r, False, .85), mix((0, scrape(r, .06, 1400, 2700, .4)), (.075, latch(r, 2100, .7), 1.1))]
    if cls == 'revolver':
        drop = grains(r, .5, 9, lambda u: metal(r, .22, r.uniform(3300, 5200), 1.0, .05, 6) * r.uniform(.12, .3), lambda u: .2 + .8 * u)
        return ([mix((0, latch(r, 2500, .3), .7), (.1, drop))] + [mix((0, metal(r, .06, 3900 * r.uniform(.94, 1.06), .9, .014), .35), (.012, thump(.03, 600, 320, .008), .25)) for _ in range(6)]
                + [mix((0, latch(r, 1900, .8), 1.0), (.09, metal(r, .05, 4300, 1, .01), .2))])
    if cls == 'shotgun':
        shell_in = lambda: mix((0, cloth(r, .1, .1)), (.045, scrape(r, .06, 700, 1300, .3)), (.1, latch(r, 1500, .5), .55))
        return [shell_in() for _ in range(4)] + [pump(r)]
    if cls == 'break':
        return [mix((0, latch(r, 1500, .9), 1.0), (.12, grains(r, .35, 2, lambda u: thump(.05, 700, 420, .012) * .5 + metal(r, .05, 2300, .5, .01) * .2))),
                mix((0, thump(.05, 520, 300, .014), .6), (0, metal(r, .05, 2500, .5, .012), .25)), mix((0, thump(.05, 560, 320, .014), .6), (0, metal(r, .05, 2700, .5, .012), .25)),
                mix((0, latch(r, 1350, 1.2), 1.2), (.004, thump(.12, 260, 90, .035), .7))]
    if cls == 'bolt':
        return [mix((0, latch(r, 2700, .3), .6), (.07, scrape(r, .1, 1500, 2900, .4)), (.17, latch(r, 2000, .5), .7)), mix((0, rounds(r, 2)), (.06, latch(r, 2400, .5), .6)),
                mix((0, scrape(r, .1, 2900, 1500, .4)), (.1, latch(r, 1900, .8), 1.0), (.19, metal(r, .06, 2500, .9, .014), .35))]
    return [mag(r), mag(r, False, 1.1), mix((0, scrape(r, .07, 1300, 2500, .45)), (.07, latch(r, 2500, .3), .5), (.17, scrape(r, .03, 2600, 1500, .4)), (.195, latch(r, 1700, 1.0), 1.25))]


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


# ── Flesh, ground, blades ────────────────────────────────────────
def wet(r, sec, level=.5, lo=250, hi=2600):
    """Something soft giving way."""
    x = bp(white(r, sec), lo, hi, 1) * np.maximum(0, .35 + wander(r, sec, 70, .8)) * exp_env(sec, sec * .35, .002)
    pops = grains(r, sec, int(18 * sec / .1), lambda u: _pop(r) * r.uniform(.1, .5) * (1 - u))
    return (x + pops) * level


def _pop(r):
    d = r.uniform(.006, .016)
    u = np.linspace(0, 1, n_of(d))
    return np.sin(2 * np.pi * np.cumsum(r.uniform(300, 1100) * (1 + u * r.uniform(-.4, 1.4))) / SR) * np.sin(np.pi * u)


def hit(r):
    """A bullet going into a body: slap, meat, the chest behind it."""
    return sat(mix((0, hp(white(r, .012), 1400) * exp_env(.012, .003), .8), (0, thump(.12, 340, 95, .03, .01), .9), (.002, wet(r, .13, .9))), 1.5)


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


def swing(r, m):
    return {'knife': lambda: whoosh(r, .13, 900, 4600, .5, 1.6), 'bat': lambda: whoosh(r, .24, 200, 1100, 1.0, 1.3),
            'machete': lambda: mix((0, whoosh(r, .19, 500, 3000, .7, 1.4)), (.05, metal(r, .2, 3700, .5, .05, 5), .05)),
            'axe': lambda: whoosh(r, .31, 140, 820, 1.25, 1.1)}[m]()


def melee(r, m):
    s = swing(r, m)
    if m == 'knife':
        return mix((0, s, .8), (.06, hp(white(r, .02), 1800) * exp_env(.02, .004), .5), (.062, wet(r, .16, 1.0, 400, 3600)), (.06, thump(.08, 380, 140, .02), .5))
    if m == 'bat':
        wood = modal(.22, [(212, .05, 1), (540, .035, .8), (980, .022, .55), (1640, .014, .4), (2700, .008, .3)], r, .04)
        return sat(mix((0, s, .7), (.11, wood, .75), (.11, thump(.2, 230, 62, .05), 1.1), (.11, hp(white(r, .01), 1200) * exp_env(.01, .002), .7), (.114, wet(r, .1, .5))), 1.3)
    if m == 'machete':
        return mix((0, s, .8), (.1, hp(white(r, .03), 1300) * exp_env(.03, .008), .7), (.102, wet(r, .2, 1.1, 300, 3200)), (.1, thump(.14, 260, 80, .035), .8), (.1, metal(r, .35, 2900, .6, .09, 6), .1))
    return sat(mix((0, s, .8), (.14, thump(.3, 200, 48, .075), 1.3), (.142, wet(r, .24, 1.2, 160, 2200)), (.14, lp(white(r, .08), 1500) * exp_env(.08, .02), .9), (.15, metal(r, .4, 1050, .5, .11, 7), .12),
                   (.15, grains(r, .1, 7, lambda u: _snap(r) * .5))), 1.3)


def _snap(r):
    d = r.uniform(.004, .012)
    return bp(white(r, d), 900, 6500) * exp_env(d, d * .3, .0002) * 1.6


def weapon_break(r, m):
    if m in ('bat', 'axe'):
        y = [(.12, modal(.12, [(330, .02, 1), (760, .014, .8), (1500, .008, .6)], r, .05), 1.2), (.12, grains(r, .22, 22, lambda u: _snap(r) * (1 - u) * .9, lambda u: u ** 2))]
        y += [(.45 + i * .09, modal(.1, [(420, .02, 1), (900, .012, .5)], r, .1), .4 / (i + 1)) for i in range(3)] if m == 'bat' else [(.46, metal(r, .6, 900, .8, .16), .5), (.46, thump(.12, 210, 90, .03), .7), (.62, metal(r, .4, 950, .7, .1), .2)]
        return mix(*y)
    return mix((.12, metal(r, .5, 3300, 1.4, .1), .9), (.12, hp(white(r, .015), 3000) * exp_env(.015, .003), 1.0), (.42, metal(r, .3, 2600, .9, .07), .4), (.53, metal(r, .25, 2750, .9, .05), .25), (.6, metal(r, .2, 2700, .9, .04), .15))


# ── Explosions ───────────────────────────────────────────────────
def explosion(r, grenade=False):
    sec = 3.4
    n = n_of(sec)
    t = np.arange(n) / SR
    x = t / .009
    w = (1 - x) * np.exp(-x * .8) * 2.2
    fire = svf(r.standard_normal(n), 180 + 6500 * np.exp(-t / .09), .7) * np.exp(-t / .22) * 1.3
    rumble = lp(colored(r, sec, 5.5), 170) * np.exp(-t / .75) * (1 - np.exp(-t / .02)) * (1 + wander(r, sec, 9, .5)) * 1.7
    boom = thump(sec, 130, 31, .42, .07) * 1.8
    y = w + fire + rumble + boom
    if grenade:
        c = hp(r.standard_normal(n), 2600) * np.exp(-t / .012) * 1.6
        y = y * .92 + c
    y = sat(y, 2.4)
    st = reverb(np.stack([y, np.roll(y, 9)]), 'street', .38)
    dirt = np.zeros((2, n))                                 # what went up comes down
    for _ in range(70 if grenade else 55):
        at = .35 + r.gamma(2.2, .32)
        if at > sec - .15:
            continue
        g = _clod(r) * r.uniform(.03, .16)
        g = pan(g, r.uniform(-.9, .9))
        i = n_of(at)
        g = g[:, :n - i]
        dirt[:, i:i + g.shape[1]] += g
    st = mix((0, st[:, :n]), (0, dirt), (0.05, reverb(lp(y, 900), 'far', .3, 0)[:, :n]))
    return fade(st[:, :n_of(sec)], .0001, 1.2)


def _clod(r):
    if r.random() < .3:
        return metal(r, .09, r.uniform(1300, 3800), .6, .02, 5)
    f = r.uniform(180, 900)
    return modal(.05, [(f, .009, 1), (f * 2.3, .005, .5)], r) + bp(white(r, .05), 600, 4500) * exp_env(.05, .008) * .6


def base_hit(r):
    """The wall taking a blow: steel sheet, concrete, everything shaking."""
    sheet = modal(1.4, [(f * r.uniform(.98, 1.02), d, a) for f, d, a in [(74, .32, 1), (113, .28, .8), (171, .24, .7), (238, .2, .55), (347, .17, .5), (505, .13, .4), (742, .1, .3), (1120, .07, .22), (1730, .045, .15)]], r)
    y = mix((0, thump(.5, 150, 42, .12), 1.4), (0, sheet, .55), (0, lp(white(r, .1), 2600) * exp_env(.1, .018), 1.0), (.05, grains(r, .8, 22, lambda u: _clod(r) * .22 * (1 - u))),
            (.06, grains(r, .5, 9, lambda u: metal(r, .1, r.uniform(900, 2200), .7, .025, 6) * .13 * (1 - u))))
    return fade(reverb(sat(y, 1.5), 'street', .28, sec=1.0)[:, :n_of(1.7)], .0002, .7)


def thud(r):
    """A heavy crate landing: wood, load, dust."""
    y = mix((0, thump(.4, 170, 44, .1), 1.4), (0, modal(.35, [(138, .07, 1), (212, .05, .8), (390, .035, .6), (640, .02, .4)], r, .04), .7), (0, lp(white(r, .1), 1900) * exp_env(.1, .02), .9),
            (.03, grains(r, .3, 8, lambda u: _snap(r) * .25)), (.13, thump(.2, 150, 60, .05), .4), (.03, grains(r, .35, 5, lambda u: metal(r, .1, r.uniform(1400, 2600), .7, .03, 5) * .15)))
    return sat(y, 1.4)


# ── The dead ─────────────────────────────────────────────────────
def zvoice(r, sec, f0, vowels, size, *, sub=.5, rough=.55, rate=26, breath=.4, drive=1.6, wetness=.5, env=None, edge=.35):
    """A dead throat: the folds flap instead of singing, fluid in the way."""
    y = voice(r, sec, f0, vowels, size=size, breath=breath, jitter=.05, shimmer=.22, sub=sub, rough=rough, rough_hz=rate, drive=drive, wob=.05, env=env, edge=edge, bw=1.25, press=1.4, oq=.5)
    g, plop = gargle(r, sec, 15, .75 * wetness)
    e = curve(sec, env or [(0, 0), (.08, 1), (.6, .85), (1, 0)])
    chest = lp(y, 260) * .8
    y = (y + chest) * g + plop * e * .1 * wetness
    return sat(y, 1.8)


def groan(r, kind):
    p = r.uniform(.88, 1.14)
    v = lambda *a: str(r.choice(a))
    if kind == 'walker':
        m = r.integers(0, 3)
        if m == 0:                                          # long, hollow
            return zvoice(r, r.uniform(1.5, 2.1), [(0, 72 * p), (.35, 92 * p), (.7, 80 * p), (1, 55 * p)], [(0, 'closed'), (.25, 'u'), (.55, v('o', 'ah')), (1, 'u')], 1.16, sub=.45, rough=.5, wetness=.4)
        if m == 1:                                          # hungry growl
            return zvoice(r, r.uniform(1.0, 1.4), [(0, 88 * p), (.3, 124 * p), (1, 70 * p)], [(0, 'uh'), (.35, 'ae'), (1, 'o')], 1.1, sub=.65, rough=.75, rate=31, drive=2.4, wetness=.5, edge=.6)
        air = zvoice(r, 1.6, [(0, 60 * p), (.5, 74 * p), (1, 52 * p)], [(0, 'uh'), (.5, 'ah'), (1, 'closed')], 1.2, sub=.6, rough=.85, rate=17, breath=.95, wetness=.8)   # rattle
        return air
    if kind == 'runner':
        return zvoice(r, r.uniform(.75, 1.05), [(0, 190 * p), (.25, 420 * p), (.55, 360 * p), (1, 170 * p)], [(0, 'ae'), (.4, 'a'), (1, 'e')], .97, sub=[(0, .2), (.4, .5), (1, .7)], rough=.6, rate=58, drive=3.0, breath=.4, wetness=.25, edge=.9)
    if kind == 'spitter':
        return zvoice(r, r.uniform(.9, 1.3), [(0, 120 * p), (.4, 92 * p), (1, 108 * p)], [(0, 'i'), (.4, 'er'), (1, 'u')], 1.08, sub=.5, rough=.5, rate=34, breath=.7, wetness=1.25)
    return zvoice(r, r.uniform(1.7, 2.3), [(0, 46 * p), (.3, 62 * p), (.7, 52 * p), (1, 38 * p)], [(0, 'closed'), (.3, 'o'), (.6, 'ah'), (1, 'u')], 1.55, sub=.6, rough=.65, rate=19, drive=2.4, wetness=.45, edge=.5)


def zombie_die(r, kind):
    k, s = {'walker': (1, 1.12), 'runner': (1.9, .98), 'brute': (.6, 1.5), 'tank': (.5, 1.65)}[kind]
    p = k * r.uniform(.9, 1.12)
    sec = r.uniform(.75, 1.05) * (1.25 if s > 1.4 else 1)
    y = zvoice(r, sec, [(0, 130 * p), (.12, 165 * p), (.45, 96 * p), (1, 48 * p)], [(0, 'ae'), (.25, 'a'), (.7, 'o'), (1, 'closed')], s, sub=[(0, .3), (1, .85)], rough=[(0, .4), (1, .95)], rate=24, drive=2.4, wetness=[.7, 1.1][int(r.integers(0, 2))],
               env=[(0, 0), (.04, 1), (.3, .8), (.75, .35), (1, 0)], edge=.6)
    return mix((0, y), (sec * .62, body_fall(r, 1.45 if s > 1.4 else 1.0), .32 if s < 1.4 else .5))


def zombie_attack(r):
    p = r.uniform(.9, 1.15)
    y = zvoice(r, .5, [(0, 130 * p), (.3, 230 * p), (1, 110 * p)], [(0, 'e'), (.35, 'ae'), (1, 'closed')], 1.08, sub=.55, rough=.8, rate=42, drive=3.2, wetness=.5, edge=.9, env=[(0, 0), (.08, 1), (.5, .8), (1, 0)])
    teeth = mix((0, _snap(r), .9), (.004, modal(.05, [(1900, .006, 1), (3100, .004, .6)], r), .5))
    return mix((0, y), (.19, teeth, .5), (.2, wet(r, .24, .7, 300, 3400)), (.2, thump(.12, 240, 85, .03), .45))


def bite(r):
    """Close: teeth, tearing, wet."""
    tear = bp(white(r, .45), 900, 5200) * np.maximum(0, wander(r, .45, 55, 1.0)) * curve(.45, [(0, 0), (.2, 1), (1, 0)]) * .6
    return mix((0, zvoice(r, .9, [(0, 100), (.3, 170), (1, 80)], [(0, 'e'), (.4, 'ae'), (1, 'uh')], 1.1, sub=.6, rough=.85, rate=36, drive=3), .9), (.12, _snap(r), 1.0), (.13, wet(r, .5, 1.2, 250, 3000)), (.2, tear))


def roar(r, big=1.0):
    p = r.uniform(.92, 1.08)
    sec = 2.6
    e = [(0, 0), (.1, .7), (.25, 1), (.65, .9), (1, 0)]
    a = zvoice(r, sec, [(0, 58 * p), (.25, 96 * p), (.6, 84 * p), (1, 44 * p)], [(0, 'o'), (.25, 'a'), (.6, 'ah'), (1, 'u')], 1.75, sub=.6, rough=.7, rate=22, drive=3.2, wetness=.35, env=e, edge=.8)
    b = zvoice(r, sec, [(0, 120 * p), (.25, 215 * p), (.6, 180 * p), (1, 90 * p)], [(0, 'ae'), (.3, 'a'), (1, 'o')], 1.3, sub=.4, rough=.8, rate=47, drive=3.5, wetness=.2, env=e, edge=1.0)
    y = mix((0, a), (.02, b, .5), (0, lp(colored(r, sec, 4), 120) * curve(sec, e), .35))
    return fade(reverb(sat(y, 1.5), 'street', .42, sec=1.6)[:, :n_of(3.4)], .003, .9)


def spit(r):
    """Hawked up from the chest, then flying."""
    y = zvoice(r, .42, [(0, 95), (.7, 150), (1, 120)], [(0, 'uh'), (.6, 'er'), (1, 'i')], 1.05, sub=.6, rough=.8, rate=38, breath=1.0, wetness=1.4, env=[(0, 0), (.3, .7), (.85, 1), (1, 0)])
    return mix((0, y, .8), (.38, bp(white(r, .09), 1200, 7000) * exp_env(.09, .02), .8), (.39, wet(r, .2, .9, 500, 4500)), (.42, whoosh(r, .25, 400, 1700, .3)))


# ── The living ───────────────────────────────────────────────────
def man(r, sec, f0, vowels, deep, **k):
    """A living voice; deep 0..1 from light to heavy."""
    size = .96 + .12 * deep
    base = dict(breath=.2, jitter=.015, shimmer=.07, sub=.08, rough=.12, rough_hz=64, drive=1.0, edge=.35, press=1.3)
    base.update(k)
    return voice(r, sec, f0, vowels, size=size, **base)


def human_die(r, deep):
    k = 1.2 - .38 * deep
    if r.random() < .5:
        y = man(r, .62, [(0, 190 * k), (.12, 285 * k), (.5, 200 * k), (1, 95 * k)], [(0, 'uh'), (.2, 'a'), (.7, 'o'), (1, 'closed')], deep, sub=[(0, .1), (.6, .2), (1, .8)], rough=[(0, .25), (1, .6)], drive=2.0, env=[(0, 0), (.05, 1), (.35, .8), (1, 0)])
    else:                                                   # the air knocked out, then a groan
        y = mix((0, man(r, .22, [(0, 220 * k), (1, 130 * k)], [(0, 'uh'), (1, 'u')], deep, breath=.5, drive=1.6, env=[(0, 0), (.08, 1), (1, 0)])),
                (.26, man(r, .5, [(0, 128 * k), (1, 78 * k)], [(0, 'uh'), (.5, 'er'), (1, 'closed')], deep, breath=.55, sub=[(0, .2), (1, .85)], env=[(0, 0), (.2, .7), (1, 0)]), .7))
    return mix((0, y), (.42, body_fall(r), .32))


def human_shout(r, deep):
    k = 1.15 - .33 * deep
    kind = r.integers(0, 3)
    if kind == 0:                                           # battle cry
        y = man(r, .95, [(0, 170 * k), (.2, 300 * k), (.7, 280 * k), (1, 170 * k)], [(0, 'uh'), (.15, 'a'), (.8, 'a'), (1, 'o')], deep, rough=.5, sub=.25, drive=2.8, edge=.8, env=[(0, 0), (.06, 1), (.75, .9), (1, 0)])
    elif kind == 1:                                         # "hey, there!"
        a = man(r, .22, [(0, 210 * k), (.4, 270 * k), (1, 230 * k)], [(0, 'e'), (1, 'i')], deep, drive=2.0, edge=.7, env=[(0, 0), (.15, 1), (.7, .8), (1, 0)])
        b = man(r, .4, [(0, 250 * k), (.3, 290 * k), (1, 160 * k)], [(0, 'o'), (.4, 'ae'), (1, 'er')], deep, drive=2.2, edge=.7, env=[(0, 0), (.1, 1), (.6, .7), (1, 0)])
        y = mix((0, a), (.27, b))
    else:                                                   # "go, go!"
        g = lambda f: mix((0, bp(white(r, .03), 900, 2600) * exp_env(.03, .008), .15), (.015, man(r, .19, [(0, f * 1.05), (1, f * .85)], [(0, 'uh'), (.3, 'o'), (1, 'u')], deep, drive=2.0, edge=.7, env=[(0, 0), (.1, 1), (.6, .8), (1, 0)])))
        y = mix((0, g(260 * k)), (.25, g(285 * k)), (.5, g(270 * k), .9))
    return reverb(y, 'street', .16, sec=.6)[0]


def human_hurt(r):
    k = r.uniform(.8, 1.15)
    a = str(r.choice(['uh', 'a', 'er']))
    return man(r, r.uniform(.2, .32), [(0, 200 * k), (.2, 250 * k), (1, 130 * k)], [(0, a), (1, 'u')], r.random(), breath=.45, drive=1.8, rough=.3, env=[(0, 0), (.07, 1), (.4, .6), (1, 0)])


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


def stone_hit(r):
    """A bullet in concrete or timber: a chip and falling grit."""
    return mix((0, _snap(r), 1.2), (0, thump(.07, 520, 190, .014), .8), (0, bp(white(r, .06), 500, 5000) * exp_env(.06, .012), .9), (.03, grains(r, .25, 12, lambda u: _snap(r) * .16 * (1 - u))))


def whiz(r):
    """Passing close: the crack is behind it, this is the air."""
    sec = .22
    u = np.linspace(-1, 1, n_of(sec))
    env = 1 / (1 + (u * 7) ** 2)
    f = 3400 - 1500 * np.tanh(u * 6)
    return (svf(white(r, sec), f, 5, 'band') + svf(white(r, sec), f * 1.9, 6, 'band') * .4) * env


def pin(r):
    return mix((0, metal(r, .14, 3600, 1.1, .035, 7), .7), (.02, scrape(r, .05, 3000, 4600, .3)), (.13, metal(r, .3, 2500, 1.2, .07, 8), .8), (.135, thump(.04, 500, 300, .01), .3))


def clink(r):
    return mix((0, metal(r, .2, r.uniform(1200, 1500), .8, .035, 8), .8), (0, thump(.09, 300, 130, .022), .7), (.01, grains(r, .12, 6, lambda u: _snap(r) * .12)))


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
    'shell': (8, casing, -40), 'hit': (8, hit, -29), 'zdie.thud': (5, body_fall, -31),
    'zatk': (8, zombie_attack, -25), 'bite': (4, bite, -20), 'hhurt': (8, human_hurt, -27),
    'explosion': (4, explosion, -12), 'grenade': (4, lambda r: explosion(r, True), -11.5), 'bhit': (6, base_hit, -18), 'thud': (4, thud, -20),
    'pin': (3, pin, -33), 'clink': (5, clink, -34), 'roll': (4, roll, -30), 'swap': (4, swap, -32), 'roar': (5, roar, -17), 'spit': (4, spit, -26),
    'pickup': (6, pickup, -31), 'squelch': (5, squelch, -31), 'siren': (4, siren, -24), 'scream': (10, scream, -23), 'crackle': (8, crackle, -31),
    'door': (4, door, -25), 'fall': (6, body_fall, -28), 'ricochet': (8, ricochet, -33), 'stone': (8, stone_hit, -33), 'whiz': (6, whiz, -32),
    'wclr': (1, lazy('wave_cleared'), -23), 'titleSting': (1, lazy('title_hit'), -19), 'bedKick': (3, lambda r: thump(.6, 110, 38, .16, .03), -21),
}
for _k in ['walker', 'runner', 'brute', 'spitter']:
    SOUNDS['groan.' + _k] = ({'walker': 14}.get(_k, 7), (lambda r, k=_k: groan(r, k)), {'walker': -28, 'runner': -27, 'brute': -25, 'spitter': -28}[_k])
for _k in ['walker', 'runner', 'brute', 'tank']:
    SOUNDS['zdie.' + _k] = ({'walker': 9}.get(_k, 5), (lambda r, k=_k: zombie_die(r, k)), {'walker': -25, 'runner': -25, 'brute': -21, 'tank': -20}[_k])
for _d in range(4):
    SOUNDS[f'hdie.{_d}'] = (4, (lambda r, d=_d: human_die(r, d / 3)), -23)
    SOUNDS[f'hshout.{_d}'] = (4, (lambda r, d=_d: human_shout(r, d / 3)), -25)
for _m, _l in [('knife', -27), ('bat', -23), ('machete', -24), ('axe', -21)]:
    SOUNDS['melee.' + _m] = (7, (lambda r, m=_m: melee(r, m)), _l)
    SOUNDS['swish.' + _m] = (5, (lambda r, m=_m: swing(r, m)), _l - 9)
for _m in ['knife', 'bat', 'axe']:
    SOUNDS['mbreak.' + _m] = (4, (lambda r, m=_m: weapon_break(r, m)), -25)
for _f in ['street', 'wood', 'tile', 'metal']:
    SOUNDS['step.' + _f] = (8, (lambda r, f=_f: step(r, f)), -38)
for _u, _l in [('click', -36), ('hover', -47), ('confirm', -30), ('deny', -34), ('build', -30), ('heal', -33), ('beep', -33)]:
    SOUNDS['ui.' + _u] = (3, (lambda r, k=_u: ui(r, k)), _l)
for _p in ['low', 'mid', 'high']:
    for _s in range(2, 7):
        for _u in (False, True):
            SOUNDS[f'chatter.{_p}.{_s}' + ('u' if _u else '')] = (2, (lambda r, p=_p, s=_s, u=_u: chatter(r, p, s, u)), -24 if _u else -25.5)
SHOT_LOUD = {'pistol': -20.5, 'revolver': -18, 'smg': -21, 'rifle': -18.5, 'ak': -17.5, 'mg': -18.5, 'shotgun': -15.5, 'dbarrel': -14.5, 'hunting': -15.5, 'sniper': -14.5}
__all__ = ['SOUNDS', 'GUN', 'GUN_N', 'GUN_IN', 'SHOT_LOUD', 'RELOADS', 'shot', 'shotx', 'reload_layers', 'squash']
