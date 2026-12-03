"""The missiles. Lengths in metres are real, fins are a bit larger so each one is recognisable at a glance."""
from kit import *

def tube(m, l, r, c, nose, nl): m.tube((-l / 2, 0, 0), (l / 2 - nl, 0, 0), r, c); m.body([(l / 2 - nl, r, r, 0), (l / 2 - nl * .5, r * .75, r * .75, 0), (l / 2, .01, .01, 0)], nose, 12); m.tube((-l / 2 - .02, 0, 0), (-l / 2 - .12, 0, 0), r * .75, BLACK())
def fins(m, f, r, y0, y1, c, rear=None, t=.07):
    """Four fins: f and r are front and rear x at the body, y1 the span."""
    k = rear if rear is not None else r; q = math.sqrt(.5)
    for s in (1, -1):
        for z in (1, -1): m.rings([[(f, y0 * q * s, y0 * q * z - t), (f, y0 * q * s, y0 * q * z + t), (r, y0 * q * s, y0 * q * z + t), (r, y0 * q * s, y0 * q * z - t)], [(f - (f - r) * .6, y1 * q * s, y1 * q * z - t), (f - (f - r) * .6, y1 * q * s, y1 * q * z + t), (k, y1 * q * s, y1 * q * z + t), (k, y1 * q * s, y1 * q * z - t)]], c)
W = lambda: WHITE(); G = lambda: mat("mgrey", (.5, .54, .57), .5, dirt=0); R = lambda: mat("mred", (.7, .08, .05), .5, dirt=0); Y = lambda: mat("mband", (.85, .6, .08), .5, dirt=0); GR = lambda: mat("mgreen", (.25, .36, .26), .5, dirt=0); BR = lambda: mat("mbrown", (.42, .22, .1), .5, dirt=0)

def simple(l, r, body, nose, nl, sets, band=None):
    def b():
        m = Model("m"); tube(m, l, r, body(), nose(), nl)
        for f, e, y, c in sets: fins(m, f, e, r, y, c())
        if band: m.tube((band[0], 0, 0), (band[0] - band[1], 0, 0), r * 1.08, band[2]())
        return m.join()
    return b
def granit():
    m = Model("m"); m.body([(5, .05, .05, 0), (4.6, .45, .45, 0), (3.6, .8, .8, 0), (-4, .85, .85, 0), (-5, .6, .6, 0)], GR()); m.tube((4.9, 0, 0), (4.0, 0, 0), .32, BLACK(), .62); m.wing((.8, -1.8, .7), (-1.2, -2.2, 2.6), GR(), .25); m.wing((-3.4, -4.8, .6), (-4.2, -5.0, 1.8), GR(), .2); m.fin((-3.2, -4.8, .6), (-4.2, -5.0, 2.0), GR()); m.tube((2.6, 0, 0), (2.1, 0, 0), .88, R()); return m.join()
def kh22():
    m = Model("m"); m.body([(5.8, .02, .02, 0), (4.2, .42, .42, 0), (2, .55, .55, 0), (-5, .55, .55, 0), (-5.8, .42, .42, 0)], W()); m.wing((1.2, -4.4, .45), (-3.4, -4.6, 2.3), W(), .2); m.fin((-3.6, -5.6, .4), (-4.8, -5.8, 2.0), W()); m.wing((-4.2, -5.6, .4), (-5, -5.8, 1.4), G(), .15); m.tube((3.2, 0, 0), (2.7, 0, 0), .57, R()); return m.join()
def bazalt():
    m = Model("m"); m.body([(5.85, .03, .03, 0), (4.9, .34, .34, 0), (3.6, .52, .52, 0), (-5, .52, .52, 0), (-5.85, .4, .4, 0)], G()); m.body([(1.6, .34, .3, -.62), (.8, .42, .4, -.6), (-3.8, .4, .34, -.5), (-5, .1, .1, -.4)], G()); m.tube((1.7, 0, -.62), (1.5, 0, -.62), .3, BLACK()); m.wing((.6, -1.6, .45), (-1.0, -2.0, 2.0), BR(), .2); m.wing((-4.0, -5.4, .4), (-4.8, -5.7, 1.5), G(), .16); m.fin((-3.9, -5.5, .4), (-4.9, -5.8, 1.6), G()); m.tube((4.95, 0, 0), (4.5, 0, 0), .4, W()); m.tube((2.9, 0, 0), (2.5, 0, 0), .55, Y()); return m.join()
def moskit():
    m = Model("m"); m.body([(4.7, .02, .02, 0), (3.4, .4, .4, 0), (2.6, .46, .46, 0), (-4.2, .48, .48, 0), (-4.7, .4, .4, 0)], G())
    q = .72
    for s in (1, -1):
        for z in (1, -1): m.tube((1.4, q * s * .85, q * z * .85), (-3.4, q * s * .85, q * z * .85), .24, G()); m.ball((1.5, q * s * .85, q * z * .85), (.35, .22, .22), R())
    fins(m, -.2, -2.2, .5, 1.5, G()); fins(m, -3.6, -4.6, .4, 1.2, G()); return m.join()

def torpedo(l, r, body, nose, bands=(), twin=True):
    """Blunt nose, thin tail with four fins, and two bronze screws turning against each other (or a shrouded one)."""
    def b():
        m = Model("m"); h = l / 2; z = mat("bronze", (.62, .38, .12), .32, .5, dirt=0)
        m.body([(h, r * .3, r * .3, 0), (h - r * .25, r * .72, r * .72, 0), (h - r * .9, r, r, 0), (h - r * 2.4, r, r, 0)], nose(), 16); m.tube((h - r * 2.4, 0, 0), (-h + r * 4.6, 0, 0), r, body()); m.tube((-h + r * 4.6, 0, 0), (-h + r * .6, 0, 0), r, body(), r * .4)
        for x, w, c in bands: m.tube((x, 0, 0), (x - w, 0, 0), r * 1.06, c())
        fins(m, -h + r * 3.4, -h + r * 1.6, r * .6, r * 1.9, BLACK(), t=r * .16)
        if twin: m.tube((-h + r * 1.2, 0, 0), (-h + r * .95, 0, 0), r * .95, z); m.tube((-h + r * .5, 0, 0), (-h + r * .25, 0, 0), r * .85, z)
        else: m.tube((-h + r * 1.2, 0, 0), (-h, 0, 0), r * 1.0, z, r * .8)
        return m.join()
    return b

# id: (model, length, pixels)
ALL = {
 "granit": (granit, 10, 50), "kh22": (kh22, 11.6, 52), "moskit": (moskit, 9.4, 42), "bazalt": (bazalt, 11.7, 50),
 "harpoon": (simple(4.6, .2, W, G, .5, [(.6, -.3, .62, G), (-1.7, -2.2, .5, G)], (1.4, .25, Y)), 4.6, 31),
 "sm2": (simple(4.7, .2, W, G, .7, [(.9, -1.5, .42, G), (-1.7, -2.3, .7, G)]), 4.7, 31), "sparrow": (simple(3.7, .15, W, G, .5, [(.4, -.2, .6, G), (-1.4, -1.8, .5, G)]), 3.7, 23),
 "s300f": (simple(7.5, .3, GR, G, 1.4, [(-2.9, -3.6, .85, G)]), 7.5, 35), "uragan": (simple(5.5, .24, G, W, .9, [(.6, -1.9, .5, G), (-2.1, -2.7, .8, G)]), 5.5, 29), "kinzhal": (simple(2.9, .16, GR, W, .5, [(.9, .5, .42, G), (-.9, -1.4, .55, G)]), 2.9, 20),
 "phoenix": (simple(4.0, .23, W, G, .75, [(.1, -1.5, .62, W), (-1.5, -1.95, .62, W)], (.9, .16, Y)), 4.0, 32),       # Short, fat and white.
 "amraam": (simple(3.7, .11, G, G, .55, [(.3, -.35, .42, G), (-1.35, -1.75, .46, G)], (.75, .1, Y)), 3.7, 27),           # Slim and grey.
 "aim7": (simple(3.7, .14, W, G, .5, [(.45, -.35, .68, G), (-1.35, -1.8, .55, W)], (.8, .12, Y)), 3.7, 27),                 # Big wings in the middle.
 "sidewinder": (simple(2.9, .1, G, BLACK, .16, [(1.15, .75, .42, G), (-.85, -1.4, .48, G)], (.5, .1, BR)), 2.9, 22),        # Small, canards right behind the nose.
 "r27": (simple(4.1, .16, W, W, .7, [(1.35, 1.1, .34, G), (.35, -.4, .78, BLACK), (-1.5, -1.95, .62, W)]), 4.1, 30),      # Black butterfly fins.
 "r27t": (simple(4.0, .16, W, BLACK, .35, [(1.35, 1.1, .34, G), (.35, -.4, .78, BLACK), (-1.5, -1.95, .62, W)], (.9, .14, R)), 4.0, 30),
 "mk48": (torpedo(5.8, .33, lambda: mat("tgreen", (.08, .19, .12), .45, dirt=0), BLACK, [(1.5, .22, Y)], False), 5.8, 36),
 "type65": (torpedo(7.2, .33, lambda: mat("tsteel", (.52, .56, .58), .35, .3, dirt=0), lambda: mat("tnose", (.55, .12, .07), .45, dirt=0), [(1.9, .2, BLACK), (-1.4, .2, BLACK)]), 7.2, 42),      # The 53-65K.
 "mk46": (torpedo(2.6, .21, W, BLACK, [(.45, .14, GR)]), 2.6, 20),
 "r73": (simple(2.9, .13, W, BLACK, .25, [(1.15, .9, .3, G), (.85, .5, .44, BLACK), (-.8, -1.35, .52, G)], (-.4, .14, GR)), 2.9, 23),
}
