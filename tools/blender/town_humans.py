"""The Lantern Holds' town: a walled market town under a keep on its rock, timber and limewash, slate and shingle."""
from town_kit import *  # noqa: F403
from town_kit import TOWN, GROUND

CAMERA = ((0, -70, 35), 14, 30)  # place, degrees it looks down, lens
SUN = (6.0, (1, .86, .68), .06)
SKY = (.50, .57, .68)
EXPOSURE = .25
KEEP = (-25, 52)
WALL_Y = 80
TOWN.update(mound=(*KEEP, 17, 6), edge=WALL_Y + 4, soil=MUD, grass=TURF)


def land_and_roads():
    ground()
    road([(2, -34), (1, -14), (0, 6), (4, 28), (9, 50), (12, 80), (16, 106), (6, 146), (24, 196), (10, 266)], 6.5)
    road([(-54, 22), (-38, 20), (-24, 5), (0, 9), (24, 4), (40, 20), (56, 24)], 5)
    road([(4, 30), (-6, 34), (-16, 36), (-23, 40)], 4)
    road([(6, 34), (16, 37), (27, 38)], 4)
    with Spot(1, 11):  # the square
        GROUND.add(yard(27, 17, PAVE, .2))
    for i in range(26):  # the keep's rock
        a = R.uniform(0, 2 * pi)
        x, y = KEEP[0] + cos(a) * R.uniform(12, 17), KEEP[1] + sin(a) * R.uniform(10, 14)
        blob((x, y, land(x, y) - .3), R.uniform(1.0, 2.6), ROUGH)
    for x, y, h in ((-52, 62, 9), (-45, 70, 11), (46, 66, 9), (62, 52, 10), (-62, 36, 9), (61, 14, 8), (39, 9, 6), (-7, 70, 7), (-42, -2, 8), (44, -8, 7)):
        tree(x, y, h)
    for i in range(70):  # woods outside
        y = R.uniform(120, 330)
        x = R.uniform(-1, 1) * (40 + y * .62)
        if abs(x - 14) > 14:
            tree_far(x, y, R.uniform(9, 15))
    for x, y in ((-5.4, 3), (7, 3.6), (8.2, 30), (-1, 31)):
        with Spot(x, y):
            torch(0, 0, 2.6)


def houses_1():
    row([(-8, 64, 5, 8, 6, 2, 1), (2, 69, -4, 7, 6, 2, 3), (24, 69, 6, 9, 6, 2, 1), (-52, 48, 26, 8, 6, 2, 0), (50, 52, -22, 8, 6, 2, 4), (-9, 42, 8, 7, 5.5, 2, 3)])


def houses_2():
    row([(36, 68, -10, 8, 6, 3, 0), (-62, 54, 24, 8, 6, 2, 1), (60, 62, -20, 8, 6, 2, 3), (15.5, 55, -6, 7, 5.5, 3, 0), (-13, 70, 4, 7, 5.5, 3, 1), (-62, 26, 38, 8, 6, 2, 4), (63, 38, -36, 8, 6, 2, 1), (-46, 66, 12, 8, 6, 2, 3)])


HOUSES = (houses_1, houses_2)
SQUARES = [((1, 11), 13.5, 8.5)]  # centre, half its width and depth, for the scene check
JOINED = [("wall", "towers")]  # built into each other on purpose


def keep(lv):
    h = (0, 12, 15, 18)[lv]
    with Spot(0, 1, z=0):
        tower(9.5 + lv * .8, h, ASHLAR, 4, roof=SLATE if lv > 1 else None, lit=.6)
    if lv == 1:
        with Spot(6.6, -3.4, 0, z=0):
            house(6, 5, 1, roof=SHINGLE, chim=.5)
    if lv > 1:
        for s in (-1, 1):
            with Spot(s * 9.2, -4.4, z=0):
                tower(4.4, 8 + lv * 1.6, ASHLAR, 2, roof=SLATE)
        for s in (-1, 1):
            box((s * 4.6, -5, 2.6), (5.2, 1.6, 5.2), ASHLAR, bev=0)
            with Spot(s * 4.6, -5, z=0):
                merlons(5.2, 1.6, 5.2, ASHLAR, 1.3)
        arch(0, -5.9, 3.0, 3.4)
    if lv > 2:
        with Spot(8.6, 5.5, z=0):
            tower(4.6, 16, ASHLAR, 4, roof=SLATE, lit=.6)
        with Spot(-8.8, 4.5, z=0):
            house(7, 6, 3, base=ASHLAR, roof=SLATE, chim=-.5, lit=.8)
        for s in (-1, 1):
            hang(s * 2.6, -4.9, 12, 1.5, 5)
    pole((0, 1, h + (9 if lv > 1 else 1)), 5 if lv < 2 else 4, 3.4)
    for s in (-1, 1):
        torch(s * 2.5, -7.2 if lv > 1 else -5.2, 2.6)


def barracks(lv):
    yard(17, 14, SOIL)
    with Spot(-1, 3.2, z=0):
        house(12, 6, 1 if lv == 1 else 2, base=ROUGH if lv == 2 else ASHLAR if lv == 3 else None, roof=SHINGLE if lv < 3 else SLATE, chim=.6, door=3)
    if lv > 1:
        with Spot(-6.8, -2, 90, z=0):
            house(6.5, 4, 1, roof=SHINGLE, door=1)
    if lv > 2:
        with Spot(6.4, 3.4, z=0):
            tower(4, 9.5, ASHLAR, 2, roof=SLATE)
        hang(-1, -.45, 6, 1.3, 2.6)
    fence([(-8, -6.4), (7.6, -6.4), (7.6, 0)])
    for i in range(1 + lv):
        straw_man(-2.6 + i * 2.4, -3.6 - (i % 2))
    spears(5.6, -1.4)
    pole((7.8, -6.4, 0), 6.5, 2.2)
    torch(-3.4, -.8)


def range_(lv):
    yard(17, 11, TURF)
    with Spot(-4.6, 2.6, 0, z=0):
        house(7, 4.6, 1, roof=THATCH, door=2)
    for i in range(4):  # butts of straw with a painted mark
        x = 1.6 + i * 2.0
        cyl((x, 3.6, 1.35), (x, 3.0, 1.45), .85, STRAW, n=18)
        cyl((x, 3.0, 1.45), (x, 2.95, 1.46), .6, CANVAS, n=18)
        cyl((x, 2.95, 1.46), (x, 2.92, 1.465), .28, RED, n=14)
        beam((x - .6, 3.5, 0), (x, 3.5, 2.2), .12)
        beam((x + .6, 3.5, 0), (x, 3.5, 2.2), .12)
        for k in range(3):
            q = V((x + R.uniform(-.4, .4), 2.9, 1.45 + R.uniform(-.4, .4)))
            cyl(q, q + V((R.uniform(-.1, .1), -.75, .12)), .025, PLANK, n=5)
    fence([(-8, -4.8), (0, -4.8)])
    fence([(2.5, -4.8), (8, -4.8), (8, 4)])
    spears(-3.5, -1.6)
    keg(-7.4, -.8), keg(-6.7, -1.2)
    hay(6.8, -2.6, 1, 1.2)
    torch(1.2, -4.6)


def stable(lv):
    yard(18, 13, SOIL)
    with Spot(-2, 3, z=0):
        shed(12, 5, 5, THATCH if lv == 1 else SHINGLE)
        for i in range(5):
            x = -6 + (i + .5) * 2.4
            box((x, -2.45, .6), (2.1, .1, 1.1), PLANK, bev=0)
            box((x, .2, .3), (2.0, 3.6, .3), STRAW, bev=0)
        for i in range(1, 5):
            box((-6 + i * 2.4, 0, .8), (.12, 4.6, 1.6), PLANK, bev=0)
    if lv > 1:
        with Spot(6.8, 1.4, -90, z=0):
            house(7, 4.6, 2, base=ROUGH, roof=SHINGLE, chim=.4)
    fence([(-8.4, -.2), (-8.4, -5.8), (0, -5.8), (0, -.2)], 1.3, 2)
    hay(-7, -1.8, 1, 1.4), hay(1.6, -4.8, 1.1, 1.5)
    with Spot(4.2, -4.4, 55, z=0):
        cart("hay")
    torch(.6, -.4)


def sanctum(lv):
    yard(17, 15, TURF)
    h = 5 if lv == 1 else 6.5
    with Spot(1.5, 3, 90, z=0):  # nave, its gable to the front
        box((0, 0, h / 2), (13, 7, h), ASHLAR, bev=0)
        gable(13, 7, h, 6.2, SLATE, ASHLAR, frame=False)
        for s in (-1, 1):
            for i in range(4):
                box((-5.2 + i * 3.4, s * 3.8, h * .42), (.8, 1.3, h * .84), ASHLAR, bev=.05)
                if i < 3:
                    box((-3.5 + i * 3.4, s * 3.52, h * .55), (.9, .1, h * .5), WINDOW, bev=0)
    f = -3.6
    arch(1.5, f - .5, 1.5, 2.0)
    cyl((1.5, f + .1, h + 1.4), (1.5, f - .08, h + 1.4), 1.25, ASHLAR, n=24)
    cyl((1.5, f, h + 1.4), (1.5, f - .12, h + 1.4), 1.0, WINDOW, n=24)
    for i in range(6):
        a = i * pi / 6
        beam((1.5 - cos(a), f - .16, h + 1.4 - sin(a)), (1.5 + cos(a), f - .16, h + 1.4 + sin(a)), .09, IRON)
    with Spot(-4.4, -1.4, z=0):
        t = tower(4.2, 10 if lv == 1 else 14, ASHLAR, 3, crown=False, lit=.5)
        k = 7 if lv == 1 else 10
        mesh([(q * 2.4, r * 2.4, t - .7) for q, r in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(0, 0, t + k)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], SLATE, smooth=False)
        cyl((0, 0, t + k - .3), (0, 0, t + k + 1.4), .06, GOLD, n=6)
        beam((-.45, 0, t + k + .8), (.45, 0, t + k + .8), .1, GOLD)
    if lv > 1:
        with Spot(6.6, 4.6, z=0):
            box((0, 0, 1.8), (3.6, 9, 3.6), ASHLAR, bev=0)
            box((.2, 0, 4), (4.2, 9.4, .2), SLATE, (0, .5, 0), 0)
            for i in range(3):
                box((0, -4.52, 1.9), (.8, .08, 1.8), WINDOW, bev=0)
        firepot(-.9, -5.6), firepot(3.9, -5.6)
    for i in range(4 + lv * 2):  # graves
        x, y = 4.6 + (i % 3) * 1.3, -5.8 + (i // 3) * 1.6
        box((x, y, .45), (.55, .16, 1.0), ROUGH, (R.uniform(-.1, .1), R.uniform(-.12, .12), 0), .05)
    torch(-1.4, -5.2)


def workshop(lv):
    yard(18, 13, SOIL)
    with Spot(-3, 3, z=0):
        shed(11, 6, 3, SHINGLE)
        for i in range(3):
            box((-3 + i * 3, 0, .8), (2.2, 1, .12), PLANK, bev=0)
            for s in (-1, 1):
                beam((-3 + i * 3 + s * .9, 0, 0), (-3 + i * 3 + s * .9, 0, .8), .14)
    for i in range(9):  # logs
        r, c = (0, i) if i < 4 else (1, i - 4 + .5) if i < 7 else (2, i - 7 + 1)
        cyl((-8.4 + c * .62, -5.6, .3 + r * .52), (-8.4 + c * .62, -2.2, .3 + r * .52), .3, WOOD, n=10)
        cyl((-8.4 + c * .62, -5.62, .3 + r * .52), (-8.4 + c * .62, -5.6, .3 + r * .52), .26, FRESH, n=10)
    with Spot(-1.4, -3.4, 20, z=0):  # a ram under its roof
        for x in (-1, 1):
            for y in (-1.7, 1.7):
                beam((x * 1.1, y, 0), (x * .15, y, 2.7), .18, FRESH)
                wheel((x * 1.25, y, .5), .5)
        beam((0, -1.9, 2.7), (0, 1.9, 2.7), .2, FRESH)
        cyl((0, -2.9, 1.3), (0, 2.2, 1.3), .27, WOOD, n=10)
        cyl((0, -3.3, 1.3), (0, -2.8, 1.3), .2, IRON, .33, 10)
        for y in (-1.2, 1.2):
            beam((0, y, 1.5), (0, y, 2.65), .05, ROPE)
    if lv > 1:
        with Spot(5.4, 1.2, -25, z=0):  # a stone thrower
            for s in (-1, 1):
                beam((s * 1.1, -2.6, .7), (s * 1.1, 2.6, .7), .28, FRESH)
                beam((s * 1.1, -1.2, .7), (s * 1.1, 0, 3.4), .22, FRESH)
                beam((s * 1.1, 1.4, .7), (s * 1.1, 0, 3.4), .22, FRESH)
                for y in (-1.9, 1.9):
                    wheel((s * 1.4, y, .6), .6)
            beam((-1.2, 0, 3.4), (1.2, 0, 3.4), .26, FRESH)
            beam((0, 2.2, .9), (0, -1.4, 5.6), .22, WOOD)
            blob((0, -1.5, 5.7), .4, ROUGH)
        beam((4.6, 5.4, 0), (4.6, 5.4, 8.4), .3)  # a crane
        beam((4.6, 5.4, 8.2), (8.4, 4.2, 9.2), .24)
        beam((4.6, 5.4, 6), (6.4, 4.8, 8.6), .16)
        beam((8.3, 4.2, 9.1), (8.3, 4.2, 4.2), .05, ROPE)
        chest(8.3, 4.2, .01) if False else box((8.3, 4.2, 3.8), (1.5, .5, .5), FRESH, bev=0)
    for i in range(6):
        box((2.4 + (i % 2) * .3, -5.2 + i * .1, .1 + i * .13), (3.2, .3, .12), FRESH, (0, 0, .1 * (i % 3)), 0)
    torch(3.2, -1)


def market(lv):
    if lv > 1:
        with Spot(0, 3.4, z=0):  # the hall: a floor on posts
            for x in (-4.6, -1.55, 1.55, 4.6):
                for y in (-2.3, 2.3):
                    beam((x, y, 0), (x, y, 3), .34)
                    beam((x, y, 2), (x + (.9 if x < 0 else -.9), y, 3), .16)
            box((0, 0, 4.5), (10, 5.2, 3), LIME, bev=0)
            for i, (fc, lw) in enumerate(faces(10, 5.2, 3)):
                fc.frame(lw, 3, 0, .9)
            top = gable(10, 5.2, 6, 3.4, SLATE, LIME)
            box((0, 0, top + .5), (1.5, 1.5, 1.8), PLANK, bev=0)
            mesh([(q * 1.1, r * 1.1, top + 1.4) for q, r in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(0, 0, top + 3.8)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], SLATE, smooth=False)
            pole((0, 0, top + 3.6), 1.8, 1.6)
    with Spot(-.4, -3.0, z=0):
        well()
    s = [(-6.4, -1.4, 20, RED, 0), (5.6, -1.6, -18, CLOTH, 1), (-6.2, 3.4, 34, CLOTH, 2) if lv == 1 else (-9.2, 2.4, 40, CLOTH, 2), (6, 3.4, -30, RED, 0) if lv == 1 else (9, 2.2, -40, RED, 1)]
    if lv > 1:
        s += [(-3.6, -5.8, 8, GOLD, 2), (4.2, -5.8, -8, RED, 0)]
    for x, y, t, m, g in s:
        with Spot(x, y, t, z=0):
            stall(m, g)
            chest(1.9, .3, .6, .3), keg(-1.9, .5, .8, .28)
    torch(2.2, -3.2, 2.6)


def farm(lv):
    yard(20, 13, SOIL)
    with Spot(-5, 2.6, 6, z=0):  # the barn
        house(8, 5.6, 1, 3.2, 4.0, wall=PLANK, roof=THATCH, door=2, lit=.2)
    n = 5 + lv
    for i in range(n):
        y = -5.6 + i * .95
        for k in range(14):
            x = -.2 + k * .72
            if R.random() < .94:
                cyl((x + R.uniform(-.1, .1), y, .05), (x, y, .75 + R.uniform(-.1, .2)), .2, CROP if i % 3 else LEAF, .28, 6)
    fence([(-9.6, -6.2), (9.8, -6.2), (9.8, 4)])
    hay(-8, -2.2, 1.2, 1.9), hay(-5.6, -3.6, 1, 1.5)
    with Spot(-2.6, -3.8, 30, z=0):
        cart("hay" if lv > 1 else None)
    if lv > 1:  # a windmill
        with Spot(6.6, 3.2, z=0):
            cyl((0, 0, 0), (0, 0, 7.4), 2.3, LIME, 1.65, 14)
            cyl((0, 0, 7.4), (0, 0, 9.4), 1.95, SHINGLE, .1, 14)
            Face((-1, -2.25, 0), 0).door(1, 1.1, 2)
            for a in range(4):
                q = V((cos(a * pi / 2 + .5), 0, sin(a * pi / 2 + .5)))
                c = V((0, -2.4, 7.4))
                beam(c, c + q * 4.6, .14)
                e = V((-q.z, 0, q.x))
                mesh([c + q * .9, c + q * 4.5, c + q * 4.5 + e * 1.0, c + q * .9 + e * 1.0], [(0, 1, 2, 3)], CANVAS, .04, False)
    if lv > 2:
        with Spot(1.2, 4, -4, z=0):  # the granary on staddles
            for x in (-1.6, 1.6):
                for y in (-1.2, 1.2):
                    cyl((x, y, 0), (x, y, .8), .3, ROUGH, .2, 8)
            box((0, 0, 2.2), (4.4, 3.6, 2.8), PLANK, bev=0)
            for i, (fc, lw) in enumerate(faces(4.4, 3.6, .8)):
                fc.frame(lw, 2.8, windows=False)
            gable(4.4, 3.6, 3.6, 2.2, THATCH, PLANK)
    torch(-1.2, 0)


def smithy(lv):
    yard(14, 11, SOIL)
    with Spot(-1.4, 2.4, z=0):
        for s in (-1, 1):
            box((s * 4.1, 0, 1.6), (.8, 5.4, 3.2), ROUGH, bev=0)
        box((0, 2.4, 1.6), (8.6, .7, 3.2), ROUGH, bev=0)
        beam((-4, -2.6, 3.1), (4, -2.6, 3.1), .34)
        for x in (-1.4, 1.4):
            beam((x, -2.6, 0), (x, -2.6, 3.1), .26)
        gable(9, 5.8, 3.2, 3.2, SLATE, ROUGH)
        box((2.2, 1.2, .6), (2.2, 1.6, 1.2), ROUGH, bev=.05)  # the hearth
        box((2.2, 1.2, 1.25), (1.7, 1.2, .16), COALS, bev=0)
        lamp((2, -.6, 1.9), 2200, (1, .42, .12), .4)
        chimney(2.4, 1.4, 1.2, 8 if lv == 1 else 9.6, 1.5, size=1.7)
    cyl((-1.8, -2.4, 0), (-1.8, -2.4, .7), .36, WOOD, .32, 10)  # anvil
    box((-1.8, -2.4, .9), (.9, .3, .32), IRON, bev=.04)
    cyl((-2.2, -2.4, .95), (-2.75, -2.4, .98), .14, IRON, .02, 8)
    keg(.4, -2.2, .8, .4)
    spears(3.8, -1.8, 1.8)
    if lv > 1:
        with Spot(5, 2.4, z=0):
            house(4.6, 5, 2, base=ROUGH, roof=SLATE, chim=.5, lit=.8)
        firepot(-5.4, -2.8)
        for i in range(3):  # shields hung out for sale
            cyl((-6.0 + i * 1.0, -4.4, 1.2), (-6.0 + i * 1.0, -4.5, 1.22), .42, (RED, CLOTH, STEEL)[i], .4, 16)
        beam((-6.6, -4.35, 1.7), (-3.4, -4.35, 1.7), .1)
        for x in (-6.6, -3.4):
            beam((x, -4.35, 0), (x, -4.35, 1.75), .12)


GATE_X = 12


def wall(lv):
    h, m = (0, 5.5, 8.5)[lv], (None, ROUGH, ASHLAR)[lv]
    for a, b in ((-92, GATE_X - 5), (GATE_X + 5, 104)):
        wall_run(a, b, WALL_Y, h, m)
    z = land(GATE_X, WALL_Y)
    with Spot(GATE_X, WALL_Y):
        if lv == 1:
            box((0, 0, h - .4), (10, 3, 2.6), m, bev=0)
            for s in (-1, 1):
                box((s * 3.9, 0, h / 2), (2.8, 3.4, h + 1.4), m, bev=0)
            merlons(10, 3, h + .9, m)
            arch(0, -1.8, 3.6, 2.6)
        else:
            for s in (-1, 1):
                with Spot(s * 4.8, 0, z=0):
                    tower(4.6, 11.5, m, 2, lit=.8)
            box((0, 0, 6.6), (6, 3.4, 5), m, bev=0)
            merlons(6, 3.4, 9.1, m)
            arch(0, -2.0, 4, 3)
            for s in (-1, 1):
                hang(s * 4.8, -2.55, 9.5, 1.3, 3.6)
        for s in (-1, 1):
            torch(s * 2.9, -2.6, 2.6)


def towers(lv):
    for x in ((-34, 34) if lv == 1 else (-52, -31, 32, 54)):
        with Spot(x, WALL_Y - .5):
            t = tower(6.4, 12 if lv == 1 else 14.5, ASHLAR if lv > 1 else ROUGH, 3, roof=SLATE if lv > 1 else None, lit=.7)
            pole((0, 0, t - .2), 3.4, 2.4)


# key: x, y, turn, the plot and the height of its scaffold (None: no plot, it shows nothing before it is built), levels, what builds it
BUILDINGS = {
    "wall": (0, 0, 0, None, 2, lambda lv: wall(lv)),
    "towers": (0, 0, 0, None, 2, lambda lv: towers(lv)),
    "keep": (KEEP[0], KEEP[1], 6, (15, 13, 17), 3, keep),
    "sanctum": (29, 50, -10, (16, 14, 11), 2, sanctum),
    "smithy": (-43, 31, 14, (13, 10, 7), 2, smithy),
    "stable": (47, 33, -12, (17, 12, 6), 2, stable),
    "barracks": (-27, 17, 12, (16, 13, 7), 3, barracks),
    "market": (1, 14, 0, (17, 11, 8), 2, market),
    "workshop": (29, 18, -10, (17, 12, 7), 2, workshop),
    "range": (-22, -9, 6, (16, 10, 5), 1, range_),
    "farm": (23, -10, -4, (19, 12, 7), 3, farm),
}
FOLK = [{"pic": "townsman", "pace": 1.2}, {"pic": "townswoman", "pace": 1.1, "night": False}, {"pic": "guard", "pace": 1.0}, {"pic": "dog", "pace": 2.0},
        {"pic": "sheep", "pace": .7, "night": False}]
WALKS = [
    {"after": "market", "at": [(2, -20), (1.5, -8), (2, 2), (-12, 4), (-24, 6), (-38, 19)]},
    {"after": "stable", "at": [(4, 30), (9, 50), (12, 77)]},
    {"after": "stable", "at": [(6, 34), (16, 37), (26, 38)]},
    {"after": "market", "at": [(-14, 1), (0, 3), (12, 3), (24, 5), (38, 17)]},
]
