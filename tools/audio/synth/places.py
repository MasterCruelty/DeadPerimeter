"""Ambient loops: each one a few seconds of a place, cut into a seamless
circle. LOOPS: name → (seconds, function(r, seconds), loudness)."""
import numpy as np

from .dsp import SR, balance, bp, colored, curve, exp_env, grains, hp, lp, metal, modal, n_of, pan, reverb, sat, saw, seamless, sine, svf, thump, tt, wander, white
from .recorded import groan
from .sfx import _pop, _snap, scream

XF = .8


def _wide(r, make):
    return np.stack([make(r), make(r)])


def _circle(x, sec):
    return seamless(x, sec, XF)


def heli(r, sec):
    """A Black Hawk: four blades slapping, tail rotor, gearbox, turbines."""
    T = sec + XF
    t = tt(T)
    slap_hz = 17.0
    ph = t * slap_hz
    u = ph % 1.0
    amp = 1 + .25 * np.sin(2 * np.pi * ph / 4)              # no two blades alike
    pulse = np.exp(-u * 9) * (1 - np.exp(-u * 60)) * amp
    slap = lp(white(r, T), 900) * pulse * 2.2 + np.sin(2 * np.pi * 52 * (u / slap_hz) * 1.0) * pulse * 1.2
    wash = bp(colored(r, T, 2), 250, 5000) * (.35 + .65 * pulse) * .8
    tail = lp(saw(102.0, len(t)), 900) * .16
    whine = (sine(1730.0, len(t)) * .05 + sine(2595.0, len(t)) * .025 + sine(692.0, len(t)) * .05) * (1 + .3 * wander(r, T, 2, .5))
    m = sat(slap, 1.6) + wash + tail + whine
    side = bp(white(r, T), 400, 4000) * (.3 + .7 * np.roll(pulse, n_of(.012))) * .25
    return _circle(reverb(np.stack([m + side, m - side]), 'street', .22, sec=1.0)[:, :n_of(T)], sec)


def wind(r, sec):
    T = sec + XF
    gust = np.clip(1 + wander(r, T, .5, .55), .2, 2.4)

    def side(r):
        a = svf(colored(r, T, 4), 240 + 420 * gust, .8) * gust
        w = svf(white(r, T), 520 + 260 * gust, 14, 'band') * gust ** 2.4 * .16       # wires and window frames
        w += svf(white(r, T), 830 + 420 * gust, 18, 'band') * gust ** 3 * .08
        return a + w + hp(colored(r, T, 3), 1500) * gust ** 2 * .12
    return _circle(_wide(r, side), sec)


def rain(r, sec):
    """Steady rain on asphalt and sheet metal: a soft bed, drops near by."""
    T = sec + XF
    swell = np.clip(1 + wander(r, T, .3, .18), .6, 1.5)

    def side(r):
        y = bp(white(r, T), 900, 7500) * .30 + bp(colored(r, T, 3), 250, 1400) * .55
        y += grains(r, T, int(T * 90), lambda u: bp(_snap(r), 1200, 6500) * r.uniform(.05, .45))
        y += grains(r, T, int(T * 7), lambda u: bp(_snap(r), 500, 2600) * r.uniform(.2, .7))
        return y * swell
    return _circle(_wide(r, side), sec)


def static(r, sec):
    """An empty channel: hiss, hum, a whistle drifting past, sparks."""
    T = sec + XF
    x = bp(white(r, T), 500, 4200) * np.clip(1 + wander(r, T, 1.2, .35), .3, 2)
    x += sine(1180 + 260 * wander(r, T, .6, 1.0)) * .012 * np.clip(wander(r, T, .8, 1.0), 0, 2)
    x += bp(np.sign(sine(100.0, n_of(T))), 200, 1800) * .02
    x += grains(r, T, int(T * 9), lambda u: _snap(r) * r.uniform(.1, .7))
    return _circle(x, sec)


def city(r, sec):
    """New Haven asleep: traffic far off, a transformer, air plant on roofs."""
    T = sec + XF

    def side(r):
        far = lp(colored(r, T, 4.5), 420) * np.clip(1 + wander(r, T, .5, .5), .2, 2)
        plant = sum(sine(f * (1 + wander(r, T, 1, .001))) * a for f, a in [(59.8, .12), (119.7, .09), (179.6, .04), (239.4, .03)])
        return far + plant + bp(colored(r, T, 3), 600, 3000) * .1
    y = _wide(r, side)
    for _ in range(3):                                      # cars passing blocks away
        at = r.uniform(.5, T - 3.5)
        L = r.uniform(2.2, 3.2)
        e = np.sin(np.pi * np.linspace(0, 1, n_of(L))) ** 2
        c = pan(bp(colored(r, L, 2), 180, 1400) * e * .3, r.uniform(-.8, .8))
        i = n_of(at)
        c = c[:, :y.shape[1] - i]
        y[:, i:i + c.shape[1]] += c
    return _circle(y, sec)


def night(r, sec):
    """The dead city past the wall: wind, sheet metal, them, far away."""
    T = sec + XF
    y = _wide(r, lambda r: svf(colored(r, T, 4), 260 + 200 * np.clip(1 + wander(r, T, .4, .6), .1, 2.5), .7))
    for _ in range(int(T * 1.1)):                           # moans from the blocks
        g = groan(r, None, str(r.choice(['walker', 'walker', 'walker', 'brute'])))
        g = reverb(lp(g, 900), 'far', 1.0, .15, sec=2.0)
        g = g * np.array([[1 + (p := r.uniform(-.8, .8))], [1 - p]]) * r.uniform(.15, .5)
        i = n_of(r.uniform(0, max(.1, T - 1.5)))
        g = g[:, :y.shape[1] - i]
        y[:, i:i + g.shape[1]] += g
    for _ in range(2):
        m = reverb(modal(1.6, [(r.uniform(150, 260) * k, .3 / k, 1 / k) for k in (1, 2.3, 3.9)], r, .02), 'far', .9, .1, sec=2.0) * .25
        i = n_of(r.uniform(0, T - 2))
        m = m[:, :y.shape[1] - i]
        y[:, i:i + m.shape[1]] += m
    return _circle(y, sec)


def fire(r, sec):
    """Buildings burning: the draught, and timber cracking in it."""
    T = sec + XF
    lick = np.clip(1 + wander(r, T, 5, .4), .2, 2.2)

    def side(r):
        roar = lp(colored(r, T, 4), 380) * lick
        hiss = bp(white(r, T), 1200, 7000) * .05 * lick
        return roar + hiss
    y = _wide(r, side)
    for _ in range(int(T * 17)):
        g = pan(_snap(r) * r.uniform(.05, 1) ** 2.2 * 1.6, r.uniform(-.9, .9))
        i = int(r.uniform(0, y.shape[1] - g.shape[1]))
        y[:, i:i + g.shape[1]] += g
    for _ in range(int(T * .7)):
        g = pan(thump(.18, 330, 120, .03) + bp(white(r, .18), 300, 2400) * exp_env(.18, .03), r.uniform(-.6, .6)) * r.uniform(.2, .6)
        i = int(r.uniform(0, y.shape[1] - g.shape[1]))
        y[:, i:i + g.shape[1]] += g
    return _circle(y, sec)


def room(r, sec):
    """Indoors with the power dying: ballast hum, a drip, settling walls."""
    T = sec + XF
    y = _wide(r, lambda r: lp(colored(r, T, 5), 240) * .8)
    b = bp(np.sign(sine(100.0, n_of(T))), 180, 2600) * .05 * np.clip(1 + .8 * wander(r, T, 9, .5), 0, 2) * (wander(r, T, 1.2, 1.0) > -.6)
    y = y + lp(b, 2600)
    for k in range(int(T / 1.7)):
        d = np.concatenate([_pop(r), np.zeros(200)]) * .35
        d = reverb(d, 'room', .9, sec=.6)
        i = n_of(.4 + k * 1.7 + r.uniform(0, .5))
        d = d[:, :max(0, y.shape[1] - i)]
        y[:, i:i + d.shape[1]] += d
    return _circle(y, sec)


def crowd(r, sec):
    """A street full of people running."""
    T = sec + XF
    y = np.zeros((2, n_of(T)))
    for _ in range(int(T * 5)):
        s = scream(r)
        s = lp(s, r.uniform(1800, 5200)) * r.uniform(.08, .35)
        i = n_of(r.uniform(0, max(.1, T - 1.2)))
        s = s[:, :y.shape[1] - i]
        y[:, i:i + s.shape[1]] += s
    for _ in range(int(T * 26)):                            # feet
        g = pan((thump(.05, 260, 120, .012) + bp(white(r, .05), 500, 3500) * exp_env(.05, .008)) * r.uniform(.03, .16), r.uniform(-.9, .9))
        i = int(r.uniform(0, y.shape[1] - g.shape[1]))
        y[:, i:i + g.shape[1]] += g
    y += _wide(r, lambda r: bp(colored(r, T, 3), 250, 2200) * np.clip(1 + wander(r, T, 2, .4), .2, 2) * .08)
    return _circle(y, sec)


def engine(r, sec):
    """Diesel trucks in column."""
    T = sec + XF
    n = n_of(T)
    y = np.zeros((2, n))
    for p in (-.6, .1, .7):
        rpm = 26 * r.uniform(.9, 1.12) * (1 + wander(r, T, .7, .02))
        ph = np.cumsum(rpm) / SR
        fire_ = np.exp(-(ph % 1.0) * 7) * (1 + .3 * np.sin(2 * np.pi * ph / 6))
        x = lp(white(r, T), 700) * fire_ * 1.5 + lp(saw(rpm * 3), 260) * .5 + bp(white(r, T), 1500, 5000) * fire_ * .12
        y += pan(x, p)
    y += _wide(r, lambda r: bp(colored(r, T, 3), 300, 3000) * .35)
    return _circle(y, sec)


def bed(r, sec):
    """Stands in for the music at the wall when MUSIC is off."""
    from .score import drone
    y = drone(38, sec + XF, .12, .6)
    return _circle(y, sec)


LOOPS = {
    'heli': (8 / 17.0 * 12, heli, -26), 'wind': (13.0, wind, -36), 'static': (7.0, static, -39), 'cityHum': (12.0, city, -36), 'night': (17.0, night, -38),
    'fire': (9.0, fire, -38), 'rain': (11.0, rain, -39), 'room': (9.0, room, -40), 'crowd': (9.0, crowd, -31), 'engine': (6.0, engine, -32), 'bed': (12.0, bed, -29),
}
