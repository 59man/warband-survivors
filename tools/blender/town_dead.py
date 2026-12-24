"""The Hollow Host's town: a necropolis in a dead valley, an avenue of ribs and obelisks up to a black crag, corpse-light in every window."""
from town_kit import *  # noqa: F403
from town_kit import TOWN, GROUND

CAMERA = ((0, -70, 35), 14, 30)
SUN = (3.6, (.80, .92, .88), .15)
SKY = (.44, .56, .56)
EXPOSURE = .35
KEEP = (0, 60)
WALL_Y = 82
TOWN.update(mound=(*KEEP, 19, 9), edge=WALL_Y + 4, soil=MUD, grass=TURF)


def obelisk(x, y, h=5.0):
    with Spot(x, y):
        box((0, 0, .3), (1.7, 1.7, .8), ROUGH, bev=.05)
        mesh([(q * a, r * a, z) for a, z in ((.55, .6), (.36, h)) for q, r in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(0, 0, h + .7)],
             [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)] + [(4 + i, 4 + (i + 1) % 4, 8) for i in range(4)], ASHLAR, smooth=False)


def crypt(w, d, h=2.6, lit=True):
    """A low vault with columns, a door of dark and a stone roof."""
    box((0, 0, .2), (w + 1, d + 1, .6), ROUGH, bev=.05)
    box((0, 0, h / 2 + .4), (w, d, h), ASHLAR, bev=0)
    for i in range(4):
        x = -w / 2 + .3 + i * (w - .6) / 3
        cyl((x, -d / 2 - .35, .4), (x, -d / 2 - .35, h + .4), .2, ASHLAR, .17, 10)
    top = gable(w, d + .7, h + .4, w * .22, SLATE, ASHLAR, .3, frame=False)
    box((0, -d / 2 - .02, 1.3), (w * .24, .1, 1.9), WINDOW if lit else DARK, bev=0)
    return top


def grave(x, y, k=1.0):
    if R.random() < .3:
        beam((x, y, 0), (x + R.uniform(-.1, .1), y, 1.2 * k), .12, BONE), beam((x - .35, y, .85 * k), (x + .35, y, .85 * k), .1, BONE)
    else:
        box((x, y, .45 * k), (.6 * k, .17, 1.0 * k), ROUGH, (R.uniform(-.16, .16), R.uniform(-.16, .16), R.uniform(-.2, .2)), .05)
    if R.random() < .5:
        blob((x, y - .8, -.05), .55, SOIL)


def land_and_roads():
    ground()
    road([(0, -34), (0, -10), (0, 14), (0, 32), (0, 48)], 6.5)
    road([(-56, 26), (-34, 20), (-12, 12), (0, 11), (12, 12), (34, 20), (58, 28)], 4.5)
    road([(0, 34), (-14, 39), (-30, 60), (-34, 82), (-30, 130), (-6, 200), (-20, 280)], 5)
    for y in (-13, 1, 21, 35):
        for s in (-1, 1):
            obelisk(s * 5.4, y)
    for y in (-6, 28):
        with Spot(0, y):
            rib(0, 0, 6.2, 4.6)
    for i in range(40):  # the crag
        a = R.uniform(0, 2 * pi)
        x, y = KEEP[0] + cos(a) * R.uniform(11, 19), KEEP[1] + sin(a) * R.uniform(9, 16)
        if abs(x) > 4 or y > KEEP[1]:
            blob((x, y, land(x, y) - .2), R.uniform(1.4, 3.6), ROUGH)
    for x, y, h in ((-54, 44, 11), (-44, 70, 12), (46, 68, 13), (60, 48, 12), (-62, 20, 10), (58, 8, 10), (-38, -4, 9), (40, -4, 9), (24, 74, 10), (-16, 40, 7)):
        tree(x, y, h, False)
    for i in range(60):
        y = R.uniform(110, 300)
        x = R.uniform(-1, 1) * (40 + y * .62)
        with Spot(x, y):
            for _ in range(2):
                beam((0, 0, -1), (R.uniform(-1.5, 1.5), 0, R.uniform(6, 11)), .35, WOOD)
            beam((0, 0, 4), (R.uniform(-3, 3), 0, 7), .2, WOOD)
    for i in range(16):
        s = 1 if i % 2 else -1
        grave(s * R.uniform(8, 13), -18 + i * 1.1)
    for s in (-1, 1):
        with Spot(s * 4.6, 12):
            torch(0, 0, 2.8)


def hovels(spots):
    for x, y, turn, w, c in spots:
        with Spot(x, y, turn):
            if c % 3 == 0:
                crypt(w * .7, 5, 2.6, c % 2 == 0)
            else:
                old = len(MADE)
                house(w, 5.6, 2 if c % 3 == 1 else 1, roof=SLATE if c % 2 else SHINGLE, chim=None, lit=.35, rise=5.2)
                for o in MADE[old:]:  # sunk to one side
                    o.matrix_basis = Matrix.Rotation(rad(3.5 if c % 2 else -3), 4, "Y") @ o.matrix_basis


def houses_1():
    hovels([(-17, 66, 10, 7, 1), (21, 64, -12, 7, 2), (-54, 58, 24, 8, 4), (50, 56, -24, 8, 1), (14, 34, -8, 6, 3), (-60, 36, 34, 7, 2)])


def houses_2():
    hovels([(34, 70, -10, 8, 1), (-38, 74, 14, 7, 5), (62, 36, -34, 7, 4), (-13.5, 30, 10, 6, 6), (-24, 74, 8, 7, 2), (60, 66, -20, 8, 3), (62, 20, -40, 7, 1)])


HOUSES = (houses_1, houses_2)
SQUARES = []  # centre, half its width and depth, for the scene check
JOINED = [("wall", "towers")]  # built into each other on purpose


def spire(w, h, spikes=True):
    """A black tower that narrows, crowned with bone."""
    r = w / 2
    n = 8
    ring_ = lambda q, z: [(q * cos(2 * pi * (i + .5) / n), q * sin(2 * pi * (i + .5) / n), z) for i in range(n)]
    v = ring_(r * 1.3, -1) + ring_(r * 1.25, 1) + ring_(r, 2.4) + ring_(r * .82, h) + ring_(r * 1.12, h + 1.2) + ring_(r * 1.12, h + 2)
    mesh(v, [(j * n + i, j * n + (i + 1) % n, j * n + n + (i + 1) % n, j * n + n + i) for j in range(5) for i in range(n)] + [tuple(range(5 * n, 6 * n))], ASHLAR, smooth=False)
    for i in range(4):
        z = 4 + i * (h - 5) / 3
        q = r * (1 - .18 * z / h)
        box(((-.3 if i % 2 else .35) * r, -q * .93, z), (.34, .14, 1.3), WINDOW if i % 3 != 1 else DARK, bev=0)
    if spikes:
        for i in range(n):
            a = 2 * pi * i / n
            horn((cos(a) * r * 1.05, sin(a) * r * 1.05, h + 1.9), (cos(a) * .5, sin(a) * .5, 1), 2.4 + (i % 2), .2)
    return h + 2


def keep(lv):
    h = (0, 12, 16, 21)[lv]
    top = spire(9, h)
    fire((0, 0, top + .1), 1.9, 260)
    arch(0, -5.6, 2.4, 2.8)
    skull((0, -5.4, 6.3), 1.0)
    if lv > 1:
        for s in (-1, 1):
            with Spot(s * 8.4, -3, z=0):
                spire(4.4, 6 + lv * 2.2)
            box((s * 5.2, -3.6, 2.2), (5, 1.4, 5), ASHLAR, bev=0)
            hang(s * 8.4, -5.5, 6.6, 1.1, 3)
    if lv > 2:
        for s in (-1, 1):
            with Spot(s * 6.6, 5.4, z=0):
                spire(4, 18)
        for i in range(3):
            rib(0, -8 - i * 2.2, 5.4 - i * .7, 3.4)
    for s in (-1, 1):
        firepot(s * 3, -7.4, 1.1)


def graveyard(lv):
    yard(20, 14, SOIL)
    for r in range(2 + lv):
        for i in range(8):
            if not (lv > 1 and r > 2 and i > 3):
                grave(-8.4 + i * 1.75 + R.uniform(-.2, .2), -5.4 + r * 2.1)
    with Spot(5.4, 3.8, -8, z=0):
        crypt(5, 5)
    if lv > 1:
        with Spot(-1.2, 4.6, 6, z=0):
            crypt(4.4, 4.2)
        rib(-6.5, -6.6, 3.4, 1.7)
    if lv > 2:
        with Spot(-6.6, 4.2, 10, z=0):
            top = crypt(5.4, 5, 3.4)
            skull((0, -2.9, 4.4), .7)
        for x in (1.6, 8.6):
            obelisk_here(x, -1.2, 4)
    fence([(-9.6, -6.6), (9.6, -6.6), (9.6, 2)], 1.4, 2)
    firepot(8, -4.8, .8)


def obelisk_here(x, y, h):
    with Spot(x, y, z=0):
        box((0, 0, h / 2), (.7, .7, h), ASHLAR, bev=.05)
        skull((0, -.3, h + .3), .4)


def ossuary_wall(w, h, y):
    """A wall stacked of skulls between two posts."""
    for r in range(int(h / .5)):
        for i in range(int(w / .5)):
            ball((-w / 2 + (i + .5 + (r % 2) * .4) * w / int(w / .5), y, .25 + r * .46), .25, BONE, 8, 6)


def barracks(lv):
    yard(17, 13, SOIL)
    with Spot(0, 3, z=0):
        crypt(10, 6, 3.2 + lv * .5)
        for s in (-1, 1):
            with Spot(s * 6.2, .4, z=0):
                spire(2.8, 4.6 + lv * 1.7, lv > 1)
    with Spot(-5.4, -3.6, z=0):
        ossuary_wall(4.5, 1.6 + .4 * lv, 0)
    for i in range(1 + lv):
        x = 1 + i * 1.9
        for s in (-1, 1):  # suits of the fallen on stands
            pass
        beam((x, -3.4, 0), (x, -3.4, 1.6), .09), beam((x - .45, -3.4, 1.25), (x + .45, -3.4, 1.25), .08)
        cyl((x, -3.4, .7), (x, -3.4, 1.35), .24, IRON, .3, 10)
        skull((x, -3.45, 1.7), .19)
    if lv > 2:
        hang(-3.2, -.55, 4.4, 1.1, 2.6), hang(3.2, -.55, 4.4, 1.1, 2.6)
    spears(7, -2.4, 2)
    torch(-1.6, -1.8)


def range_(lv):
    yard(16, 11, TURF)
    with Spot(-4.6, 2.8, 4, z=0):
        crypt(6, 4.4, 2.4)
    for i in range(4):  # hung bodies of straw as marks
        x = 1.4 + i * 2
        beam((x, 3.2, 0), (x, 3.2, 2.9), .13), beam((x, 3.2, 2.8), (x + .9, 3.2, 2.8), .11)
        cyl((x + .8, 3.2, 2.8), (x + .8, 3.2, 2.2), .03, ROPE, n=5)
        cyl((x + .8, 3.2, 1.2), (x + .8, 3.2, 2.1), .2, CANVAS, .28, 8)
        skull((x + .8, 3.15, 2.25), .17)
        for k in range(3):
            q = V((x + .8 + R.uniform(-.2, .2), 3, 1.3 + k * .3))
            cyl(q, q + V((R.uniform(-.1, .1), -.8, .14)), .025, BONE, n=5)
    fence([(-7.6, -4.6), (7.4, -4.6)])
    spears(-3, -1.8)
    firepot(5.6, -2.6, .8)


def stable(lv):
    yard(17, 12, SOIL)
    with Spot(-2, 3, z=0):
        shed(11, 5, 4, SHINGLE)
        for i in range(4):
            skull((-5.4 + i * 3.6, -2.75, 2.9), .3)
    for i in range(1 + lv):  # horses of bone in their stand
        with Spot(-6 + i * 3.8, -2.4, 78 + i * 8, z=0):
            for x in (-.7, .7):
                for s in (-1, 1):
                    cyl((x, s * .22, 0), (x * .9, s * .2, 1.25), .06, BONE, .08, 6)
            cyl((-.85, 0, 1.4), (.85, 0, 1.45), .09, BONE, n=8)
            for k in range(5):
                ring((-.55 + k * .26, 0, 1.2), .28, .035, BONE, (0, pi / 2, 0), (1, .8, 1), 12, 5)
            cyl((.85, 0, 1.45), (1.35, 0, 2.1), .11, BONE, .08, 8)
            cyl((1.3, 0, 2.15), (1.85, 0, 1.9), .14, BONE, .07, 8)
    if lv > 1:
        with Spot(6.2, 2.6, -8, z=0):
            crypt(4.8, 5.4, 3.4)
    fence([(-8, -5), (4, -5), (4, 0)], 1.3)
    firepot(6.4, -3.6, .8)


def sanctum(lv):
    yard(16, 14, PAVE)
    r = 4 if lv == 1 else 5
    cyl((0, 2, 0), (0, 2, .8), r + 1.4, ROUGH, n=24)
    cyl((0, 2, .8), (0, 2, 4.4), r, ASHLAR, n=24)
    for i in range(12):
        a = pi + i * pi / 11
        x, y = cos(a) * (r + .8), 2 + sin(a) * (r + .8)
        cyl((x, y, .8), (x, y, 4.6), .28, ASHLAR, .24, 10)
    cyl((0, 2, 4.5), (0, 2, 5.1), r + 1.3, ASHLAR, n=24)
    for k in range(6):  # the dome
        a, b = k * pi / 12, (k + 1) * pi / 12
        cyl((0, 2, 5.1 + sin(a) * r * .95), (0, 2, 5.1 + sin(b) * r * .95), r * cos(a), SLATE, max(.05, r * cos(b)), 24)
    box((0, 2 - r - .02, 2.3), (1.7, .2, 3), WINDOW, bev=0)
    skull((0, 2 - r - .9, 5.7), .6)
    pts = r * .95 + 5.1
    horn((0, 2, pts - .2), (.25, 0, 1), 3, .25), horn((0, 2, pts - .2), (-.25, 0, 1), 3, .25)
    if lv > 1:
        for s in (-1, 1):
            with Spot(s * 7, 3, z=0):
                spire(2.6, 9)
            fire((s * 7, 3, 11.1), 1.0, 150)
        for i in range(5):  # a ring of standing stones before it
            a = pi + (i + .5) * pi / 5
            box((cos(a) * 4.4, -3.2 + sin(a) * 1.8, .9), (.7, .4, 2.2), ROUGH, (0, 0, a), .06)
    firepot(-2.6, -4.6), firepot(2.6, -4.6)


def workshop(lv):
    yard(17, 12, SOIL)
    with Spot(-3.4, 3, z=0):
        shed(9.6, 5.6, 3, SHINGLE)
    with Spot(-3, -2.8, 12, z=0):  # a ram with a skull for its head
        for x in (-1, 1):
            for y in (-1.6, 1.6):
                beam((x * 1.1, y, 0), (x * .15, y, 2.7), .18, BEAM), wheel((x * 1.25, y, .5), .5)
        beam((0, -1.9, 2.7), (0, 1.9, 2.7), .2)
        cyl((0, -2.6, 1.3), (0, 2.2, 1.3), .26, WOOD, n=10)
        skull((0, -2.9, 1.3), .5)
    for i in range(7):
        a = R.uniform(0, pi)
        q = V((-7 + R.uniform(-1, 1), -3.6 + R.uniform(-1, 1), .15 + i * .1))
        cyl(q - V((cos(a), sin(a), 0)) * .9, q + V((cos(a), sin(a), 0)) * .9, .1, BONE, n=7)
    if lv > 1:
        with Spot(5.4, .6, -24, z=0):  # a thrower of bone
            for s in (-1, 1):
                beam((s * 1.1, -2.6, .7), (s * 1.1, 2.6, .7), .28)
                beam((s * 1.1, -1.2, .7), (s * 1.1, 0, 3.4), .22), beam((s * 1.1, 1.4, .7), (s * 1.1, 0, 3.4), .22)
                for y in (-1.9, 1.9):
                    wheel((s * 1.4, y, .6), .6)
                horn((s * 1.1, 0, 3.4), (s, 0, .4), 1.4, .16)
            beam((-1.2, 0, 3.4), (1.2, 0, 3.4), .26)
            cyl((0, 2.2, .9), (0, -1.4, 5.6), .2, BONE, .12, 8)
            skull((0, -1.5, 5.8), .45)
        with Spot(5, 5, z=0):
            crypt(4.4, 3.6, 2.6)
    firepot(1.6, -3.8, .8)


def market(lv):
    yard(17, 12, PAVE)
    with Spot(0, -.6, z=0):  # a dry fountain, corpse-light in the bowl
        cyl((0, 0, 0), (0, 0, .7), 2.1, ROUGH, n=16), cyl((0, 0, .66), (0, 0, .74), 1.8, COALS, n=16)
        cyl((0, 0, .5), (0, 0, 2.3), .3, ASHLAR, .22, 10)
        skull((0, 0, 2.7), .55)
        fire((0, -1.1, .75), .8, 120)
    for x, y, t, g in [(-6, -1, 24, 2), (6, -1, -24, 1)] + ([(-4, -4.6, 8, 1), (4, -4.6, -8, 2), (-7.4, 3.4, 40, 1)] if lv > 1 else []):
        with Spot(x, y, t, z=0):
            stall(CLOTH, g)
            keg(1.9, .3, .8, .3)
    with Spot(0, 4.4, z=0):
        crypt(6 if lv == 1 else 9, 4.6, 2.6 if lv == 1 else 3.6)


def smithy(lv):
    yard(13, 11, SOIL)
    with Spot(-.6, 2.4, z=0):
        for s in (-1, 1):
            box((s * 4, 0, 1.6), (.9, 5.4, 3.2), ASHLAR, bev=0)
        box((0, 2.4, 1.6), (8.6, .7, 3.2), ASHLAR, bev=0)
        gable(9, 5.8, 3.2, 3.4, SLATE, ASHLAR, frame=False)
        box((1.6, 1.2, .6), (2.4, 1.6, 1.2), ROUGH, bev=.05), box((1.6, 1.2, 1.25), (1.9, 1.2, .16), COALS, bev=0)
        lamp((1.4, -.6, 1.9), 2000, GLOW, .4)
        chimney(1.8, 1.4, 1.2, 8 if lv == 1 else 10, 1.5, ASHLAR, 1.7)
        skull((0, -3.1, 4.6), .55)
    cyl((-2, -2.6, 0), (-2, -2.6, .7), .36, ROUGH, .32, 10), box((-2, -2.6, .9), (.9, .3, .32), IRON, bev=.04)
    spears(3.4, -2.4, 1.8)
    if lv > 1:
        with Spot(5.6, 2.8, z=0):
            spire(3, 7)
        firepot(-5, -2.4)
        ossuary = Spot(.6, -4.4, z=0)
        with ossuary:
            ossuary_wall(3.4, 1.2, 0)


GATE_X = -33


def wall(lv):
    h, m = (0, 5, 8)[lv], (None, ROUGH, ASHLAR)[lv]
    for a, b in ((-98, GATE_X - 5), (GATE_X + 5, 104)):
        wall_run(a, b, WALL_Y, h, m, walk=lv > 1)
        for i in range(int((b - a) / 6)):
            x = a + 3 + i * 6
            if lv > 1:
                horn((x, WALL_Y - 1.2, land(x, WALL_Y) + h - .6), (0, -.8, .5), 2.2, .17)
            else:
                cyl((x, WALL_Y, land(x, WALL_Y) + h), (x + .4, WALL_Y, land(x, WALL_Y) + h + 2.4), .14, BONE, .01, 6)
    with Spot(GATE_X, WALL_Y):
        for s in (-1, 1):
            with Spot(s * 4.6, 0, z=0):
                spire(3.6, h + 1.5, lv > 1)
        box((0, 0, h - .6), (6, 2.6, 2.6), m, bev=0)
        arch(0, -1.6, 3.4, 2.6)
        skull((0, -1.6, h + .6), .9)
        for s in (-1, 1):
            torch(s * 2.7, -2.6, 2.6)


def towers(lv):
    for x in ((-18, 38) if lv == 1 else (-56, -17, 33, 58)):
        with Spot(x, WALL_Y - .5):
            t = spire(6, 11 if lv == 1 else 14)
            fire((0, 0, t + .1), 1.3, 150)


BUILDINGS = {
    "wall": (0, 0, 0, None, 2, wall),
    "towers": (0, 0, 0, None, 2, towers),
    "keep": (KEEP[0], KEEP[1], 0, (13, 12, 17), 3, keep),
    "sanctum": (30, 48, -8, (14, 13, 10), 2, sanctum),
    "smithy": (-37, 46, 12, (12, 10, 7), 2, smithy),
    "stable": (44, 30, -14, (16, 11, 6), 2, stable),
    "workshop": (-45, 25, 16, (16, 11, 7), 2, workshop),
    "market": (18, 17, -6, (15, 11, 6), 2, market),
    "barracks": (-20, 17, 8, (16, 12, 8), 3, barracks),
    "range": (25, -8, -6, (15, 10, 5), 1, range_),
    "graveyard": (-22, -8, 5, (19, 13, 6), 3, graveyard),
}
FOLK = [{"pic": "shroud", "pace": .7}, {"pic": "bones", "pace": 1.0}, {"pic": "gravedigger", "pace": .8}, {"pic": "bones", "pace": .9}, {"pic": "rat", "pace": 2.4}]
WALKS = [
    {"after": "barracks", "at": [(0, -22), (0, -4), (0, 14), (0, 30), (0, 44)]},
    {"after": "barracks", "at": [(-34, 19), (-12, 10), (0, 9), (10, 10), (34, 20)]},
    {"after": "smithy", "at": [(-2, 34), (-14, 39), (-29, 58), (-33, 78)]},
]
