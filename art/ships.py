"""The ships. Sizes are the real ones; heights are drawn a little taller so they read from above."""
from kit import *

def us(): return mat("haze", (0.43, 0.47, 0.50), .6), mat("usdeck", (0.20, 0.225, 0.25), .8), mat("usred", (0.30, 0.05, 0.04), .7), mat("uslight", (0.56, 0.60, 0.62), .55)
def ru(): return mat("rugrey", (0.36, 0.43, 0.46), .6), mat("rudeck", (0.34, 0.135, 0.075), .8), mat("rured", (0.30, 0.06, 0.04), .7), mat("rulight", (0.52, 0.58, 0.59), .55)
def flight(): return mat("flightdeck", (0.105, 0.115, 0.125), .9, dirt=.22)

def gun(m, x, z, size, body, twin=False, back=False):
    s = -1 if back else 1
    m.tube((x, 0, z), (x, 0, z + size * .2), size * .62, DARK()); m.box((x, 0, z + size * .2), (size * 1.25, size, size * .75), body, .15, (.62, .7), -s * size * .12)
    for y in ((-size * .18, size * .18) if twin else (0,)): m.tube((x + s * size * .4, y, z + size * .6), (x + s * size * 1.75, y, z + size * .85), size * .09, STEEL(), size * .07, 8)

def ciws(m, x, y, z, us=True):
    m.box((x, y, z), (2.6, 2.6, 1.6), DARK())
    if us: m.tube((x, y, z + 1.5), (x, y, z + 5.2), 1.35, WHITE()); m.ball((x, y, z + 5.2), 1.35, WHITE())
    else: m.box((x, y, z + 1.5), (3.4, 2.6, 2.4), mat("rulight", (0.52, 0.58, 0.59), .55), .3); m.ball((x - 1, y, z + 4.6), 1.1, WHITE())
    m.tube((x + 1, y, z + 2.8), (x + 4, y, z + 3), .35, BLACK())

def helipad(m, x, z, r, line=None):
    l = line or WHITE(); m.box((x, 0, z), (r * 3.0, r * 2.2, .12), flight()); m.ring((x, 0, z + .14), r * .82, .5, l); m.line((x - r * 1.4, 0), (x + r * 1.4, 0), .5, z + .13, l); m.line((x - r * .3, -r * .5), (x - r * .3, r * .5), .5, z + .13, l)

def boat(m, x, y, z, l=9): m.body([(x + l / 2, .1, .1, z + .8), (x + l * .25, 1.3, .9, z + .5), (x - l / 2, 1.3, .9, z + .5)], mat("orange", (.75, .22, .04), .5, dirt=.03), both=False, y=y)

def dish(m, c, r, facing=0.0, w=1.0, h=1.0, col=None):
    """A radar antenna: a slightly curved panel on a post."""
    x, y, z = c; a = math.radians(facing); col = col or mat("radar", (.16, .18, .2), .5); m.tube((x, y, z), (x, y, z + r * .5), r * .14, STEEL()); co, si = math.cos(a), math.sin(a)
    rings = []
    for t in np.linspace(-1, 1, 7):
        yy = t * r * w; xx = -.25 * r * (1 - t * t); hh = r * h * .5 * (1 - .25 * t * t); p = (x + xx * co - yy * si, y + xx * si + yy * co); rings.append([(*p, z + r * .5), (p[0] + .3 * co, p[1] + .3 * si, z + r * .5), (p[0] + .3 * co, p[1] + .3 * si, z + r * .5 + hh * 2), (*p, z + r * .5 + hh * 2)])
    m.rings(rings, col)

def decklines(m, z, a, b, w, stern):
    """Angled landing strip from a to b."""
    W, Y = WHITE(), YELLOW(); d = Vector((b[0] - a[0], b[1] - a[1])).normalized(); n = Vector((-d.y, d.x)); L = (Vector(b) - Vector(a)).length
    for s in (-1, 1): m.line(tuple(Vector(a) + n * w * s), tuple(Vector(b) + n * w * s), .9, z, W)
    t = 0
    while t < L - 8: m.line(tuple(Vector(a) + d * t), tuple(Vector(a) + d * (t + 8)), .9, z, Y); t += 14
    for i in range(4): p = Vector(a) + d * (stern + i * 13); m.line(tuple(p - n * w * 1.1), tuple(p + n * w * 1.1), .45, z + .05, BLACK())
    return d

def nimitz():
    m = Model("nimitz"); g, d, r, li = us(); f = flight(); H = 20.0
    m.hull([(160, 1), (150, 6), (125, 12), (85, 18), (40, 20.5), (-120, 20.5), (-158, 18)], g, d, H - 3, .72, r)
    deck = [(166, 12), (162, 17), (100, 23), (76, 25), (62, 38.5), (-45, 39), (-112, 32), (-150, 26), (-166, 21), (-166, -19), (-152, -24), (-118, -34), (58, -35), (95, -26), (162, -17), (166, -12)]
    m.plate([(x * .985, y * .9) for x, y in deck], H - 6, H - 2, d); m.plate(deck, H - 2, H, g); m.plate([(x * .994, y * .985) for x, y in deck], H - .1, H + .15, f)
    for y in (34, -31): m.box((-20, y, H - 8), (150, 7, 5), DARK(), both=False)                         # Galleries under the deck edge.
    decklines(m, H + .2, (-163, 1), (46, 26.5), 10.5, 34); m.line((-60, -30), (90, -20), .7, H + .2, WHITE()); m.line((-160, -13), (-60, -30), .7, H + .2, WHITE())
    for y0, y1 in ((11, 9), (-11, -8)): m.line((72, y0), (162, y1), 1.1, H + .22, BLACK()); m.line((72, y0 + 2.2), (162, y1 + 1.6), .4, H + .22, WHITE()); m.box((70, y0, H + .1), (10, 12, .35), STEEL())
    for a, b in (((-18, 17), (60, 29)), ((-18, 24), (60, 36))): m.line(a, b, 1.0, H + .24, BLACK())
    el = mat("lift", (.17, .185, .2), .8)
    for x, y in ((44, -30), (3, -31), (-92, -31), (-78, 34)): m.box((x, y, H + .1), (25, 13, .18), el); m.line((x - 12.5, y + (6.5 if y < 0 else -6.5)), (x + 12.5, y + (6.5 if y < 0 else -6.5)), .6, H + .25, YELLOW())
    for x, t in ((148, 0),): m.box((x, 0, H + .15), (10, 2.4, .12), WHITE()); m.box((x, 4.5, H + .15), (10, 2.4, .12), WHITE())   # Hull number.
    ix, iy = -38, -29                                                                                         # The island.
    m.box((ix, iy, H), (38, 9, 11), li, .4, (.96, .9)); m.box((ix + 4, iy, H + 11), (27, 10.5, 4), g, .3); m.box((ix + 4.5, iy, H + 12.4), (27.4, 10.9, 1.3), GLASS()); m.box((ix + 4, iy, H + 15), (21, 8.5, 5), li, .3, (.9, .85)); m.box((ix + 4.5, iy, H + 16.8), (20.6, 8.7, 1.2), GLASS())
    m.box((ix + 3, iy + 4.6, H + 4), (7, .3, 5), WHITE()); m.mast((ix - 2, iy, H + 20), 19, 1.1, g, ((.45, 10), (.7, 7))); dish(m, (ix + 9, iy, H + 20), 5, 30, 1, .7); dish(m, (ix - 10, iy, H + 15), 5.5, -40, 1, .9, STEEL()); m.ball((ix + 1, iy - 3, H + 21.5), 1.6, WHITE()); m.ball((ix - 14, iy + 1.5, H + 13), 2, WHITE())
    m.box((ix - 4, iy, H + 11), (6, 6, 9), DARK(), .3, (.8, .8)); m.mast((ix - 27, iy, H), 18, .9, g, ((.7, 5),))
    for x, y in ((152, 18), (-158, 28), (-156, -24)): m.box((x, y * .72, H - 5), (11, 16, 2.6), g); ciws(m, x, y * .92, H - 2.6)
    for x, y in ((138, -20), (-134, -33)): m.box((x, y * .8, H - 5), (10, 16, 3), g); m.box((x, y, H - 2), (4, 4, 3), li, .3)
    tractor = YELLOW()
    for x, y in ((-64, -24), (-60, -28), (-57, -22), (20, -24), (-110, -18)): m.box((x, y, H + .2), (4.2, 2.4, 1.5), tractor)
    m.plate([(-166, 20.8), (-166, -18.8), (-160, -21), (-160, 22.4)], H + .12, H + .34, TEAM()); m.box((-166.2, 0, H - 9), (.5, 30, 6), TEAM()); m.box((ix - 12, iy + .2, H + 11), (5, 7, .4), TEAM())
    return m.join()

def kuznetsov():
    m = Model("kuznetsov"); g, d, r, li = ru(); f = mat("ruflight", (0.135, 0.14, 0.14), .9, dirt=.25); H = 18.0
    m.hull([(146, 1), (136, 7), (110, 13), (70, 18), (30, 19), (-110, 19), (-146, 17)], g, d, H - 3, .7, r)
    deck = [(98, 20), (72, 23), (30, 35), (-60, 36), (-112, 28), (-153, 22), (-153, -19), (-130, -26), (-100, -33), (64, -35), (84, -26), (98, -20)]
    m.plate([(x * .985, y * .9) for x, y in deck], H - 6, H - 2, d); m.plate(deck, H - 2, H, g); m.plate([(x * .994, y * .985) for x, y in deck], H - .1, H + .15, f)
    jump = [(97, 20, 0), (112, 18.5, 1.0), (126, 17, 2.9), (138, 15, 5.4), (148, 12.5, 8.2), (153, 9.5, 9.8)]          # The ski jump.
    m.rings([[(x, w, H + z), (x, -w, H + z), (x - 1, -w * .82, H - 6 + z * .7), (x - 1, w * .82, H - 6 + z * .7)] for x, w, z in jump], g)
    m.rings([[(x, w * .97, H + z + .15), (x, -w * .97, H + z + .15), (x, -w * .97, H + z - .2), (x, w * .97, H + z - .2)] for x, w, z in jump], f)
    for y in (-.6, .6): m.rings([[(x, y + .35, H + z + .35), (x, y - .35, H + z + .35), (x, y - .35, H + z), (x, y + .35, H + z)] for x, w, z in [(40, 0, 0)] + jump], WHITE())
    for s in (-1, 1): m.rings([[(x, s * (w * .8) + .4, H + z + .35), (x, s * (w * .8) - .4, H + z + .35), (x, s * (w * .8) - .4, H + z), (x, s * (w * .8) + .4, H + z)] for x, w, z in jump], YELLOW())
    decklines(m, H + .2, (-150, 2), (16, 22.5), 10.5, 32); m.line((-70, -8), (95, 0), .8, H + .22, YELLOW()); m.line((-20, 12), (95, 4), .8, H + .22, YELLOW())
    m.tubes((86, 0, H + .05), 6, 2, 5.2, 4.4, mat("ruhatch", (.21, .22, .22), .7), .86, .5)                               # Granit hatches in the flight deck.
    el = mat("lift", (.2, .205, .2), .8)
    for x in (52, -56): m.box((x, -30, H + .1), (20, 14, .18), el); m.line((x - 10, -23), (x + 10, -23), .6, H + .25, YELLOW())
    ix, iy = 2, -28                                                                                           # A big island.
    m.box((ix, iy, H), (58, 12, 10), li, .5, (.97, .9)); m.box((ix + 4, iy, H + 10), (44, 12.5, 6), g, .4, (.95, .92)); m.box((ix + 5, iy, H + 12.6), (43.6, 12.6, 1.3), GLASS()); m.box((ix + 7, iy, H + 16), (30, 10, 7), li, .4, (.85, .85)); m.box((ix + 10, iy, H + 19), (27, 10, 1.3), GLASS())
    for s in (-1, 1): m.box((ix + 8, iy + s * 4.9, H + 17.5), (9, .4, 5), DARK())
    m.tube((ix + 8, iy, H + 23), (ix + 8, iy, H + 32), 4.4, WHITE(), 4.1, 20); m.tube((ix + 8, iy, H + 32), (ix + 8, iy, H + 33), 4.1, g, 2, 20); m.mast((ix + 8, iy, H + 33), 9, .7, g, ((.5, 5),))          # The "cake stand".
    dish(m, (ix + 22, iy, H + 20), 5.5, 20, 1, .8); dish(m, (ix - 8, iy, H + 20), 5.5, -50, 1, .8); m.box((ix - 19, iy, H + 10), (13, 10, 11), g, .5, (.8, .8), -1); m.box((ix - 20, iy, H + 20.6), (9, 7, .8), BLACK())
    for x in (-15, 24): m.ball((ix + x, iy + 4, H + 17), 1.7, WHITE())
    for x, y in ((118, 20), (110, -22), (-140, 25), (-138, -26)): m.box((x, y * .75, H - 6), (15, 15, 3), g); ciws(m, x + 3, y, H - 3, False); ciws(m, x - 4, y, H - 3, False)
    for x, y in ((92, 25), (-122, 30), (-116, -32)): m.box((x, y * .8, H - 5), (12, 16, 3.4), g); m.tubes((x, y, H - 1.6), 3, 2, 3, 3, mat("rulid", (.3, .34, .35), .6), .8, .7)
    for x, y in ((-30, -23), (-26, -27), (30, -22)): m.box((x, y, H + .2), (4.4, 2.5, 1.6), mat("rutruck", (.16, .3, .18), .5))
    m.plate([(-153, 21.5), (-153, -18.8), (-147, -20.4), (-147, 22.4)], H + .12, H + .34, TEAM()); m.box((-153.2, 0, H - 8), (.5, 28, 5), TEAM()); m.box((ix - 7, iy, H + 16), (6, 8, .5), TEAM())
    return m.join()

def ticonderoga():
    m = Model("ticonderoga"); g, d, r, li = us(); H = 8
    m.hull([(86.5, .3), (78, 2.6), (62, 5.4), (40, 7.6), (15, 8.5), (-50, 8.5), (-86, 7.4)], g, d, H, .8, r, 4.5)
    m.box((69, 0, H + 2.6), (12, 5, .3), DARK()); gun(m, 56, H + 1.7, 5, li); m.tubes((42, 0, H + .9), 8, 8, 1.25, 1.25, li, .75, .7)
    m.box((14, 0, H), (38, 15.5, 8), g, .3, (.98, .96)); m.box((16, 0, H + 8), (27, 14, 7.5), li, .3, (.9, .93)); m.box((17, 0, H + 15.5), (17, 11.5, 3.6), g, .3, (.94, .9)); m.box((18, 0, H + 16.4), (17.2, 11.6, 1.3), GLASS())         # Tall and boxy.
    for s in (1, -1): m.box((22, s * 6.95, H + 9.2), (5, .3, 5), DARK())                                                             # SPY-1 panels.
    m.box((30.1, 0, H + 9), (.3, 6, 4.5), DARK()); m.mast((8, 0, H + 15), 21, .9, g, ((.35, 9), (.6, 7), (.8, 4))); m.ball((20, 2.4, H + 20.5), 1.3, WHITE()); m.ball((20, -2.4, H + 20.5), 1.3, WHITE())
    m.box((-4, 0, H), (14, 12, 12.5), g, .4, (.86, .84)); m.box((-4, 2.3, H + 12.5), (8, 3, 1.6), BLACK()); m.box((-4, -2.3, H + 12.5), (8, 3, 1.6), BLACK())
    m.box((-17, 0, H), (14, 10, 4), g, .2); boat(m, -14, 6.4, H + 1); boat(m, -14, -6.4, H + 1)
    m.box((-30, 0, H), (14, 12, 12), g, .4, (.86, .84)); m.box((-30, 2, H + 12), (8, 3, 1.6), BLACK()); m.box((-30, -2, H + 12), (8, 3, 1.6), BLACK()); m.mast((-22, 0, H + 4), 23, .9, g, ((.5, 8), (.75, 6))); dish(m, (-22, 0, H + 24), 4, 35, 1, .6)
    m.box((-43, 0, H), (15, 15, 9.5), li, .3, (.97, .95)); m.box((-41, 0, H + 9.5), (10, 10, 4.5), g, .3, (.9, .9)); m.box((-46.2, 0, H + 10), (.3, 6, 3.5), DARK()); ciws(m, -2, 8, H + 5); ciws(m, -2, -8, H + 5)
    helipad(m, -58, H + .1, 6.2); m.tubes((-71, 0, H + .1), 8, 8, 1.2, 1.2, li, .75, .7) if False else m.tubes((-70.5, 0, H + .1), 6, 8, 1.3, 1.3, li, .75, .7); gun(m, -79, H, 4.6, li, back=True)
    for s in (1, -1):
        for k in (0, 1.6): m.tube((-83 - k * .4, s * 1.5, H + 1), (-84.5 - k * .4, s * 6.6, H + 3.4 + k * .5), .6, li)                   # Harpoons on the stern.
    m.box((-86.2, 0, 3), (.5, 13, 4.5), TEAM()); m.box((-43, 0, H + 14), (6, 6, .4), TEAM()); m.box((14, 0, H + 19.1), (7, 8, .4), TEAM())
    return m.join()

def burke():
    m = Model("burke"); g, d, r, li = us(); H = 8
    m.hull([(77, .4), (70, 3.2), (56, 6.8), (36, 9.3), (12, 10.2), (-45, 10), (-77, 8.6)], g, d, H, .78, r, 4)
    m.box((62, 0, H + 2.3), (11, 5, .3), DARK()); gun(m, 48, H + 1.5, 5, li); m.tubes((35, 0, H + .8), 4, 8, 1.35, 1.35, li, .75, .7)
    m.rings([[(29, -5, H), (29, 5, H), (23, 10, H), (-1, 10, H), (-1, -10, H), (23, -10, H)], [(24, -3.6, H + 12), (24, 3.6, H + 12), (19.5, 7, H + 12), (2, 7, H + 12), (2, -7, H + 12), (19.5, -7, H + 12)]], li)           # The sloped, eight-sided bridge.
    for s in (1, -1): m.rings([[(27.2, s * 6.1, H + 4), (23.8, s * 9.0, H + 4), (21.8, s * 7.7, H + 9.5), (25, s * 5.0, H + 9.5)], [(27.6, s * 6.4, H + 4), (24.2, s * 9.3, H + 4), (22.2, s * 8.0, H + 9.5), (25.4, s * 5.3, H + 9.5)]], DARK()); m.rings([[(2, s * 9.5, H + 4), (7, s * 9.5, H + 4), (7, s * 8, H + 9.5), (2, s * 8, H + 9.5)], [(2, s * 9.8, H + 4), (7, s * 9.8, H + 4), (7, s * 8.3, H + 9.5), (2, s * 8.3, H + 9.5)]], DARK())
    m.box((15, 0, H + 12), (14, 12.5, 3.4), g, .3, (.92, .9)); m.box((16, 0, H + 12.9), (14.2, 12.6, 1.3), GLASS()); m.tube((6, 0, H + 12), (-4, 0, H + 34), 1.1, g, .5); m.box((2, 0, H + 20), (1.2, 11, 1), g); m.box((-.5, 0, H + 26), (1.1, 8, .9), g)
    m.ball((19, 3, H + 16.6), 1.3, WHITE()); m.ball((19, -3, H + 16.6), 1.3, WHITE()); ciws(m, 27, 0, H + 8)
    for x in (-10, -34): m.box((x, 0, H), (15, 13, 5), g, .3); m.box((x, 0, H + 5), (12, 9, 8.5), li, .4, (.78, .72), -1); m.box((x - 1, 0, H + 13.5), (6.5, 4.6, 1.6), BLACK())
    m.box((-22, 0, H), (10, 11, 4), g); boat(m, -22, -7.4, H + 1); boat(m, -20, 7.4, H + 1, 7)
    for s in (1, -1):
        for k in (0, 1.6): m.tube((-21 - k, s * 1.2, H + 4.4), (-21 - k, s * 5.6, H + 6.6), .6, WHITE())
    m.box((-46, 0, H), (9, 14, 6), g, .3, (.95, .9)); m.tubes((-46, 0, H + 6), 5, 8, 1.35, 1.35, li, .75, .6); ciws(m, -40, 0, H + 6)
    helipad(m, -64, H + .1, 7); m.box((-77.2, 0, 3), (.5, 15, 4.5), TEAM()); m.box((-34, 0, H + 5.1), (14, 3, .3), TEAM()) if False else None; m.box((9, 0, H + 15.4), (6, 9, .4), TEAM()); m.box((-27.5, 0, H + 4.1), (2.4, 10, .3), TEAM())
    return m.join()

def kirov():
    m = Model("kirov"); g, d, r, li = ru(); H = 11; hatch = mat("ruhatch2", (.40, .46, .47), .5, dirt=.05)
    m.hull([(126, .5), (115, 4), (95, 8.4), (65, 12), (30, 14), (-70, 14), (-108, 12.5), (-126, 10.5)], g, d, H, .74, r, 6)
    m.box((113, 0, H + 4.5), (14, 6, .3), DARK()); m.box((100, 0, H + 3.5), (9, 8, 2.4), g, .3, (.9, .9)); m.tube((100, 0, H + 5.8), (100, 0, H + 8.4), 1.5, li); m.box((101, 0, H + 8), (6, 3, 1.6), li, .2)
    for i in range(6):                                                                                                         # S-300F drums.
        for s in (1, -1): x = 89 - i * 5.6; m.tube((x, s * (3 + .12 * i), H + 2.4 - i * .25), (x, s * (3 + .12 * i), H + 3.5 - i * .25), 2.2, hatch); m.box((x + 1, s * (3 + .12 * i), H + 3.4 - i * .25), (1.6, 1.6, .5), DARK())
    for i in range(5):                                                                                                         # Twenty Granit tubes, tilted forward.
        for j in range(4): x = 53 - i * 5.4; y = (j - 1.5) * 4.5; m.box((x, y, H + .2), (4.5, 3.6, 1.6), hatch, .25, (.9, .92), -.3); m.box((x + 1.6, y, H + 1.75), (.5, 2.6, .25), DARK())
    m.box((12, 0, H), (34, 23, 8), g, .5, (.96, .9)); m.box((13, 0, H + 8), (26, 18, 7), li, .4, (.92, .9)); m.box((16, 0, H + 15), (17, 16, 4.5), g, .4, (.9, .9)); m.box((17, 0, H + 16.2), (17.2, 16.2, 1.4), GLASS())
    m.box((4, 0, H + 15), (15, 11, 21), li, .5, (.42, .42)); dish(m, (4, 0, H + 35), 7.5, 25, 1, .75); dish(m, (4.5, 0, H + 35), 5, 205, 1, .9); m.mast((4, 0, H + 35), 12, .6, g)         # The pyramid with the big radar.
    m.tube((22, 0, H + 19.5), (22, 0, H + 22), 3, g); m.ball((22, 0, H + 23), 3.2, WHITE())                                       # S-300F guidance.
    m.box((-16, 0, H), (24, 19, 7), g, .4); m.box((-14, 0, H + 7), (16, 12, 15), li, .5, (.72, .72)); m.box((-14, 0, H + 22), (10, 7, 1.2), BLACK())
    m.box((-40, 0, H), (24, 20, 8), g, .4, (.95, .9)); m.box((-38, 0, H + 8), (14, 12, 7), li, .4, (.85, .85)); dish(m, (-36, 0, H + 15), 6, -30, 1, .7); m.tube((-45, 0, H + 8), (-45, 0, H + 10), 3, g); m.ball((-45, 0, H + 11), 3.1, WHITE())
    for s in (1, -1):
        ciws(m, 34, s * 11, H + 1, False); ciws(m, 28, s * 12.5, H + 1, False); ciws(m, -52, s * 11, H + 8, False); ciws(m, -30, s * 11.5, H + 5, False); boat(m, -18, s * 11.5, H + 2, 11); m.ball((-4, s * 8, H + 14), 2, WHITE()); m.ball((-26, s * 7.5, H + 9), 1.8, WHITE())
    gun(m, -66, H + 2, 7.5, li, True, True); m.box((-62, 0, H), (22, 14, 2.2), g, .3)
    m.tubes((-84, 8.5, H), 4, 2, 3, 3, hatch, .8, .7); m.tubes((-84, -8.5, H), 4, 2, 3, 3, hatch, .8, .7)
    helipad(m, -104, H + .1, 8.6); m.box((-126.2, 0, 4.5), (.5, 18, 5), TEAM()); m.box((14, 0, H + 19.5), (6, 11, .4), TEAM()); m.box((-52, 0, H + 8.1), (3, 15, .35), TEAM())
    return m.join()

def sovremenny():
    m = Model("sovremenny"); g, d, r, li = ru(); H = 8
    m.hull([(78, .4), (70, 2.8), (55, 5.8), (35, 7.8), (12, 8.6), (-50, 8.6), (-78, 7.2)], g, d, H, .76, r, 4.5)
    m.box((68, 0, H + 3), (9, 4.5, .3), DARK()); gun(m, 53, H + 1.9, 6, li, True); m.box((40, 0, H + .8), (10, 10, 2.6), g, .3); m.box((40, 0, H + 3.4), (5, 3.6, 2), li, .3); m.tube((41, 0, H + 5), (44.5, 0, H + 6.4), .5, WHITE())       # Uragan launcher.
    m.box((20, 0, H), (28, 15, 7), g, .4, (.97, .93)); m.box((20, 0, H + 7), (22, 13.5, 6), li, .4, (.9, .9)); m.box((22, 0, H + 13), (13, 12, 3.8), g, .3, (.92, .9)); m.box((23, 0, H + 14), (13.2, 12.1, 1.3), GLASS())
    for s in (1, -1):                                                                                                            # The four fat Moskit tubes either side.
        for a, b in ((0, 0), (2.5, 0), (0, 2.4), (2.5, 2.4)): m.tube((18.5, s * (7.2 + a * .98), H + 2.4 + b), (33, s * (8.1 + a * .98), H + 4.4 + b), 1.25, mat("moskittube", (.24, .36, .30), .5)); m.tube((32.8, s * (8.1 + a * .98), H + 4.37 + b), (33.3, s * (8.1 + a * .98), H + 4.45 + b), 1.1, WHITE())
    m.ball((24, 0, H + 18.2), 2.4, WHITE()); m.mast((12, 0, H + 13), 20, 1.5, g, ((.4, 9), (.7, 6))); dish(m, (12, 0, H + 31), 5.5, 30, 1, .7); m.box((12, 0, H + 13), (6, 6, 10), g, .3, (.5, .5))
    m.box((-6, 0, H), (22, 12, 5), g, .3); m.box((-9, 0, H + 5), (12, 10.5, 9.5), li, .5, (.8, .8)); m.box((-9, 0, H + 14.5), (8, 7, 1.3), BLACK()); boat(m, 2, 7, H + 1.5, 8); boat(m, 2, -7, H + 1.5, 8)
    m.box((-24, 0, H), (15, 13, 7), DARK(), .4, (.96, .9)); m.mast((-17, 0, H + 7), 15, .9, g, ((.6, 5),)); helipad(m, -38, H + 3.6, 5.6); m.box((-38, 0, H), (17, 14, 3.6), g)
    for s in (1, -1): ciws(m, 33, s * 6.5, H + 1.6, False); ciws(m, -14, s * 7.2, H + 5, False); m.ball((6, s * 5.5, H + 14), 1.3, WHITE())
    m.box((-52, 0, H), (9, 10, 2.6), g, .3); m.box((-52, 0, H + 2.6), (5, 3.6, 2), li, .3); m.tube((-53, 0, H + 4.4), (-56.5, 0, H + 5.6), .5, WHITE()); gun(m, -65, H, 6, li, True, True)
    m.box((-78.2, 0, 3), (.5, 12.5, 4.5), TEAM()); m.box((16, 0, H + 13.1), (2.6, 11, .35), TEAM()); m.box((-24, 0, H + 7.1), (7, 8, .35), TEAM()); m.box((-74, 0, H + .1), (3, 11, .3), TEAM())
    return m.join()

def slava():
    m = Model("slava"); g, d, r, li = ru(); H = 9; tube = mat("bazalttube", (.30, .42, .36), .5)
    m.hull([(93, .4), (84, 3.0), (66, 6.6), (42, 9.4), (15, 10.4), (-60, 10.4), (-93, 8.8)], g, d, H, .76, r, 5)
    m.box((84, 0, H + 3.8), (10, 5, .3), DARK()); gun(m, 68, H + 2.4, 6.6, li, True)
    m.box((26, 0, H), (62, 10, 4), g, .3); m.box((20, 0, H + 4), (26, 13, 7), li, .4, (.95, .92)); m.box((22, 0, H + 11), (18, 14, 4), g, .3, (.92, .9)); m.box((23, 0, H + 12.1), (18.2, 14.1, 1.3), GLASS())
    for i in range(4):                                                                                                         # Sixteen Bazalt tubes in pairs along both sides of the bridge.
        for s in (1, -1):
            x = 50 - i * 13.5
            for k in (0, 2.9): a = (x - 13, s * (6.1 + k), H + 1.7); b = (x, s * (6.1 + k), H + 4.3); m.tube(a, b, 1.35, tube); m.tube(b, (x + .4, s * (6.1 + k), H + 4.38), 1.2, WHITE()); m.tube((x - 4, s * (6.1 + k), H + 3.5), (x - 4.8, s * (6.1 + k), H + 3.34), 1.5, li)
    m.box((14, 0, H + 11), (13, 10, 17), li, .5, (.42, .42)); dish(m, (14, 0, H + 27), 6.6, 25, 1, .75); m.mast((14, 0, H + 27), 11, .6, g, ((.5, 5),)); m.ball((28, 0, H + 17), 2.3, WHITE())
    m.box((-12, 0, H), (16, 15, 5), g, .3); m.mast((-9, 0, H + 5), 20, 1.4, g, ((.5, 7), (.75, 5))); dish(m, (-9, 0, H + 22), 5, -35, 1, .8)
    for s in (1, -1): m.box((-25, s * 4.1, H), (16, 5.6, 14), li, .4, (.72, .75), -1); m.box((-26, s * 4.1, H + 14), (9, 3.6, 1.2), BLACK()); boat(m, -12, s * 9, H + 1.5, 9)                # Two funnels side by side.
    for i in range(4):                                                                                                         # Eight S-300F drums.
        for s in (1, -1): m.tube((-41 - i * 5.4, s * 3.2, H), (-41 - i * 5.4, s * 3.2, H + 1.3), 2.35, mat("ruhatch2", (.40, .46, .47), .5, dirt=.05)); m.box((-40 - i * 5.4, s * 3.2, H + 1.2), (1.6, 1.6, .5), DARK())
    m.box((-68, 0, H), (12, 14, 6), g, .3); m.tube((-68, 0, H + 6), (-68, 0, H + 8), 2.8, g); m.ball((-68, 0, H + 9.4), 3.1, WHITE())                  # "Top Dome".
    for s in (1, -1): ciws(m, 56, s * 5.2, H + 2, False); ciws(m, -6, s * 6.2, H + 5, False); ciws(m, -72, s * 5.6, H + 6, False); m.ball((4, s * 5, H + 8), 1.6, WHITE())
    helipad(m, -83, H + .1, 6.2); m.box((-93.2, 0, 3.6), (.5, 15, 5), TEAM()); m.box((20, 0, H + 15), (5, 10, .4), TEAM()); m.box((-12, 0, H + 5.1), (5, 12, .35), TEAM())
    return m.join()

def stout(f, k):
    """Wider than life, so the decks can be read from above."""
    def b():
        o = f(); o.data.transform(Matrix.Diagonal((1, k, 1.08, 1))); return o
    return b

ALL = {"nimitz": (nimitz, 333, 500), "kuznetsov": (kuznetsov, 306, 468), "kirov": (stout(kirov, 1.22), 252, 406), "ticonderoga": (stout(ticonderoga, 1.22), 173, 328), "burke": (stout(burke, 1.22), 154, 297), "slava": (stout(slava, 1.22), 187, 342), "sovremenny": (stout(sovremenny, 1.22), 156, 297)}
