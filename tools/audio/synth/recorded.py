"""Guns, blows and the dead, cut and layered from recordings (field.py).
Each function takes a random generator, as in sfx.py; its table is added
to SOUNDS there. A variation is a take, its pitch and what lies on it."""
import numpy as np
from scipy.signal import resample

from field import load

from .dsp import SR, balance, colored, curve, exp_env, fade, grains, hp, loudest, lp, mix, n_of, reverb, sat, squash, thump, tilt, white

GUNS = 'the-free-firearm-sound-library/'


# ── Cutting ──────────────────────────────────────────────────────
def unit(x):
    """At the level of the loudest 50 ms, so layers mix by ear and not by file."""
    return x / (loudest(x) + 1e-9) * .25


def tidy(x, head=-32.0, tail=-46.0):
    """Without the silence around it."""
    m = np.convolve(np.abs(x), np.ones(64) / 64, 'same')
    p = m.max() + 1e-12
    a = np.nonzero(m > p * 10 ** (head / 20))[0]
    b = np.nonzero(m > p * 10 ** (tail / 20))[0]
    return fade(x[max(0, a[0] - n_of(.004)):min(len(x), b[-1] + n_of(.02))], .002, .02)


def take(ref, a=0.0, b=None):
    return unit(tidy(load(ref, a, b)))


def tune(x, semis):
    """Slower and lower, or faster and higher: a bigger or smaller body."""
    return resample(x, max(8, round(len(x) / 2 ** (semis / 12))))


def glide(x, a, b):
    """Pitch sliding from `a` to `b` semitones."""
    s = 2 ** (np.linspace(a, b, int(len(x) * 1.6)) / 12)
    p = np.cumsum(s)
    p = p[p < len(x) - 1]
    return fade(np.interp(p, np.arange(len(x)), x), .002, .03)


def short(x, sec, tau=None):
    """The first `sec`, dying with `tau`."""
    x = np.array(x[:n_of(sec)])
    if tau:
        x *= np.exp(-np.arange(len(x)) / SR / tau)
    return fade(x, .0005, min(.04, sec * .3))


class Deck:
    """Takes dealt in turn: variation k gets the k-th, so none is left out
    and two in a row differ."""
    def __init__(self, *refs):
        self.refs = refs

    def __call__(self, r, k=None):
        c = self.refs[int(r.integers(len(self.refs))) if k is None else k % len(self.refs)]
        return take(*c) if isinstance(c, tuple) else take(c)


def files(pattern, *names):
    return [pattern.format(n) for n in names]


# ── Guns ─────────────────────────────────────────────────────────
# close: (file, second of each shot) a metre from the muzzle; mid: the same
# or a like gun from further off, for the air around it. tune: semitones;
# low: weight added under the report; sec: length outdoors; body: how much
# the quieter part after the crack is brought up; fall: how dark it is,
# dB per octave.
GUN = {
    'pistol':   dict(close=[('X_39P', 1.406, 6.444, 10.66)], mid=('X_31P', 1.084, 5.242), tune=0, low=(95, .25), sec=1.2, fall=-3.6, body=.8),              # 9 mm Walther PPQ
    'revolver': dict(close=[('V_27P', .804, 6.218), ('A_42P', .94, 5.0)], mid=('V_22P', .672, 5.506), tune=-1.5, low=(75, .45), sec=1.7, fall=-4.2, body=1.0),  # .38 S&W 642, .45 1911
    'smg':      dict(close=[('G_31P', .31, 3.5, 6.726)], mid=('G_20P', .346, 2.258, 5.266), tune=.8, low=(110, .15), sec=.85, fall=-3.4, body=.65),         # 9 mm Carl Gustav M45
    'rifle':    dict(close=[('D_32P', .702, 5.646)], mid=('D_24P', .548, 3.91), tune=0, low=(85, .3), sec=1.5, fall=-3.7, body=.9),                         # 5.56 AR-15
    'ak':       dict(close=[('C_28P', .61, 3.256, 6.02, 9.156)], mid=('C_31P', .338, 4.4), tune=-.6, low=(70, .45), sec=1.6, fall=-4.2, body=1.0),          # 7.62 AK-47
    'mg':       dict(close=[('M_21P', 1.032, 5.018, 9.154), ('U_14P', 3.576, 6.754, 10.21)], mid=('U_19P', 2.614, 8.016), tune=-1.5, low=(62, .55), sec=1.1, fall=-4.4, body=.8),  # 7.62x54
    'shotgun':  dict(close=[('O_21P', .43, 3.464), ('H_21P', .464, 3.074)], mid=('O_17P', .692, 3.708), tune=-.5, low=(58, .7), sec=1.9, fall=-4.7, body=1.2),      # 12 gauge Nova, CD
    'dbarrel':  dict(close=[('K_22P', .842, 7.444), ('N_30P', 1.696, 4.96)], mid=('N_26P', .786, 4.574), tune=-2.0, low=(50, .9), sec=2.0, fall=-5.0, body=1.3),    # 12 gauge Model 12, Mossberg
    'hunting':  dict(close=[('I_22P', .74, 7.002), ('L_23P', .572, 4.122)], mid=('I_17P', .602, 6.844), tune=-.8, low=(66, .6), sec=2.0, fall=-4.4, body=1.2),      # .30-30 Marlin, .32 Winchester
    'sniper':   dict(close=[('W_29P', .576, 5.664), ('B_24P', 1.308, 6.73)], mid=('W_24P', .754, 5.376), tune=-1.0, low=(52, .8), sec=2.4, fall=-4.6, body=1.4),    # .30-06 Tikka, Springfield
}


def shot(r, gun, indoor=False, k=0):
    g = GUN[gun]
    takes = [(f, t) for f, *ts in g['close'] for t in ts]
    f, t = takes[k % len(takes)]
    sec = g['sec']
    semis = g['tune'] + r.uniform(-.35, .35)
    x = tune(load(GUNS + f + '.wav', t - .004, t + 3.2), semis)
    x = hp(x, 32) / np.max(np.abs(x))
    # A muzzle is a thousand times louder than its echo. The ear shuts at
    # the crack and opens after it; a speaker has to be given that.
    x = squash(x, -34, 2.2 + 2.4 * g['body'], .0008, .11)
    x = x / np.max(np.abs(x))
    # Bare, a big gun is all lows: evened out, small speakers have it too.
    x = balance(x, g['fall'] + r.uniform(-.25, .25), .75, 14)
    m, *mt = g['mid']
    far = tune(load(GUNS + m + '.wav', mt[k % len(mt)] - .004, mt[k % len(mt)] + 3.0), semis)
    far = squash(hp(far, 110) / np.max(np.abs(far)), -32, 3.5, .001, .15)
    far = tilt(far / np.max(np.abs(far)), 1500, 3)
    f0, lev = g['low']
    x = x / np.max(np.abs(x))
    x = mix((0, x), (.002, far, .3 + .2 * g['body']), (.001, thump(.25, f0 * 2.6, f0, .035 + .04 * lev, .016), lev * .2))
    x = sat(x, 3.2)
    if indoor:
        x = short(x, .5, .16)
        y = reverb(sat(x, 1.4), 'room', .55, sec=.6)
        return fade(y[:, :n_of(.8)], .0001, .3)
    # Off the walls, left and right in turn; further off, the open air.
    a, b = (.011, .019) if k % 2 else (.019, .011)
    side = lambda d: mix((0, x), (d, lp(far, 5200), .38))
    n = n_of(sec)
    y = np.zeros((2, n))
    for c, d in enumerate((a, b)):
        s = side(d)[:n]
        y[c, :len(s)] = s
    y = reverb(y, 'street', .10 + .05 * g['body'], sec=sec)[:, :n]
    return fade(y, .0001, sec * .45)


BOLT = 'equipment-clicks-iii/equipment_clicks3.wav'
KIT = 'equipment-clicks-ii/equipmentclicks.wav'
PISTOL = 'handgun-reload-sound-effect/reload.wav'
CARBINE = 'gun-reload-sounds/assaultriflereload1_0.wav'
AIR = 'gun-reload-sounds/gunreload1.wav'
PUMP = [('shotgun-reload-sound-effects/Rack.mp3', .55, 1.1), ('shotgun-reload-sound-effects/4 Shell Reload.mp3', 4.42, 4.95),
        ('shotgun-reload-sound-effects/Shell in Chamber.mp3', 1.0, 1.4)]


def nudge(r, x, d=.7):
    return tune(x, r.uniform(-d, d))


def cycle(r):
    """A bolt worked: up and back, then home."""
    a = Deck((BOLT, .84, 1.0), (BOLT, 1.44, 1.67), (BOLT, 11.39, 11.6), (BOLT, 6.36, 6.56))(r)
    b = Deck((BOLT, 2.76, 2.98), (BOLT, 13.1, 13.46), (BOLT, 16.16, 16.43), (BOLT, 21.26, 21.49))(r)
    return mix((0, nudge(r, a)), (len(a) / SR + r.uniform(.03, .07), nudge(r, b), 1.15))


def shotx(r, gun):
    """What the hands do after the shot (drops out in heavy fire)."""
    if gun == 'shotgun':
        return mix((.33, nudge(r, Deck(*PUMP)(r), .5)))
    if gun in ('hunting', 'sniper'):
        return mix((.42, tune(cycle(r), -1.0 if gun == 'sniper' else 0)))
    ref = {'pistol': (PISTOL, 1.17, 1.32), 'smg': (AIR, 1.25, 1.5), 'mg': (CARBINE, 1.02, 1.2)}[gun]
    return mix((.05, short(tune(take(*ref), {'pistol': 2, 'smg': 3, 'mg': -4}[gun] + r.uniform(-.6, .6)), .12, .05)))


def brass(r, n=5):
    """Cases and cartridges in the hand."""
    d = Deck('metal-impact-sounds/clink1_0.wav', 'metal-impact-sounds/clink2.wav', 'metal-impact-sounds/clink3.wav')
    return grains(r, .42, n, lambda u: short(tune(d(r), r.uniform(9, 14)), .1, .03) * r.uniform(.2, .6), lambda u: .15 + .85 * u)


def reload_layers(r, cls):
    v = lambda *c: nudge(r, Deck(*c)(r))
    if cls == 'pistol':
        return [v((PISTOL, .05, .3), (AIR, .08, .3)), v((PISTOL, .57, .8)), v((PISTOL, 1.0, 1.4))]
    if cls == 'revolver':
        insert = lambda: tune(take('gun-reload-sound-effects/singlebullet1.wav'), r.uniform(1, 4))
        return [mix((0, v((KIT, 1.04, 1.22), (BOLT, 3.25, 3.44))), (.1, brass(r, 7), .7))] + [insert() for _ in range(6)] + [v((KIT, 2.25, 2.5), (BOLT, 18.03, 18.2))]
    if cls == 'shotgun':
        s = 'shotgun-reload-sound-effects/'
        load_in = lambda: v((s + '4 Shell Reload.mp3', 1.12, 1.78), (s + '4 Shell Reload.mp3', 2.18, 2.83), (s + '4 Shell Reload.mp3', 3.23, 3.89), (s + '5 Shell Reload.mp3', 3.03, 3.69),
                            (s + '5 Shell Reload.mp3', 4.09, 4.75), (s + 'Subsequent Shells.mp3', .64, 1.31))
        return [short(load_in(), .5) for _ in range(4)] + [v(*PUMP)]
    if cls == 'break':
        s = 'shotgun-reload-sound-effects/'
        one = lambda: tune(take(s + '5 Shell Reload.mp3', .48, .86), r.uniform(-3, -1))
        return [mix((0, tune(v((KIT, 2.25, 2.5), (BOLT, 18.03, 18.2)), -3)), (.16, brass(r, 2), .4)), one(), one(), tune(v((KIT, .05, .33), (BOLT, 20.83, 21.03)), -4)]
    if cls == 'bolt':
        return [v((BOLT, .84, 1.0), (BOLT, 1.44, 1.67)), mix((0, tune(take('gun-reload-sound-effects/clipload1.wav'), r.uniform(-2, 0))), (.05, brass(r, 3), .4)), v((BOLT, 13.1, 13.46), (BOLT, 16.16, 16.43))]
    return [v((CARBINE, .2, .36), (AIR, .08, .3), ('gun-reload-sound-effects/clipload2.wav',)), tune(v((CARBINE, 1.02, 1.2), ('gun-reload-sound-effects/clipload1.wav',), (PISTOL, .57, .8)), -2),
            v((CARBINE, 1.16, 1.5), (AIR, 1.22, 1.55))]


# ── Where a blow lands ───────────────────────────────────────────
PUNCH = Deck(*files('punch/qubodupPunch0{}.flac', 1, 2, 3, 4, 5))
HEAVY = Deck(*files('37-hitspunches/hit{}.mp3.flac', '02', '10', '14', '16', '20', '22', '25', '28', '30', '32'))
MEAT = Deck(*[('ripping-into-meat/rippingintomeat_0.mp3', a, b) for a, b in [(1.81, 2.05), (3.59, 3.81), (7.63, 7.89), (12.7, 12.9), (14.77, 15.05), (17.66, 18.0), (19.18, 19.46), (24.18, 24.4), (26.9, 27.12)]])
SPLAT = Deck(*files('squish-sounds-effects/{}.mp3', 'squish_02', 'squish_03', 'squish_04', 'squish_06', 'squishpop', 'squishsplat_impact'))
WET = Deck(*files('8-wet-squish-slurp-impacts/impactsplat0{}.mp3.flac', 1, 3, 4, 6, 7, 8))
SLIME = Deck(*files('80-cc0-creture-sfx-2/slime_0{}.ogg', 1, 2, 3, 4, 5, 6, 8))
BONE = Deck(*files('fleshy-bone-breaksnap-sfx/Wet Break {}.wav', 1, 2, 3, 4, 5, 6, 7, 8, 9, 10))
CRACK = Deck(*files('deep-bone-crackbreak-sfx/Deep Break {}.wav', 1, 2, 3, 4, 5, 6, 7, 8, 9, 10))
TOWEL = Deck(*files('12-wet-towel-hittingfallingpunching-floor-sounds/wet_towel_on_floor-{}.flac', '01', '02', '03', '04', '06', '07', '08', '09'))


def tick(r, sec=.006, f=2500):
    """The edge of a contact."""
    return hp(white(r, sec), f) * exp_env(sec, sec * .3, .0001)


def hit(r, k, on):
    """A bullet going into a body. on: flesh, light (runner), heavy (brute, tank), wet (spitter)."""
    slap = short(tune(PUNCH(r, k), {'flesh': 1, 'light': 4, 'heavy': -4, 'wet': 0}[on] + r.uniform(-1, 1)), .2, .06)
    meat = short(tilt(tune(SPLAT(r), {'light': 3, 'heavy': -4}.get(on, 0) + r.uniform(-2, 2)), 2500, -3), .22, .07)
    y = [(0, tick(r), .5), (0, slap, 1.0), (.004, meat, .6)]
    if on == 'heavy':
        y += [(0, short(tune(HEAVY(r), -3), .28, .09), .8), (0, thump(.16, 190, 58, .04), .2)]
    if on == 'wet':
        y += [(.006, short(tune(SLIME(r), r.uniform(-1, 3)), .32, .12), .9)]
    return sat(mix(*y), 1.4)


SWISH = 'swishes-sound-pack/swish-{}.wav'
SWOSH = 'swish-bamboo-stick-weapon-swhoshes/swosh-{}.flac'
SWINGS = {
    'knife':   (Deck(*files(SWISH, 1, 2, 10, 11, 12)), 1),
    'machete': (Deck(*files(SWOSH, '01', '08', '10', '12', '14')), 1),
    'bat':     (Deck(*files(SWOSH, '05', '15', '17', '20', '22')), -4),
    'axe':     (Deck(*files(SWOSH, '16', '26', '36', '42', '43')), -7),
}
BLADE = Deck(*files('20-sword-sound-effects-attacks-and-clashes/sword.{}.ogg', 3, 4, 6, 7))
LANDS = {'knife': .05, 'machete': .08, 'bat': .1, 'axe': .13}    # when the swing meets the body


def swing(r, k, m):
    d, s = SWINGS[m]
    y = tune(d(r, k), s + r.uniform(-1, 1))
    if m == 'machete':
        y = mix((0, y), (0, short(hp(BLADE(r), 2500), .16, .06), .12))
    return hp(y, {'knife': 300, 'machete': 160}.get(m, 70))


def melee(r, k, m):
    at = LANDS[m]
    w = short(swing(r, k, m), at + .05)
    if m == 'knife':        # in and out: cloth, skin, no weight
        y = [(at, tick(r, .01, 3000), .7), (at, short(tune(PUNCH(r, k), 3), .14, .04), .9), (at + .003, short(tune(MEAT(r, k), 4), .2), .5), (at + .02, short(hp(SPLAT(r), 700), .2, .06), .7)]
    elif m == 'bat':        # wood on bone
        wood = tune(Deck('impact/qubodupImpactWood.flac', *files('75-cc0-breaking-falling-hit-sfx/bfh1_wood_hit_0{}.ogg', 1, 2, 3))(r, k), r.uniform(-3, 0))
        y = [(at, short(wood, .25, .08), .8), (at, short(HEAVY(r, k), .35, .11), 1.1), (at + .004, short(CRACK(r), .3, .1), .6), (at, thump(.18, 210, 62, .045), .2)]
    elif m == 'machete':    # a long cut
        y = [(at, tick(r, .015, 2200), .8), (at, short(tune(HEAVY(r), 3), .2, .06), .7), (at + .002, short(BONE(r, k), .24, .08), .8), (at + .015, short(WET(r), .36, .13), .8), (at, short(hp(BLADE(r), 2000), .3, .1), .12)]
    else:                   # an axe: everything gives way
        y = [(at, short(tune(HEAVY(r, k), -4), .5, .16), 1.2), (at + .004, short(tune(BONE(r, k), -3), .45, .16), .9), (at + .01, short(tune(WET(r), -3), .5, .18), .7), (at, thump(.3, 170, 45, .08), .3),
             (at, tick(r, .02, 1500), .6)]
    return sat(mix((0, w, .55), *y), 1.5)


def gore(r, k):
    """The blow that ends it."""
    return mix((0, short(BONE(r, k), .5, .2), .8), (.03, short(WET(r, k), .6, .22), .8), (.02, short(SLIME(r), .4, .15), .4))


def fall(r, k, heavy=0.0):
    """Knees, then the rest."""
    s = -2 - 5 * heavy
    a = short(lp(tune(TOWEL(r, k), s), 3000), .3, .09)
    b = short(tune(HEAVY(r, k), s), .45, .14)
    return sat(mix((0, a, .5), (r.uniform(.1, .16), lp(b, 2600), 1.0), (.16, short(lp(tune(TOWEL(r), s), 2400), .4, .12), .6), (.14, thump(.25, 120, 42, .06), .15 + .3 * heavy)), 1.3)


CC = '75-cc0-breaking-falling-hit-sfx/bfh1_{}.ogg'
SHEET = Deck(*files(CC, 'metal_hit_01', 'metal_hit_02', 'metal_hit_03', 'metal_hit_04', 'metal_hit_05', 'metal_hit_06'), 'metal-impact-sounds/bong1.wav')
PLANK = Deck(*files('35-wooden-crackshitsdestructions/impactwood{}.mp3.flac', '07', '08', '10', '11', '12', '14'))
SPLIT = Deck(*[(f'35-wooden-crackshitsdestructions/crack{n}.mp3.flac', a, b) for n, a, b in [('01', .2, .9), ('04', .2, .95), ('05', .45, 1.0), ('07', 0, .6), ('08', .15, .75), ('09', .25, .75), ('10', .15, .65)]])
ROCK = Deck(*files(CC, 'rock_hit_01', 'rock_breaking_01', 'rock_breaking_02', 'rock_breaking_03'), 'impact/qubodupImpactStone.flac')
DEBRIS = Deck(*files(CC, *[f'rock_falling_0{i}' for i in range(1, 10)]))


def base_hit(r, k):
    """The wall taking a blow: steel sheet, everything shaking."""
    return fade(reverb(sat(mix((0, short(tune(SHEET(r, k), r.uniform(-7, -4)), .9, .28), .7), (0, short(tune(HEAVY(r, k), -4), .5, .15), 1.0), (0, thump(.4, 130, 42, .1), .35), (.07, short(DEBRIS(r), .8, .3), .2)), 1.4),
                       'street', .22, sec=.9)[:, :n_of(1.5)], .0002, .6)


def plank_hit(r, k):
    """A barricade taking one: boards and nails."""
    return sat(mix((0, short(tune(PLANK(r, k), r.uniform(-2, 1)), .7, .2), 1.0), (.01, short(SPLIT(r, k), .6, .25), .6), (0, thump(.2, 150, 60, .05), .2)), 1.3)


def bullet_in(r, k, what):
    """A bullet that found something else. what: metal, wood, stone."""
    if what == 'metal':
        x = Deck('impact/qubodupImpactMetal.flac', *files('metal-impact-sounds/{}.wav', 'clink1_0', 'clink2', 'clink3', 'thud3'), *files(CC, 'metal_hit_01', 'metal_hit_03', 'metal_hit_05'))(r, k)
        return mix((0, tick(r), .8), (0, short(tune(x, r.uniform(-2, 2)), .4, .11), 1.0), (0, short(PUNCH(r), .1, .03), .5))
    if what == 'wood':
        x = Deck('impact/qubodupImpactWood.flac', *files(CC, 'wood_hit_01', 'wood_hit_02', 'wood_hit_03'))(r, k)
        return mix((0, tick(r), .7), (0, short(tune(x, r.uniform(0, 4)), .25, .07), 1.0), (.004, short(tune(SPLIT(r, k), 3), .3, .1), .5))
    return mix((0, tick(r), 1.0), (0, short(tune(ROCK(r, k), r.uniform(0, 4)), .3, .08), 1.0), (.05, short(tune(DEBRIS(r, k), 3), .5, .2), .35))


def crate(r, k):
    return sat(mix((0, short(tune(PLANK(r, k), -5), .9, .28), 1.0), (0, short(tune(HEAVY(r), -5), .5, .16), .8), (0, thump(.4, 130, 40, .1), .4), (.1, short(tune(SHEET(r), -3), .4, .12), .2)), 1.4)


def weapon_break(r, k, m):
    if m in ('bat', 'axe'):
        y = [(.1, short(tune(SPLIT(r, k), -2), .8), 1.0), (.1, short(PLANK(r, k), .4, .1), .7), (.5, short(Deck(*files(CC, 'wood_falling_01', 'wood_falling_02'))(r, k), .7), .5)]
        return mix(*y, *([(.55, short(tune(SHEET(r, k), 2), .4, .14), .5)] if m == 'axe' else []))
    c = Deck(*files('20-sword-sound-effects-attacks-and-clashes/sword_clash.{}.ogg', 2, 5, 8, 10))(r, k)
    return mix((.1, short(c, .7, .25), 1.0), (.1, tick(r, .012, 3000), .8), (.45, short(tune(Deck(*files('metal-impact-sounds/clink{}.wav', '1_0', 2, 3))(r, k), 3), .3, .09), .5))


def explosion(r, k, grenade=False):
    """Heavy guns slowed down for the blast, fire and rubble over it."""
    f, t = [('K_22P', .842), ('N_30P', 1.696), ('B_24P', 1.308), ('W_29P', .576)][k % 4]
    x = tune(load(GUNS + f + '.wav', t - .004, t + 2.0), (-6 if grenade else -9) + r.uniform(-1, 1))
    x = squash(hp(x, 30) / np.max(np.abs(x)), -36, 4.5, .001, .25)
    x = balance(x, -4.6 if grenade else -5.2, .75, 14)
    x = x / np.max(np.abs(x))
    n = n_of(3.2)
    t = np.arange(n) / SR
    fire = hp(lp(colored(r, 3.2, 4.0), 2600), 90) * (np.exp(-t / .16) + .25 * np.exp(-t / .6)) * (1 - np.exp(-t / .004))
    boom = thump(3.2, 120, 38, .22, .06)
    y = sat(mix((0, x[:n]), (0, fire, 1.5), (0, boom, .3)), 3.0)[:n]
    st = reverb(np.stack([y, np.roll(y, 11)]), 'street', .34)[:, :n]
    parts = [(0, st)]
    for i in range(5 if grenade else 4):
        d = tune(DEBRIS(r, k + i), r.uniform(-5, 1))
        p = r.uniform(.2, .8)
        parts.append((.35 + i * .3 + r.uniform(0, .2), np.stack([d * p, d * (1 - p)]), .55 * .8 ** i))
    return fade(mix(*parts)[:, :n], .0001, 1.1)


# ── The dead ─────────────────────────────────────────────────────
# A throat each. walker: worn-out men; runner: thin and shrill; spitter:
# drowned in its own bile; tank: a barrel chest; brute: an animal.
ZED = 'zombies-sound-pack/zombie-{}.wav'
YELL = 'zombie-skeleton-monster-voice-effects/zombieYell{}.wav'
DIES = 'zombie-skeleton-monster-voice-effects/zombieDeath{}.wav'
MOAN = 'zombie-moans/darsycho__zombie-moans_0.ogg'
GHOUL = 'hungry-ghoul/hungry-ghoul_0.ogg'
IDLE = 'big-scary-troll-sounds/troll-idle-noises_0.ogg'
ROARS = 'big-scary-troll-sounds/troll-roars_0.ogg'
SCRAP = 'big-scary-troll-sounds/scrapped-troll-sounds.ogg'
GROWL = '16-monster-growls/monster.{}.ogg'
CALL = 'zomby-sfx-pack/0{}.mp3'
VOICE = {
    'walker': dict(
        groan=Deck((MOAN, .2, 2.8), (MOAN, 3.6, 6.2), (MOAN, 9.3, 10.2), (MOAN, 10.4, 11.25), (MOAN, 14.8, 15.7), *files('undead-moans/undead-{}.ogg', 1, 2, 3, 4),
                   *files('zombie-moans-01-by-emopreben/ZombieMoans - Track {}.wav', '5 - ZombieMoan1', '6 - ZombieMoan2', '7 - ZombieMoan3'), 'zombie-noises-and-moans/zombienoise1.ogg',
                   *files(ZED, 15, 16, 17, 18, 19, 20, 21, 9)),
        bark=Deck(*files(ZED, 3, 4, 5, 6, 8, 10, 13, 14)), dies=Deck(*files(ZED, 1, 7, 12, 22, 23), *files(DIES, 1, 2, 3, 4)), pitch=(-2.0, 1.0)),
    'runner': dict(
        groan=Deck(*files(YELL, 1, 2, 3, 5, 7, 10), 'zombie-noises-and-moans/zombienoise3.ogg', *files(GROWL, 1, 2, 3, 4)),
        bark=Deck(*files(YELL, 4, 6, 8, 9), 'zombie-noises-and-moans/fastzombie1.ogg', '80-cc0-creature-sfx/monster_02.ogg'), dies=Deck(*files(DIES, 1, 2, 3, 4), *files(ZED, 11, 24)), pitch=(2.5, 5.5)),
    'spitter': dict(
        groan=Deck(*[(GHOUL, a, b) for a, b in [(.1, 2.0), (3.15, 4.4), (5.4, 7.6), (11.9, 14.1), (15.1, 17.3), (18.3, 20.5), (28.4, 30.4)]]),
        bark=Deck((GHOUL, 2.25, 2.95), (GHOUL, 21.8, 22.6), (GHOUL, 23.3, 24.25), (GHOUL, 24.9, 25.85)), dies=Deck((GHOUL, 26.5, 27.6), (GHOUL, 23.3, 24.25), (GHOUL, 24.9, 25.85), (GHOUL, 21.8, 22.6)), pitch=(-1.0, 1.5)),
    'tank': dict(
        groan=Deck(*files(CALL, '1_zombey', '2_zombey', '3_zombey', '6_zombey', '7_zombey'), (SCRAP, 1.6, 3.8), (SCRAP, 5.75, 7.7)),
        bark=Deck((SCRAP, 4.1, 5.4), *files(GROWL, 5, 7, 9, 13)), dies=Deck((SCRAP, 0, 1.3), *files(CALL, '4_zombey_0', '2_zombey'), (MOAN, .2, 2.0)), pitch=(-6.5, -4.5)),
    'brute': dict(
        groan=Deck((IDLE, .9, 3.6), (IDLE, 3.9, 5.9), (IDLE, 6.9, 8.5), (IDLE, 14.1, 16.45), (IDLE, 16.8, 18.8), (IDLE, 22.8, 23.9), (IDLE, 24.1, 25.4)),
        bark=Deck((ROARS, 0, 1.0), (ROARS, 3.55, 4.5), (ROARS, 9.35, 10.2), *files('bear-growls/bear_0{}.flac', 1, 2)), dies=Deck((ROARS, 1.8, 2.95), (ROARS, 5.3, 6.4), (ROARS, 7.0, 8.75)), pitch=(-3.0, -1.0)),
}


def throat(r, kind, what, k):
    v = VOICE[kind]
    x = hp(v[what](r, k), 45 if kind in ('brute', 'tank') else 90)
    x = tune(squash(x, -22, 2.0), r.uniform(*v['pitch']))
    if kind == 'spitter':                                   # bubbles in it
        b = Deck(*files('80-cc0-creature-sfx/burble_0{}.ogg', 1, 2))(r, k)
        x = mix((0, x), (.05, tune(b, r.uniform(-3, 2)), .45))
    if kind in ('brute', 'tank'):                           # the chest under the voice
        x = mix((0, x), (0, sat(lp(tune(x, -5), 220), 2.0)[:len(x)], .4))
    return x


def groan(r, k, kind):
    x = throat(r, kind, 'groan', k)
    if kind == 'runner':                                    # quick, twice
        x = mix((0, x), (len(x) / SR * r.uniform(.8, 1.0), throat(r, kind, 'bark', k), .8))
    return fade(x[:n_of(2.1)], .01, .25)


def zombie_attack(r, k, kind):
    v = short(throat(r, kind, 'bark', k), 1.0 if kind in ('brute', 'tank') else .7)
    at = .16
    if kind in ('brute', 'tank'):
        blow = mix((0, short(tune(HEAVY(r, k), -4), .4, .13), 1.2), (0, thump(.25, 150, 48, .06), .25), (.01, short(CRACK(r), .3, .1), .4))
    else:                                                   # nails and teeth
        blow = mix((0, short(PUNCH(r, k), .2, .06), .7), (.005, short(tune(MEAT(r, k), 2), .3), .7), (.02, short(hp(SPLAT(r), 500), .25, .08), .4))
    return mix((0, v), (at, blow, .8))


def zombie_hurt(r, k, kind):
    x = throat(r, kind, 'bark', k + 3)
    return short(x, .45 if kind in ('brute', 'tank') else .32, .2)


def zombie_die(r, k, kind):
    big = kind in ('brute', 'tank')
    x = throat(r, kind, 'dies', k)[:n_of(1.9)]
    x = glide(x, .5, -5 if big else -4)                     # the breath leaving
    y = [(0, fade(x, .003, .25)), (max(.3, len(x) / SR * .6), fall(r, k, 1.0 if kind == 'brute' else .7 if big else 0), .5 if big else .4)]
    if kind == 'spitter':
        y.append((.1, short(tune(WET(r, k), -2), .8, .3), .7))
    return mix(*y)


def roar(r, k, kind):
    a = Deck((ROARS, 1.8, 2.95), (ROARS, 7.0, 8.75), (ROARS, 0, 1.0), (ROARS, 9.35, 10.2), (ROARS, 5.3, 6.4))(r, k)
    b = Deck(*files('bear-growls/bear_0{}.flac', 1, 2), (SCRAP, 0, 1.3), (SCRAP, 8.1, 9.4))(r, k)
    s = -5 if kind == 'boss' else -2.5
    y = mix((0, tune(a, s + r.uniform(-.7, .7))), (.03, tune(b, s - 3), .8), (0, lp(tune(a, s - 12), 200), .5))
    return fade(reverb(sat(y, 2.0), 'street', .4, sec=1.6)[:, :n_of(2.9)], .003, .9)


def spit(r, k):
    s = Deck(*files('80-cc0-creature-sfx/spit_0{}.ogg', 1, 2, 3))(r, k)
    return mix((0, short(throat(r, 'spitter', 'bark', k), .4), .6), (.2, tune(s, r.uniform(-4, -1)), 1.0), (.3, short(SLIME(r, k), .3, .12), .5))


def acid(r, k):
    """Bile landing, then eating in."""
    n = .7
    fizz = hp(white(r, n), 3500) * curve(n, [(0, 0), (.08, 1), (.4, .5), (1, 0)]) * (.4 + .6 * np.abs(np.interp(np.arange(n_of(n)), np.arange(0, n_of(n), 90), r.standard_normal(len(range(0, n_of(n), 90))))))
    return mix((0, short(WET(r, k), .4, .15), 1.0), (0, short(SLIME(r, k), .4), .7), (.03, fizz, .12))


def bite(r, k):
    eat = Deck(*files('80-cc0-creature-sfx/eat_0{}.ogg', 1, 4))(r, k)
    return mix((0, throat(r, 'walker', 'bark', k), .8), (.12, short(BONE(r, k), .4, .15), .7), (.14, tune(MEAT(r, k), 1), .9), (.25, tune(eat, -3), .6), (.3, short(WET(r, k), .5, .2), .5))


# ── The living ───────────────────────────────────────────────────
MAN = 'zombie-skeleton-monster-voice-effects/human{}.wav'


def human(r, k, deep, what):
    d = {'dies': Deck(*files(MAN, 'Death1', 'Death2')), 'shout': Deck(*files(MAN, 'Yell1', 'Yell2', 'Yell4', 'Yell5')), 'hurt': Deck(*files(MAN, 'Yell3', 'Yell1', 'Yell5'))}[what]
    s = 2.2 - 4.4 * deep + r.uniform(-.5, .5)
    x = tune(d(r, k), s)
    if what == 'dies':
        return mix((0, glide(x, 0, -2.5)), (.42, fall(r, k), .45))
    if what == 'hurt':
        return short(tune(x, 1), .28, .13)
    return reverb(x, 'street', .14, sec=.6)[0]


# name: (variations, function(r, k), loudness dB: loudest 60 ms, weighted)
SOUNDS = {
    'hit.flesh': (10, lambda r, k: hit(r, k, 'flesh'), -28), 'hit.light': (6, lambda r, k: hit(r, k, 'light'), -29),
    'hit.heavy': (8, lambda r, k: hit(r, k, 'heavy'), -26), 'hit.wet': (6, lambda r, k: hit(r, k, 'wet'), -28),
    'gore': (8, gore, -27), 'acid': (5, acid, -26), 'bite': (4, bite, -20), 'spit': (5, spit, -25),
    'bhit': (6, base_hit, -18), 'bhit.wood': (6, plank_hit, -22), 'thud': (4, crate, -20), 'fall': (6, fall, -28), 'zdie.thud': (6, fall, -31),
    'clink.metal': (8, lambda r, k: bullet_in(r, k, 'metal'), -30), 'clink.wood': (6, lambda r, k: bullet_in(r, k, 'wood'), -30), 'stone': (8, lambda r, k: bullet_in(r, k, 'stone'), -32),
    'explosion': (3, explosion, -12), 'grenade': (3, lambda r, k: explosion(r, k, True), -11.5),
    'roar.brute': (5, lambda r, k: roar(r, k, 'brute'), -18), 'roar.boss': (4, lambda r, k: roar(r, k, 'boss'), -15),
    'hhurt': (8, lambda r, k: human(r, k, r.random(), 'hurt'), -27),
}
for _z, _n, _g in [('walker', 21, -28), ('runner', 11, -27), ('spitter', 7, -28), ('tank', 7, -26), ('brute', 7, -25)]:
    SOUNDS['groan.' + _z] = (_n, (lambda r, k, z=_z: groan(r, k, z)), _g)
    SOUNDS['zatk.' + _z] = (8 if _z == 'walker' else 5, (lambda r, k, z=_z: zombie_attack(r, k, z)), _g + 3)
    SOUNDS['zhurt.' + _z] = (6 if _z == 'walker' else 4, (lambda r, k, z=_z: zombie_hurt(r, k, z)), _g - 2)
    SOUNDS['zdie.' + _z] = (9 if _z == 'walker' else 5, (lambda r, k, z=_z: zombie_die(r, k, z)), _g + (5 if _z in ('tank', 'brute') else 3))
for _d in range(4):
    SOUNDS[f'hdie.{_d}'] = (4, (lambda r, k, d=_d: human(r, k, d / 3, 'dies')), -23)
    SOUNDS[f'hshout.{_d}'] = (4, (lambda r, k, d=_d: human(r, k, d / 3, 'shout')), -25)
for _m, _l in [('knife', -26), ('bat', -22), ('machete', -23), ('axe', -20)]:
    SOUNDS['melee.' + _m] = (8, (lambda r, k, m=_m: melee(r, k, m)), _l)
    SOUNDS['swish.' + _m] = (5, (lambda r, k, m=_m: swing(r, k, m)), _l - 9)
for _m in ['knife', 'bat', 'axe']:
    SOUNDS['mbreak.' + _m] = (4, (lambda r, k, m=_m: weapon_break(r, k, m)), -25)
