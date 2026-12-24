"""The Lantern Holds' town: a walled market town under a keep on its rock, timber and limewash, slate and shingle."""
from town_kit import *  # noqa: F403
from town_kit import TOWN, GROUND

CAMERA = ((0, -70, 35), 14, 30)  # place, degrees it looks down, lens
SUN = (6.0, (1, .86, .68), .06)
SKY = (.50, .57, .68)
EXPOSURE = .25
KEEP = (-25, 52)
WALL_Y = 88
SIDE = 82  # the wall turns here and comes forward out of the picture
TOWN.update(mound=(*KEEP, 17, 6), edge=WALL_Y + 4, soil=MUD, grass=TURF)


def land_and_roads():
    ground()
    road([(2, -34), (1, -14), (4, 0), (9, 14), (9.5, 28), (9, 50), (12, 74), (12, 82)], 6.2)
    road([(12, 80), (12, 95), (14, 112), (6, 150), (24, 196), (10, 266), (16, 420)], 4.6)  # through the gate and over the hills
    road([(-72, 22), (-54, 22.5), (-41, 16), (-32, 6), (-16, 3), (0, 5), (24, 3), (35, 5.5), (45, 14), (52, 21), (62, 24), (74, 24)], 4.6)
    road([(9.5, 30), (-2, 34), (-14, 36), (-21.5, 40), (-24.2, 44.6)], 4)  # up to the keep
    road([(10, 34), (18, 37.5), (28, 40), (40, 43.5), (51, 45.5), (61, 46)], 3.8)  # past the sanctum
    road([(-53, 23), (-57, 36), (-58, 50), (-53, 63), (-41, 71), (-24, 74), (-6, 72.5), (11, 72)], 3.6)  # the lane inside the wall, west
    road([(58, 24), (61, 35), (61.5, 48), (57, 61), (46, 70), (30, 72.5), (13, 72)], 3.6)  # and east
    road([(1, -9.5), (-7, -10.5), (-15, -11.6)], 2.6, SOIL)  # to the range
    road([(1, -11), (7, -11.5), (13.5, -11)], 3, SOIL)  # to the farm
    road([(-17.5, 3), (-19, 9), (-19.5, 14)], 3, SOIL)  # to the barracks
    with Spot(0, 11.5):  # the square
        GROUND.add(yard(31, 18, PAVE, .2))
    for i in range(26):  # the keep's rock
        a = R.uniform(0, 2 * pi)
        x, y = KEEP[0] + cos(a) * R.uniform(12, 17), KEEP[1] + sin(a) * R.uniform(10, 14)
        if abs(x + 23) > 4 or y > KEEP[1]:  # not on the way up
            blob((x, y, land(x, y) - .3), R.uniform(1.0, 2.6), ROUGH)
    for x, y, h in ((-48, 54, 9), (-46, 63, 10), (45, 62, 10), (37, 65, 8), (-3, 55, 8), (52, 12, 8), (-45, -1, 8), (44, 0, 7), (-1, 63, 7)):
        tree(x, y, h)
    for i in range(70):  # woods outside
        y = R.uniform(120, 330)
        x = R.uniform(-1, 1) * (40 + y * .62)
        if min(abs(x - q.x) for w in ROADS[1:2] for q in w[0] if abs(q.y - y) < 6) > 7:
            tree_far(x, y, R.uniform(9, 15))
    for x, y in ((-10, 1.2), (14, .6), (13.8, 31), (4.6, 33.8)):
        with Spot(x, y):
            torch(0, 0, 2.6)


def houses_1():
    """Two rows with one kind of house each: shingle along the wall's lane, slate past the sanctum; doors to the street."""
    row([(-1.5, 78.5, 3, 8, 6, 2, 1), (24.5, 78.5, -3, 8, 6, 2, 1), (-52, 75, 34, 8, 6, 2, 4), (47.5, 51.8, -4, 8, 6, 2, 3), (-9.5, 42, 8, 7, 5.5, 2, 3), (16.6, 55.5, -8, 6.5, 5.5, 2, 3)])


def houses_2():
    row([(-12, 79, 2, 8, 6, 2, 4), (35.5, 79, -4, 8, 6, 2, 4), (56, 73, -38, 8, 6, 2, 1), (-65, 62, 62, 8, 6, 2, 1), (-66, 50, 84, 8, 6, 2, 4), (-64.5, 36, 76, 8, 6, 2, 1),
         (69, 52, -84, 8, 6, 2, 4), (67.5, 63.5, -62, 8, 6, 2, 1)])


HOUSES = (houses_1, houses_2)
SQUARES = [((0, 11.5), 15.5, 9)]  # centre, half its width and depth, for the scene check
JOINED = [("wall", "towers"), ("wall", "wall")]  # built into each other on purpose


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
        with Spot(8.1, 5.5, z=0):
            tower(4.6, 16, ASHLAR, 4, roof=SLATE, lit=.6)
        with Spot(-8.8, 4.5, z=0):
            house(7, 6, 3, base=ASHLAR, roof=SLATE, chim=-.5, lit=.8, door=None)  # entered from the hall
        for s in (-1, 1):
            hang(s * 2.6, -5.12, 12, 1.5, 5)
    pole((0, 1, h + (9 if lv > 1 else 1)), 5 if lv < 2 else 4, 3.4)
    for s in (-1, 1):
        torch(s * 2.5, -7.2 if lv > 1 else -5.2, 2.6)


def barracks(lv):
    yard(17, 14, SOIL)
    with Spot(-1, 3.2, z=0):
        house(12, 6, 1 if lv == 1 else 2, base=ROUGH if lv == 2 else ASHLAR if lv == 3 else None, roof=SHINGLE if lv < 3 else SLATE, chim=.6, door=3)
    if lv > 1:
        with Spot(-5.2, -2, 90, z=0):  # the wing, its roof under the eaves of the hall
            house(6.5, 4, 1, roof=SHINGLE if lv < 3 else SLATE, door=1)
    if lv > 2:
        with Spot(-8.7, 3.6, z=0):  # at the far end: on the other one it would hide the gate of the keep
            tower(4, 9.5, ASHLAR, 2, roof=SLATE)
        hang(-1, -.45, 6, 1.3, 2.6)
    fence([(-7.8, -6.2), (3.2, -6.2)])  # open to the path at its right end
    fence([(6.4, -6.2), (7.8, -6.2), (7.8, .4)])
    for i in range(1 + lv):
        straw_man(-.4 + (i % 2) * 2.2, -2.7 - (i // 2) * 2)
    spears(6.3, -.8, 1.9)
    pole((7.8, -6.2, 0), 6.5, 2.2)
    torch(1.4, -.7)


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
            q = V((x + R.uniform(-.4, .4), 3.1, 1.45 + R.uniform(-.4, .4)))
            cyl(q, q + V((R.uniform(-.1, .1), -.75, .12)), .025, PLANK, n=5)
    mesh([(q, r, z) for q in (.2, 9) for r, z in ((4.2, -.2), (5.1, 2.3), (6.3, -.2))], [(0, 3, 4, 1), (1, 4, 5, 2), (0, 1, 2), (3, 5, 4)], TURF, smooth=False)  # a bank stops stray arrows
    fence([(-8, -4.8), (8, -4.8)])
    fence([(8, -1.4), (8, 3.4)])  # the way in is at the right end, behind the archers
    spears(-2.1, -.35, 1.9)
    keg(-7.3, -.5), keg(-6.5, -.7)
    torch(7.7, -4.4)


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
        cyl((-8.2 + c * .62, -5.6, .3 + r * .52), (-8.2 + c * .62, -2.2, .3 + r * .52), .33, WOOD, n=12)
        cyl((-8.2 + c * .62, -5.63, .3 + r * .52), (-8.2 + c * .62, -5.55, .3 + r * .52), .28, FRESH, n=12)
    for x in (-8.65, -5.9):  # stakes hold the pile
        for y in (-5, -2.8):
            beam((x, y, -.2), (x, y, 1.2), .12)
    with Spot(-2.6, -3.6, 14, z=0):
        ram()
    if lv > 1:
        with Spot(3.2, -2.9, -16, z=0):
            thrower()
        for x, y, r in ((6.0, -4.9, .42), (6.8, -4.6, .38), (6.4, -5.5, .36)):  # its stones
            blob((x, y, .2), r, ROUGH)
        with Spot(6.2, 4.4, z=0):  # a crane: a post on a cross of beams, stayed by four struts, a windlass at its foot
            for a in range(4):
                q = V((cos(a * pi / 2 + .6), sin(a * pi / 2 + .6), 0))
                beam(q * 0 + V((0, 0, .1)), q * 1.9 + V((0, 0, .1)), .26)
                beam(q * 1.7 + V((0, 0, .1)), (0, 0, 2.6), .16)
            beam((0, 0, 0), (0, 0, 7.6), .34)
            beam((-1.2, .5, 7.2), (3.2, -1.3, 8.0), .24)
            beam((0, 0, 5.2), (1.9, -.75, 7.7), .18)
            beam((3.1, -1.26, 8.0), (3.1, -1.26, 2.1), .05, ROPE)
            box((3.1, -1.26, 1.8), (1.9, .4, .4), FRESH, (0, 0, .5), 0)
            beam((3.1, -1.26, 2.1), (2.5, -1.55, 1.95), .05, ROPE), beam((3.1, -1.26, 2.1), (3.7, -.95, 1.95), .05, ROPE)
            cyl((-.6, -.35, 1.2), (.6, -.35, 1.2), .22, WOOD, n=10)
            beam((0, -.35, 1.3), (0, -.2, 7.5), .05, ROPE)
    for i in range(6):  # sawn planks
        box((-.1 + (i % 2) * .1, 5.9 + (i % 2) * .05, .1 + i * .12), (3.2, .5, .125), FRESH, (0, 0, .02 * (i % 3)), 0)
    torch(8.2, -.6)


def market(lv):
    if lv > 1:
        with Spot(0, 3.4, z=0):  # the hall: a floor on posts, a stair up through it
            for x in (-4.6, -1.55, 1.55, 4.6):
                for y in (-2.3, 2.3):
                    beam((x, y, 0), (x, y, 3), .34)
                    beam((x, y, 2), (x + (.9 if x < 0 else -.9), y, 3), .16)
            for i in range(10):
                box((3.9 - i * .36, .6, (i + 1) * .3 - .06), (.4, 1.2, .12), PLANK, bev=0)
            for y in (.05, 1.15):
                beam((4.1, y, 0), (.5, y, 3), .16)
            box((0, 0, 4.5), (10, 5.2, 3), LIME, bev=0)
            for i, (fc, lw) in enumerate(faces(10, 5.2, 3)):
                fc.frame(lw, 3, 0, .9)
            top = gable(10, 5.2, 6, 3.4, SLATE, LIME)
            box((0, 0, top - .3), (1.7, 1.7, 1.9), LIME, bev=0)  # the bell turret rides on the ridge, its foot inside the roof
            for fc, lw in faces(1.7, 1.7, top - 1.2):
                for q in (.08, lw - .08):
                    fc.box(q, .02, .95, (.18, .14, 1.9), BEAM)
                fc.box(lw / 2, .03, 1.85, (lw + .1, .16, .16), BEAM)
            for q in (-.7, .7):
                for r in (-.7, .7):
                    beam((q, r, top + .5), (q, r, top + 2.1), .2)
                beam((q, -.8, top + 1.9), (q, .8, top + 1.9), .2)
            cyl((0, 0, top + 1.1), (0, 0, top + 1.75), .42, GOLD, .2, 12)  # the market bell on its beam
            beam((-.7, 0, top + 1.8), (.7, 0, top + 1.8), .16)
            mesh([(q * 1.15, r * 1.15, top + 2) for q, r in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(0, 0, top + 4.2)], [(3, 2, 1, 0), (0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], SLATE, smooth=False)
            pole((0, 0, top + 4), 1.8, 1.6)
    with Spot(-.4, -3.0, z=0):
        well()
    s = [(-6.4, -1.6, 20, RED, 0), (5.4, -1.6, -18, CLOTH, 1)]
    s += [(-6.2, 3.4, 34, CLOTH, 2), (6, 3.4, -30, RED, 0)] if lv == 1 else [(-8.4, 3.4, 62, CLOTH, 2), (-3.6, -5.6, 8, GOLD, 2), (4.0, -5.6, -8, RED, 0)]
    for x, y, t, m, g in s:
        with Spot(x, y, t, z=0):
            stall(m, g)
            chest(1.75, .4, .6, .3), keg(-1.75, .5, .8, .28)
    torch(2.0, -3.4, 2.6)


def farm(lv):
    yard(22, 13, SOIL)
    with Spot(-6.4, 3, 4, z=0):  # the barn, a door wide enough for a cart
        house(8, 5.6, 1, 3.2, 4.0, wall=PLANK, roof=THATCH, door=None, lit=.2)
        Face((-4, -2.95, 0), 0).door(4, 2.6, 2.7)
    n = 5 + lv
    for i in range(n):
        y = -5.6 + i * .95
        for k in range(12):
            x = 1.6 + k * .72
            if R.random() < .94:
                cyl((x + R.uniform(-.1, .1), y, .05), (x, y, .75 + R.uniform(-.1, .2)), .2, CROP if i % 3 else LEAF, .28, 6)
    fence([(-10.6, -6.2), (10.4, -6.2), (10.4, 1.8)])
    hay(-9.6, -3.6, 1.1, 1.8), hay(-7.6, -4.8, .9, 1.4)
    with Spot(-2.4, -3.0, 30, z=0):
        cart("hay" if lv > 1 else None)
    if lv > 1:  # a windmill: the door on the side the sails do not sweep
        with Spot(8.4, 4.4, z=0):
            cyl((0, 0, -.3), (0, 0, 7.4), 2.3, LIME, 1.65, 14)
            cyl((0, 0, 7.3), (0, 0, 9.6), 2.0, SHINGLE, .1, 14)
            Face((-2.2, .55, 0), -pi / 2).door(.55, 1.1, 2)
            Face((-.45, -1.9, 0), 0).window(.45, 4.4, .6, .8, True)
            c = V((0, -2.5, 8.1))
            cyl((0, -.8, 8.2), c + V((0, -.2, 0)), .22, BEAM, n=10)  # the shaft comes out of the cap and carries the sails
            for a in range(4):
                q = V((cos(a * pi / 2 + .5), 0, sin(a * pi / 2 + .5)))
                e = V((-q.z, 0, q.x))
                beam(c, c + q * 4.4, .16)
                for i in range(6):
                    beam(c + q * (1 + i * .66) - e * .12, c + q * (1 + i * .66) + e * 1.05, .06)
                beam(c + q + e * 1.0, c + q * 4.3 + e * 1.0, .06)
                mesh([c + q * 1.0 + V((0, .04, 0)), c + q * 4.3 + V((0, .04, 0)), c + q * 4.3 + e * .98 + V((0, .04, 0)), c + q * 1.0 + e * .98 + V((0, .04, 0))], [(0, 1, 2, 3)], CANVAS, .04, False)
    if lv > 2:
        with Spot(1.5, 4.2, -3, z=0):  # the granary on staddles, a few steps up to its door
            for x in (-1.5, 1.5):
                for y in (-1.1, 1.1):
                    cyl((x, y, -.1), (x, y, .85), .32, ROUGH, .22, 8)
            box((0, 0, 2.0), (3.7, 3.0, 2.4), PLANK, bev=0)
            for i, (fc, lw) in enumerate(faces(3.7, 3.0, .8)):
                fc.frame(lw, 2.4, windows=False, door=0 if i == 0 else None)
            for i in range(3):
                box((-1.2, -1.75 - i * .32, .68 - i * .24), (1.1, .36, .12), PLANK, bev=0)
            for q in (-.45, .45):
                beam((-1.2 + q, -1.55, .7), (-1.2 + q, -2.7, -.1), .1)
            gable(3.7, 3.0, 3.2, 1.9, THATCH, PLANK, .4)
    torch(-1.2, -.3)


def smithy(lv):
    yard(16, 11, SOIL)
    with Spot(1.4, 0, z=0):
        forge(lv)


def forge(lv):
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
    box((-1.8, -2.4, .85), (.9, .3, .32), IRON, bev=.04)
    cyl((-2.2, -2.4, .9), (-2.75, -2.4, .93), .14, IRON, .02, 8)
    keg(.4, -2.2, .8, .4)
    spears(3.8, -1.8, 1.8)
    if lv > 1:
        with Spot(-7.8, 2.4, z=0):  # the smith lives beside it
            house(4.6, 5, 2, base=ROUGH, roof=SLATE, chim=-.5, lit=.8)
        firepot(-5.4, -2.8)
        for i in range(3):  # shields hung out for sale
            cyl((-6.0 + i * 1.0, -4.37, 1.36), (-6.0 + i * 1.0, -4.5, 1.38), .42, (RED, CLOTH, STEEL)[i], .4, 16)
            ball((-6.0 + i * 1.0, -4.5, 1.38), .1, IRON)
        beam((-6.6, -4.35, 1.7), (-3.4, -4.35, 1.7), .1)
        for x in (-6.6, -3.4):
            beam((x, -4.35, 0), (x, -4.35, 1.75), .12)


GATE_X = 12


def wall(lv):
    """The back of the town and both sides, as far as the picture shows them."""
    h, m = (0, 5.5, 8.5)[lv], (None, ROUGH, ASHLAR)[lv]
    side = 5.2 if lv == 1 else 7.6  # up to the gatehouse
    wall_between((-76, 24), (-SIDE, WALL_Y), h, m)
    wall_between((-SIDE, WALL_Y), (GATE_X - side, WALL_Y), h, m, stairs=(84,))
    wall_between((GATE_X + side, WALL_Y), (SIDE, WALL_Y), h, m)
    wall_between((SIDE, WALL_Y), (76, 24), h, m)
    for s in (-1, 1):  # a stump closes the corner until a tower stands there
        with Spot(s * SIDE, WALL_Y):
            tower(5.4, h + 1.6, m, 1)
    with Spot(GATE_X, WALL_Y):
        if lv == 1:
            gate(4.8, 2.2, 10.4, h + .9, 3.4, m)
            merlons(10.4, 3.4, h + .9, m)
        else:
            for s in (-1, 1):
                with Spot(s * 5.4, 0, z=0):
                    tower(4.8, 11.5, m, 2, lit=.8)
            gate(4.8, 3.0, 6.4, 9.1, 3.4, m)
            merlons(6.4, 3.4, 9.1, m)
            for s in (-1, 1):
                hang(s * 5.4, -2.6, 9.5, 1.3, 3.6)
        for s in (-1, 1):
            torch(s * 3.6, -3.4, 2.6)


def towers(lv):
    for x in ((-52, 33) if lv == 1 else (-52, -13, 33, 55)):
        with Spot(x, WALL_Y - .5):
            t = tower(6.4, 12 if lv == 1 else 14.5, ASHLAR if lv > 1 else ROUGH, 3, roof=SLATE if lv > 1 else None, lit=.7)
            pole((0, 0, t - .2), 3.4, 2.4)


# key: x, y, turn, the plot and the height of its scaffold (None: no plot, it shows nothing before it is built), levels, what builds it
BUILDINGS = {
    "wall": (0, 0, 0, None, 2, lambda lv: wall(lv)),
    "towers": (0, 0, 0, None, 2, lambda lv: towers(lv)),
    "keep": (KEEP[0], KEEP[1], 6, (15, 13, 17), 3, keep),
    "sanctum": (29, 50, -10, (16, 14, 11), 2, sanctum),
    "smithy": (-43, 29.5, 12, (13, 10, 7), 2, smithy),
    "stable": (45.8, 33, -12, (17, 12, 6), 2, stable),
    "barracks": (-25, 19.5, 6, (16, 13, 7), 3, barracks),
    "market": (-3.5, 14, 0, (17, 11, 8), 2, market),
    "workshop": (28.5, 18.5, -6, (17, 12, 7), 2, workshop),
    "range": (-23, -8.5, 5, (16, 10, 5), 1, range_),
    "farm": (24.5, -10, -3, (21, 12, 7), 3, farm),
}
FOLK = [{"pic": "townsman", "pace": 1.2}, {"pic": "townswoman", "pace": 1.1, "night": False}, {"pic": "guard", "pace": 1.0}, {"pic": "dog", "pace": 2.0},
        {"pic": "sheep", "pace": .7, "night": False}]
WALKS = [
    {"after": "market", "at": [(2, -20), (1.2, -10), (4, 0), (-8, 4), (-20, 3.6), (-34, 8)]},
    {"after": "stable", "at": [(9.5, 28), (9, 50), (12, 76)]},
    {"after": "stable", "at": [(10, 34), (18, 37.5), (28, 40), (40, 43)]},
    {"after": "market", "at": [(-14, 3), (0, 5), (24, 3), (35, 5.6), (45, 14)]},
]
