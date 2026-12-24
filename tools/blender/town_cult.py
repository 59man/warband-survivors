"""The Sallow Covenant's town: rings of red brick round a great pyre, iron, ash and chimneys, a temple with fire for a crown."""
from town_kit import *  # noqa: F403
from town_kit import TOWN, GROUND

CAMERA = ((0, -70, 35), 14, 30)
SUN = (5.0, (1, .74, .50), .1)
SKY = (.62, .52, .46)
EXPOSURE = .2
TEMPLE = (0, 58)
WALL_Y = 82
TOWN.update(mound=(34, 58, 15, 5), edge=WALL_Y + 4, soil=MUD, grass=TURF)


def land_and_roads():
    ground()
    ring_road = [(cos(a * pi / 10) * 25, 17 + sin(a * pi / 10) * 17) for a in range(21)]
    road(ring_road, 5)
    road([(0, -34), (-1, -14), (0, 1)], 6.5)
    road([(0, 33), (0, 42), (0, 48)], 6.5)
    road([(24, 18), (42, 14), (60, 20)], 4.5)
    road([(-24, 18), (-36, 40), (-20, 62), (-19, 82), (-24, 130), (-4, 200), (-14, 280)], 5)
    with Spot(0, 17):
        GROUND.add(yard(38, 24, ASH, .3))
    for i in range(24):  # posts with bowls of fire round the ring
        a = i * pi / 12
        x, y = cos(a) * 20.5, 17 + sin(a) * 13.4
        with Spot(x, y):
            if i % 4 == 0:
                firepot(0, 0, 1.1)
            else:
                cyl((0, 0, 0), (0, 0, 1.4), .1, IRON, .07, 6), ball((0, 0, 1.45), .13, IRON, 8, 6)
    for x, y, h in ((-60, 46, 10), (-50, 72, 11), (58, 70, 11), (64, 50, 10), (-58, 6, 9), (56, 4, 9), (38, -12, 8), (-38, -14, 8)):
        tree(x, y, h, False)
    for i in range(70):
        y = R.uniform(115, 320)
        x = R.uniform(-1, 1) * (40 + y * .62)
        if i % 3:
            with Spot(x, y):
                cyl((0, 0, -1), (0, 0, R.uniform(4, 8)), .4, WOOD, .12, 6)  # burnt woods
        else:
            tree_far(x, y, R.uniform(7, 11))
    for x, y in ((-40, 150), (52, 190), (8, 240)):
        smoke((x, y, land(x, y) + 2), 5)


def tenement(w, d, floors, c=0):
    """A narrow tall house of brick with iron ties and a crooked iron pipe."""
    h = 2.9
    box((0, 0, floors * h / 2), (w, d, floors * h), ASHLAR, bev=0)
    for f in range(floors):
        for i, (fc, lw) in enumerate(faces(w, d, f * h)):
            n = max(1, round(lw / 2.2))
            for k in range(n):
                if i == 0 and f == 0 and k == c % n:
                    fc.door((k + .5) * lw / n, 1.1, 2)
                else:
                    fc.box((k + .5) * lw / n, .03, h * .55, (.7, .1, 1.3), WINDOW if R.random() < .5 else DARK)
                    fc.box((k + .5) * lw / n, .1, h * .55 + .75, (1, .22, .2), ROUGH)
            fc.box(lw / 2, .06, h - .08, (lw, .14, .16), ROUGH)
    top = gable(w, d, floors * h, d * .75, SLATE if c % 2 else SHINGLE, ASHLAR, .3, frame=False)
    chimney(w * .3 * (1 if c % 2 else -1), d * .1, floors * h, top + 1.6, .8, ASHLAR)


def rows(spots):
    for x, y, t, w, f, c in spots:
        with Spot(x, y, t):
            tenement(w, 6, f, c)


def houses_1():
    rows([(-13, 66, 4, 6, 3, 0), (15, 68, -4, 6, 2, 1), (-50, 56, 24, 7, 2, 2), (52, 42, -26, 7, 3, 1), (-56, 26, 34, 7, 2, 3), (56, 28, -34, 6, 2, 0)])


def houses_2():
    rows([(-30, 70, 10, 6, 3, 1), (49, 66, -14, 7, 2, 2), (-60, 40, 32, 6, 3, 0), (62, 58, -24, 7, 3, 3), (-40, 68, 14, 6, 2, 1), (22, 70, -6, 6, 3, 2), (60, 14, -40, 6, 2, 1)])


HOUSES = (houses_1, houses_2)
SQUARES = [((0, 17), 19, 12)]  # centre, half its width and depth, for the scene check
JOINED = [("wall", "towers")]  # built into each other on purpose


def keep(lv):
    h = (0, 11, 15, 19)[lv]
    with Spot(0, 1, z=0):
        t = tower(9, h, ASHLAR, 4, lit=.6)
        for q in (-1, 1):
            for r in (-1, 1):
                cyl((q * 4.9, r * 4.9, h), (q * 4.9, r * 4.9, h + 3.4), .3, IRON, .02, 8)
    if lv > 1:
        for s in (-1, 1):
            with Spot(s * 8.2, -2.4, z=0):
                tower(4.2, 7 + lv * 1.7, ASHLAR, 2, lit=.7)
                fire((0, 0, 8 + lv * 1.7), 1.2, 150)
            box((s * 4.8, -3.6, 2.4), (4, 1.4, 5), ASHLAR, bev=0)
        for i in range(4):  # chains down its face
            chain_((-3 + i * 2, -4.6, h - 1), (-3.6 + i * 2.4, -5.4, 4))
    if lv > 2:
        with Spot(0, 2, z=h):
            tower(5, 6, ASHLAR, 2, lit=1)
            fire((0, 0, 7), 2.4, 300)
        for s in (-1, 1):
            hang(s * 2.4, -4.4, 13, 1.3, 5)
    arch(0, -5, 2.4, 2.8)
    pole((3.6, 0, t), 3.4, 2.6)
    for s in (-1, 1):
        torch(s * 2.4, -6.4, 2.6)


def chain_(a, b):
    tube([V(a).lerp(V(b), i / 6) - V((0, 0, .5 * sin(pi * i / 6))) for i in range(7)], .06, IRON, False)


def pyre(x, y, h, burning=True):
    """A stack of wood round a stake."""
    with Spot(x, y, z=0):
        for k in range(int(h / .4)):
            q = 1.5 * h / 3 * (1 - k * .4 / h * .45)
            for i in range(4):
                o = -q + (i + .5) * q / 2
                a, b = ((o, -q, .2 + k * .4), (o, q, .2 + k * .4)) if k % 2 else ((-q, o, .2 + k * .4), (q, o, .2 + k * .4))
                cyl(a, b, .19, WOOD, n=7)
        cyl((0, 0, 0), (0, 0, h + 2.2), .16, BEAM, .1, 8)
        if burning:
            box((0, 0, h * .5), (h * .5, h * .5, h * .9), COALS, bev=0)
            fire((0, -.2, h * .55), h * 1.0, 330 * h / 3), fire((-h * .3, 0, h * .3), h * .6, 60), fire((h * .3, 0, h * .3), h * .65, 60)
            smoke((0, 0, h + 1.5), 2.2)


def pyre_yard(lv):
    cyl((0, 0, -.2), (0, 0, .5), 7.6, ROUGH, 7.2, 28), cyl((0, 0, .5), (0, 0, .56), 6.6, ASH, n=28)
    with Spot(0, 0, z=.5):
        pyre(0, 0, 2.4 + lv * .9)
        for i in range(2 + lv * 2):
            a = 2 * pi * i / (2 + lv * 2) + .5
            if lv > 1:
                pyre(cos(a) * 5.1, sin(a) * 4.7, 1.0, i % 2 == 0)
            else:
                cyl((cos(a) * 5, sin(a) * 4.6, 0), (cos(a) * 5, sin(a) * 4.6, 2.6), .12, IRON, .08, 7)
    if lv > 2:
        for i in range(6):  # iron ribs that close over the fire
            a = 2 * pi * i / 6
            tube([(cos(a) * r, sin(a) * r, z) for r, z in ((7, 0), (7.1, 3), (6.4, 6), (4.8, 8.4), (2.6, 9.8), (1.2, 10.2))], .16, IRON, False)
        ring((0, 0, 10.2), 1.2, .16, IRON, (0, 0, 0))
    for s in (-1, 1):
        beam((s * 8.6, -1.5, 0), (s * 8.6, -1.5, 3.6), .18), beam((s * 8.6, -1.5, 3.5), (s * 7.2, -1.5, 3.5), .14)
        cage(s * 7.3, -1.5, 1.6)


def cage(x, y, z):
    for i in range(8):
        a = i * pi / 4
        cyl((x + cos(a) * .42, y + sin(a) * .42, z), (x + cos(a) * .42, y + sin(a) * .42, z + 1.3), .03, IRON, n=5)
    for q in (0, 1.3):
        cyl((x, y, z + q - .04), (x, y, z + q + .04), .46, IRON, n=12)
    cyl((x, y, z + 1.3), (x, y, z + 1.95), .03, IRON, n=5)


def penitent_hall(lv):
    yard(16, 13, SOIL)
    with Spot(0, 3, z=0):
        box((0, 0, 2.2), (12, 6, 4.4), ASHLAR, bev=0)
        for i, (fc, lw) in enumerate(faces(12, 6)):
            for k in range(round(lw / 2.4)):
                fc.box((k + .5) * lw / round(lw / 2.4), .03, 2.6, (.6, .1, 2.2), WINDOW)
                fc.box(k * lw / round(lw / 2.4) + .2, .3, 1.8, (.6, .7, 3.6), ROUGH)
        gable(12, 6, 4.4, 4.6, SLATE, ASHLAR, frame=False)
        chimney(-4.6, .6, 4.4, 10.4, 1, ASHLAR), chimney(4.6, .6, 4.4, 10.4, 1, ASHLAR)
    for i in range(5):  # flogging posts
        x = -5.6 + i * 2.4
        beam((x, -3.2, 0), (x, -3.2, 2.5), .16)
        ring((x, -3.32, 2.1), .13, .03, IRON)
        cyl((x + .5, -3.0, 0), (x + .5, -3.0, .3), .3, ROUGH, n=8)
    fence([(-7.6, -5.4), (7.6, -5.4)], 1.4)
    firepot(6.4, -2.6), torch(-7, -1.2)


def temple(lv):
    h = 6 if lv == 1 else 8
    for i in range(3):
        box((0, 1 - i * .1, .2 + i * .35), (16 - i * 1.4, 15 - i * 1.4, .5), ROUGH, bev=.04)
    with Spot(0, 2, 90, z=1):
        box((0, 0, h / 2), (12, 8, h), ASHLAR, bev=0)
        gable(12, 8, h, 7, SLATE, ASHLAR, frame=False)
        for i in range(4):
            box((-5 + i * 3.2, -4.4, h * .45), (.9, 1.5, h * .9), ASHLAR, bev=.05), box((-5 + i * 3.2, 4.4, h * .45), (.9, 1.5, h * .9), ASHLAR, bev=.05)
    f = -4.2
    arch(0, f - .3, 2.2, 4)
    for s in (-1, 1):
        box((s * 2.7, f + .1, h * .62), (.9, .16, 3.4), WINDOW, bev=0)
    cyl((0, f + .15, h + 2.6), (0, f - .1, h + 2.6), 1.15, WINDOW, n=24)
    for a in range(4):
        beam((-cos(a * pi / 4) * 1.2, f - .14, h + 2.6 - sin(a * pi / 4) * 1.2), (cos(a * pi / 4) * 1.2, f - .14, h + 2.6 + sin(a * pi / 4) * 1.2), .1, IRON)
    for s in (-1, 1):
        with Spot(s * 6, -2.6, z=0):
            t = 9 if lv == 1 else 14
            tower(3.6, t, ASHLAR, 3, lit=.8)
            if lv == 1:
                fire((0, 0, t + .7), 1.1, 160)
            else:
                for q in range(6):  # a crown of iron with fire in it
                    a = q * pi / 3
                    cyl((cos(a) * 1.7, sin(a) * 1.7, t + .5), (cos(a) * 2.2, sin(a) * 2.2, t + 3.4), .13, IRON, .02, 6)
                fire((0, 0, t + .8), 2.0, 260)
    if lv > 1:
        with Spot(0, 6, z=0):
            tower(4.6, 21, ASHLAR, 5, lit=1)
            for q in range(8):
                a = q * pi / 4
                cyl((cos(a) * 2.2, sin(a) * 2.2, 21.5), (cos(a) * 2.9, sin(a) * 2.9, 25.6), .16, IRON, .02, 6)
            fire((0, 0, 21.8), 2.8, 380)
        for s in (-1, 1):
            hang(s * 6, -4.7, 11.6, 1.3, 5)
    firepot(-2.6, -7.2, 1.2), firepot(2.6, -7.2, 1.2)


def martyr_works(lv):
    yard(17, 12, SOIL)
    with Spot(-2.6, 3, z=0):
        shed(10.6, 5.6, 3, SHINGLE)
        box((3, 1, .7), (2.4, 1.8, 1.4), ROUGH, bev=.05), box((3, 1, 1.45), (1.9, 1.3, .14), COALS, bev=0)
        lamp((2.8, -.8, 2), 1600, GLOW, .4)
        chimney(3.4, 1.6, 1.4, 9, 1.4, ASHLAR, 1.7)
    with Spot(-4, -2.8, 24, z=0):  # a cart that carries a pyre
        cart()
        for k in range(4):
            for i in range(3):
                a, b = ((-.5 + i * .5, -.9, 1.1 + k * .3), (-.5 + i * .5, .9, 1.1 + k * .3)) if k % 2 else ((-.7, -.6 + i * .6, 1.1 + k * .3), (.7, -.6 + i * .6, 1.1 + k * .3))
                cyl(a, b, .13, WOOD, n=6)
        cyl((0, 0, 1), (0, 0, 4.2), .1, IRON, .06, 7)
        fire((0, 0, 2.3), .9, 110)
    with Spot(4.6, -1.6, -20, z=0):  # a great wheel with spikes
        wheel((0, 0, 1.9), 1.8, IRON)
        for i in range(10):
            a = i * pi / 5
            p = V((0, cos(a) * 1.85, 1.9 + sin(a) * 1.85))
            cyl(p, p + V((0, cos(a), sin(a))) * .6, .09, IRON, .01, 6)
        beam((-.6, 0, 0), (-.3, 0, 2), .2), beam((.6, 0, 0), (.3, 0, 2), .2)
    for i in range(6):
        keg(5.6 + (i % 3) * .75, 3.4 + (i // 3) * .8)
    chest(2.4, -4.2, .8, .3), chest(3.3, -4.4, .6, .7)
    torch(-7.4, -3.4)


def market(lv):
    yard(16, 12, PAVE)
    with Spot(0, -.8, z=0):  # an iron saint in a bowl of candles
        cyl((0, 0, 0), (0, 0, .7), 1.6, ROUGH, 1.4, 12)
        cyl((0, 0, .7), (0, 0, 2.6), .42, IRON, .26, 8), ball((0, 0, 2.9), .28, IRON, 10, 8)
        beam((-.9, 0, 2.2), (.9, 0, 2.2), .14, IRON)
        for i in range(9):
            a = i * 2 * pi / 9
            cyl((cos(a) * 1.15, sin(a) * 1.15, .7), (cos(a) * 1.15, sin(a) * 1.15, 1.0), .07, PAPER, n=6)
        fire((-.7, -1, 1), .4, 60), fire((.7, -1, 1), .4, 60)
    for x, y, t, m, g in [(-5.6, -1, 24, RED, 2), (5.6, -1, -24, LEATHER, 1)] + ([(-3.6, -4.6, 8, LEATHER, 0), (3.8, -4.6, -8, RED, 2), (7.4, 3, -44, RED, 0)] if lv > 1 else []):
        with Spot(x, y, t, z=0):
            stall(m, g), keg(1.9, .3, .8, .3)
    with Spot(-1, 4.2, z=0):
        tenement(6 if lv == 1 else 9, 4.6, 1 if lv == 1 else 2, 1)


def farm(lv):
    yard(19, 13, SOIL)
    with Spot(-5, 2.8, 5, z=0):
        house(7.6, 5.2, 1, 3, 3.8, wall=ASHLAR, roof=THATCH, door=2, lit=.3, frame=False, chim=.5)
    for i in range(5 + lv):  # sparse grain and ash
        for k in range(12):
            if R.random() < .68 + lv * .08:
                x, y = .2 + k * .78, -5.4 + i * .95
                cyl((x, y, .05), (x + R.uniform(-.1, .1), y, .7 + R.uniform(-.15, .15)), .16, CROP, .24, 6)
    fence([(-9, -6), (9.4, -6), (9.4, 4)])
    beam((4, 1.6, 0), (4, 1.6, 2.2), .1), beam((3.2, 1.6, 1.7), (4.8, 1.6, 1.7), .08), cyl((4, 1.6, .9), (4, 1.6, 1.8), .3, CANVAS, .2, 8)
    hay(-7.6, -2.8, 1, 1.4)
    if lv > 1:
        with Spot(7, 4, z=0):  # a round silo
            cyl((0, 0, 0), (0, 0, 5.4), 1.7, ASHLAR, 1.6, 14), cyl((0, 0, 5.4), (0, 0, 7.6), 1.9, SLATE, .05, 14)
    if lv > 2:
        with Spot(2.4, 5, z=0):
            house(5, 4, 2, wall=ASHLAR, roof=SHINGLE, frame=False, chim=.4)
    torch(-1.4, -.6)


def smithy(lv):
    yard(13, 11, SOIL)
    with Spot(-.8, 2.4, z=0):
        for s in (-1, 1):
            box((s * 4, 0, 1.7), (.9, 5.4, 3.4), ASHLAR, bev=0)
        box((0, 2.4, 1.7), (8.6, .7, 3.4), ASHLAR, bev=0)
        gable(9, 5.8, 3.4, 3, SLATE, ASHLAR, frame=False)
        box((0, 1.2, .7), (3.4, 1.8, 1.4), ROUGH, bev=.05), box((0, 1.2, 1.45), (2.8, 1.4, .16), COALS, bev=0)
        lamp((0, -.8, 2.1), 2600, GLOW, .4)
        for i in range(1 + lv):
            chimney(-2.4 + i * 2.4, 1.6, 1.4, 8.6 + (i % 2) * 1.4 + lv, 1.3, ASHLAR, 1.5)
    cyl((-2, -2.6, 0), (-2, -2.6, .7), .36, WOOD, .32, 10), box((-2, -2.6, .9), (.9, .3, .32), IRON, bev=.04)
    spears(3.4, -2.4, 1.8)
    if lv > 1:
        with Spot(5.8, 2.8, z=0):
            tower(3.4, 7.5, ASHLAR, 2, lit=1)
            fire((0, 0, 8.2), 1, 120)
        firepot(-5, -2.8)
    for i in range(3):
        cage(-4.6 + i * 1.2, -4.4, .1)


GATE_X = -19


def wall(lv):
    h = (0, 5.5, 8.5)[lv]
    for a, b in ((-98, GATE_X - 5), (GATE_X + 5, 104)):
        wall_run(a, b, WALL_Y, h, ROUGH if lv == 1 else ASHLAR, walk=lv > 1)
        for i in range(int((b - a) / 5)):
            x = a + 2.5 + i * 5
            z = land(x, WALL_Y) + h
            cyl((x, WALL_Y + 1, z), (x, WALL_Y + 1, z + 2.6), .1, IRON, .01, 6)
    with Spot(GATE_X, WALL_Y):
        for s in (-1, 1):
            with Spot(s * 4.6, 0, z=0):
                t = tower(4.2, h + 2.4, ASHLAR, 2, lit=.8)
                fire((0, 0, t + .1), 1.1, 150)
        box((0, 0, h - .2), (6, 3, 3), ASHLAR, bev=0)
        arch(0, -1.8, 3.6, 2.8)
        if lv > 1:
            for s in (-1, 1):
                hang(s * 4.6, -2.4, 8.6, 1.2, 3.4)


def towers(lv):
    for x in ((-44, 38) if lv == 1 else (-60, -42, 20, 52)):
        with Spot(x, WALL_Y - .5):
            t = tower(6, 11.5 if lv == 1 else 14.5, ASHLAR, 3, lit=.7)
            for q in (-1, 1):
                for r in (-1, 1):
                    cyl((q * 3, r * 3, t), (q * 3.3, r * 3.3, t + 2.8), .16, IRON, .01, 6)
            fire((0, 0, t + .1), 1.4, 160)


BUILDINGS = {
    "wall": (0, 0, 0, None, 2, wall),
    "towers": (0, 0, 0, None, 2, towers),
    "temple": (TEMPLE[0], TEMPLE[1], 0, (15, 14, 12), 2, temple),
    "keep": (34, 57, -6, (13, 12, 15), 3, keep),
    "smithy": (-41, 42, 14, (12, 10, 7), 2, smithy),
    "martyr_works": (42, 24, -16, (16, 11, 7), 1, martyr_works),
    "penitent_hall": (-41, 18, 16, (15, 12, 8), 1, penitent_hall),
    "pyre_yard": (0, 17, 0, (14, 12, 7), 3, pyre_yard),
    "market": (24, -7, -8, (15, 11, 6), 2, market),
    "farm": (-24, -9, 6, (18, 12, 6), 3, farm),
}
FOLK = [{"pic": "penitent", "pace": .7}, {"pic": "pilgrim", "pace": .9}, {"pic": "zealot", "pace": 1.1}, {"pic": "penitent", "pace": .75}, {"pic": "dog", "pace": 1.8, "night": False}]
WALKS = [
    {"after": "pyre_yard", "at": [(-25, 17), (-20, 6), (-9, 1), (0, 0), (9, 1), (20, 6), (25, 17)]},
    {"after": "pyre_yard", "at": [(0, -22), (-1, -12), (0, -1)]},
    {"after": "keep", "at": [(-20, 30), (-8, 33), (0, 34), (8, 33), (20, 30)]},
]
