"""The submarines, whole as if they lay on the water. The middle of the pressure hull is at z = 0, because the game draws them under water and turns them around it."""
from kit import *

def tiles(name, rgb): return paint(name, rgb, rough=.42, lines=(4.2, 2.4))
def seam(): return mat("seam", (.012, .014, .016), .7, dirt=0)
def lid(): return mat("sublid", (.105, .115, .125), .45, dirt=.08)

def screw(m, x, y, z, r, n=7):
    """Seven curved blades of bronze."""
    c = mat("bronze", (.62, .38, .12), .32, .5, dirt=.05); m.tube((x + .7, y, z), (x - .9, y, z), r * .24, c, r * .1)
    for i in range(n):
        a = i * math.tau / n; ring = [(x + dx, y + math.cos(a + t) * r * k, z + math.sin(a + t) * r * k) for dx, t, k in ((.35, -.12, .2), (.45, .05, .62), (.1, .42, 1), (-.25, .58, .96), (-.25, .42, .55), (-.2, .2, .2))]
        m.rings([ring, [(p[0] - .16, p[1], p[2]) for p in ring]], c)

def hatch(m, x, y, z, r): m.tube((x, y, z), (x, y, z + .12), r, lid()); m.ring((x, y, z + .1), r * 1.25, .22, mat("hatchring", (.55, .57, .57), .6, dirt=.1), 18)

def sail(m, secs, z, skin):
    """secs from the foot upwards: (height, front x, rear x, half width). Round in front, thin behind."""
    rings = []
    for h, f, r, w in secs:
        L = f - r; half = [(f, 0), (f - L * .03, w * .45), (f - L * .1, w * .8), (f - L * .25, w), (f - L * .55, w * .92), (f - L * .8, w * .55), (r, .06)]
        rings.append([(x, y, z + h) for x, y in half] + [(x, -y, z + h) for x, y in reversed(half[1:])])
    m.rings(rings, skin)

def losangeles():
    """Flight II: planes on the sail, and twelve Tomahawk tubes in the bow."""
    m = Model("losangeles"); k = tiles("sub688", (.042, .047, .053)); e = mat("subplane", (.060, .067, .075), .45, dirt=.1); R = 5.05
    nose = mat("dome", (.030, .033, .038), .35, dirt=.05)
    m.body([(55, .05, .05, 0), (54.6, 1.35, 1.35, 0), (53.6, 2.45, 2.45, 0), (52, 3.4, 3.4, 0), (49.5, 4.25, 4.25, 0), (46, 4.85, 4.85, 0)], nose, 32)
    m.body([(46, 4.86, 4.86, 0), (42, R, R, 0), (-14, R, R, 0), (-24, 4.75, 4.75, 0), (-34, 3.85, 3.85, 0), (-43, 2.55, 2.55, 0), (-50, 1.35, 1.35, 0), (-53, .85, .85, 0)], k, 32)
    m.tube((46.1, 0, 0), (45.85, 0, 0), 4.86, seam(), 4.9, 32)
    m.box((7.5, 0, 4.72), (49, 2.5, .48), e, .1)                                                                        # The flat walkway.
    for i in range(6):                                                                                                 # Twelve vertical tubes.
        for s in (1, -1): m.tube((43 - i * 1.75, s * 1.35, 4.5), (43 - i * 1.75, s * 1.35, 5.06), .72, lid(), n=12)
    m.body([(27, .05, .05, 2.6, -4.45), (25, .5, .5, 2.6, -4.45), (-14, .5, .5, 2.6, -4.45), (-30, .4, .4, 2.0, -3.75), (-33, .05, .05, 1.9, -3.5)], e, 10)      # Housing of the towed sonar, on starboard.
    sail(m, [(-.8, 27.6, 18.2, 1.5), (2.6, 27.3, 18.5, 1.3), (5.0, 27.0, 18.8, 1.2)], R, e)
    sail(m, [(3.25, 27.32, 18.45, 1.36), (4.2, 27.18, 18.6, 1.33)], R, TEAM())
    m.wing((25.4, 22.2, 1.0), (24.6, 22.6, 5.6), e, .55, (R + 2.4, R + 2.4))                                        # Fairwater planes.
    m.box((25.3, 0, R + 4.95), (1.7, 1.3, .2), seam()); m.tube((23, .25, R + 4.8), (23, .25, R + 8.2), .2, STEEL(), .16, 8); m.tube((21.9, -.25, R + 4.8), (21.9, -.25, R + 7.0), .26, lid(), n=8); m.tube((20.8, .1, R + 4.8), (20.8, .1, R + 6.0), .2, lid(), n=8)
    for x in (33, 9, -13): hatch(m, x, 0, 5.18, .85)
    m.wing((-43.5, -49.5, 1.6), (-46.5, -50, 8.2), e, .8, (0, 0)); m.box((-48.2, 7.9, -1.6), (4.2, .3, 3.2), e, both=True)          # Cross stern, with plates on the tips.
    m.fin((-43.0, -49.5, 1.5), (-46.8, -50, 8.4), e, 0, 0, .8); m.fin((-43.5, -49.5, -1.5), (-46.5, -50, -7.4), e, 0, 0, .8)
    m.tube((-53, 0, 0), (-54, 0, 0), .85, STEEL(), .6); screw(m, -53.8, 0, 0, 3.1)
    return m.join()

def oscar():
    """The Granit tubes lie between the two hulls, twelve on each side, and every lid covers two of them."""
    m = Model("oscar"); k = tiles("sub949", (.036, .041, .046)); e = mat("subplane9", (.056, .063, .070), .45, dirt=.1); Z = 5.4
    m.body([(77.5, .1, .1, 0), (77, 2.6, 1.5, 0), (75.4, 4.9, 2.8, 0), (72.5, 6.8, 3.9, 0), (67, 8.2, 4.8, 0), (59, 8.95, 5.25, 0), (48, 9.1, Z, 0), (-22, 9.1, Z, 0), (-36, 8.5, 5.1, 0), (-49, 7.1, 4.2, 0), (-60, 5.0, 3.0, 0), (-69, 2.5, 1.7, 0), (-73, .4, .5, 0)], k, 40, 2.5)
    m.box((18, 0, Z - .3), (84, 4.6, .5), e, .12)
    def on(y): return Z * max(0.0, 1 - (abs(y) / 9.1) ** 2.5) ** .4                                                    # The curve of the hull.
    def patch(s, x0, x1, y0, y1, up, c):
        ys = [y0 + (y1 - y0) * i / 5 for i in range(6)]; m.rings([[(q, s * y, on(y) + up) for y in ys] + [(q, s * y1, on(y1) - .5), (q, s * y0, on(y1) - .5)] for q in (x0, x1)], c)
    for i in range(6):                                                                                                 # Six long lids per side.
        x = 38.5 - i * 8.3
        for s in (1, -1): patch(s, x + 3.95, x - 3.95, 4.55, 8.35, .07, seam()); patch(s, x + 3.6, x + .12, 4.85, 8.1, .2, lid()); patch(s, x - .12, x - 3.6, 4.85, 8.1, .2, lid()); patch(s, x + .12, x - .12, 4.85, 8.1, .13, e)
    sail(m, [(-.6, 37, 5, 2.9), (2.2, 35.8, 6.5, 2.5), (4.5, 34.6, 8, 2.1)], Z, mat("sail9", (.082, .090, .098), .45, dirt=.1))
    sail(m, [(2.75, 35.62, 6.7, 2.52), (3.6, 35.2, 7.25, 2.38)], Z, TEAM())
    m.box((32, 0, Z + 4.45), (2.6, 2.4, .2), seam()); m.box((24, 0, Z + 4.45), (6.5, 2.7, .16), lid(), .05); hatch(m, 13, 0, Z + 4.45, .6)
    m.tube((28.6, .4, Z + 4.4), (28.6, .4, Z + 8.0), .24, STEEL(), .18, 8); m.tube((19, -.4, Z + 4.4), (19, -.4, Z + 6.6), .36, lid(), n=8); m.tube((17, .4, Z + 4.4), (17, .4, Z + 5.9), .25, lid(), n=8)
    for x in (54, -5, -20): hatch(m, x, 0, Z + .2, 1.0)
    for s in (1, -1): m.box((58, s * 6.2, 3.9), (4.6, 2.2, .75), lid(), .1)                                           # Bow planes, drawn in.
    m.wing((-52.5, -62, 4.2), (-58.5, -63.5, 11.8), e, 1.1, (0, 0)); m.box((-60.6, 11.5, -1.5), (5, .4, 3.0), e, both=True)
    m.fin((-50.5, -64, 2.6), (-58.5, -65, 10.8), e, 0, 0, 1.2); m.fin((-53, -64, -2.6), (-58.5, -65, -7.5), e, 0, 0, 1.1)
    for s in (1, -1): m.body([(-50, .3, .3, -.2, s * 4.6), (-56, 1.45, 1.45, -.2, s * 4.7), (-66, 1.15, 1.15, -.2, s * 4.8), (-71.5, .7, .7, -.2, s * 4.8)], k, 16); screw(m, -72, s * 4.8, -.2, 3.0)             # Two shafts.
    return m.join()

ALL = {"losangeles": (losangeles, 110, 226), "oscar": (oscar, 155, 306)}
