"""The Sun-Forged Crown's town: ochre stone, limewash and clay tile under green copper domes, brass suns, iron chimneys, a coal mine
inside the walls. The streets are the Lantern Holds', the other way round; so are the smithy, the farm and the stables, in other colours."""
import town_humans as old
from town_kit import *  # noqa: F403
from town_kit import TOWN, GROUND

CAMERA = ((0, -70, 35), 14, 30)
SUN = (6.4, (1, .85, .62), .05)
SKY = (.55, .56, .60)
EXPOSURE = .25
KEEP = (29.5, 52)
MINE = (2.2, 56)
GATE_X = -12
WALL_Y = 88
SIDE = 82  # the wall turns here and comes forward out of the picture
TOWN.update(mound=(*KEEP, 15, 6), edge=WALL_Y + 4, soil=MUD, grass=TURF)


def mirror(pts):
    return [(-x, y) for x, y in pts]


def land_and_roads():
    ground()
    road(mirror([(2, -34), (1, -14), (4, 0), (9, 14), (9.5, 28), (9, 50), (12, 74), (12, 82)]), 6.2)
    road(mirror([(12, 80), (12, 95), (14, 112), (6, 150), (24, 196), (10, 266), (16, 420)]), 4.6)  # through the gate and over the hills
    road(mirror([(-72, 22), (-54, 22.5), (-41, 16), (-32, 6), (-16, 3), (0, 5), (24, 3), (35, 5.5), (45, 14), (52, 21), (62, 24), (74, 24)]), 4.6)
    road(mirror([(9.5, 30), (-2, 34), (-15, 35.5), (-25, 39.5), (-28.7, 44.6)]), 4)  # up to the citadel
    road(mirror([(10, 34), (18, 37.5), (28, 40), (40, 43.5), (51, 45.5), (61, 46)]), 3.8)  # past the engineers' hall
    road(mirror([(-53, 23), (-57, 36), (-58, 50), (-53, 63), (-41, 71), (-24, 74), (-6, 72.5), (11, 72)]), 3.6)  # the lane inside the wall, east
    road(mirror([(58, 24), (61, 35), (61.5, 48), (57, 61), (46, 70), (30, 72.5), (13, 72)]), 3.6)  # and west
    road(mirror([(1, -9.5), (-7, -10.5), (-15, -11.6)]), 2.6, SOIL)  # to the shooting ground
    road(mirror([(1, -11), (7, -11.5), (13.5, -11)]), 3, SOIL)  # to the farm
    road(mirror([(-17.5, 3), (-19, 9), (-19.5, 14)]), 3, SOIL)  # to the drill yard
    road([(-9.2, 47.5), (-6.5, 48.2), (-4.2, 49.5)], 3, SOIL)  # to the mine
    with Spot(0, 11.5):  # the square
        GROUND.add(yard(31, 18, PAVE, .2))
    for i in range(26):  # the citadel's rock
        a = R.uniform(0, 2 * pi)
        x, y = KEEP[0] + cos(a) * R.uniform(12, 17), KEEP[1] + sin(a) * R.uniform(10, 14)
        if (abs(x - 27) > 5 or y > KEEP[1]) and x > 16:  # not on the way up, not in the mine
            blob((x, y, land(x, y) - .3), R.uniform(1.0, 2.6), ROUGH)
    for x, y, h in ((48, 54, 9), (46, 63, 10), (-45, 62, 10), (-37, 65, 8), (-52, 12, 8), (45, -1, 8), (-44, 0, 7)):
        tree(x, y, h)
    for i in range(60):  # dry woods outside
        y = R.uniform(120, 330)
        x = R.uniform(-1, 1) * (40 + y * .62)
        if min(abs(x - q.x) for w in ROADS[1:2] for q in w[0] if abs(q.y - y) < 6) > 7:
            tree_far(x, y, R.uniform(7, 12))
    for x, y in ((10, 1.2), (-14, .6), (-13.8, 31), (-4.6, 33.8)):
        with Spot(x, y):
            torch(0, 0, 2.6)


# ---- parts ----

def sun(x, y, z, r, back=.3, rising=False):
    """A brass sun on a wall that looks to -y; `back`: how far its disc goes into the wall; `rising`: no rays below it."""
    cyl((x, y + back, z), (x, y - r * .14, z), r * .55, GOLD, n=24)
    for i in range(12):
        a = i * pi / 6
        d = V((cos(a), 0, sin(a)))
        if rising and d.z < -.1:
            continue
        cyl(V((x, y, z)) + d * r * .5, V((x, y, z)) + d * r * (1.0 if i % 2 else 1.25), r * .12, GOLD, .01, 5)


def dome(x, y, z, r, tip=True):
    """A green copper dome on a stone drum, its foot at z."""
    cyl((x, y, z), (x, y, z + r * .55), r * 1.02, ASHLAR, n=20)
    cyl((x, y, z + r * .5), (x, y, z + r * .62), r * 1.12, ROUGH, n=20)
    ball((x, y, z + r * .6), r, SLATE, 20, 12)
    if tip:
        cyl((x, y, z + r * 1.5), (x, y, z + r * 1.6 + 1.1), .09, GOLD, .03, 8)
        ball((x, y, z + r * 1.6 + .35), .2, GOLD, 10, 8)


def stack(x, y, z0, z1, r=.55, size=1.5):
    """An iron chimney with brass bands."""
    cyl((x, y, z0), (x, y, z1), r, IRON, r * .8, 14)
    for q in (.3, .65, .985):
        k = r * (1 - .2 * q) + .06
        cyl((x, y, z0 + (z1 - z0) * q - .12), (x, y, z0 + (z1 - z0) * q + .12), k, GOLD, n=14)
    cyl((x, y, z1), (x, y, z1 + .05), r * .6, DARK, n=12)
    smoke((x, y, z1 + .3), size)


def hall(w, d, floors, chim=None, door=1, wall=None, rise=.36, base=None):
    """A plain walled house under a flat pitched tile roof."""
    return house(w, d, floors, rise=d * rise, base=base, wall=wall or LIME, roof=SHINGLE, door=door, jut=0, chim=chim, frame=False)


def casa(spots):
    for x, y, turn, w, d, fl, c in spots:
        with Spot(x, y, turn):
            hall(w, d, fl, (-.6, .5, .7)[c % 3], c % 3)
            if c % 2:  # a balcony on brackets under the upper windows
                box((0, -d / 2 - .55, 2.95), (w * .8, 1.1, .14), PLANK, bev=0)
                for i in range(9):
                    q = -w * .39 + i * w * .78 / 8
                    beam((q, -d / 2 - 1.05, 3.0), (q, -d / 2 - 1.05, 3.85), .07)
                beam((-w * .4, -d / 2 - 1.05, 3.88), (w * .4, -d / 2 - 1.05, 3.88), .1)
                for s in (-1, 0, 1):
                    beam((s * w * .36, -d / 2 - 1.0, 2.9), (s * w * .36, -d / 2 + .05, 2.2), .12)


def houses_1():
    casa([(1.5, 78.5, -3, 8, 6, 2, 1), (-24.5, 78.5, 3, 8, 6, 2, 1), (52, 75, -34, 8, 6, 2, 4), (-47.5, 51.8, 4, 8, 6, 2, 3), (-16.6, 55.5, 8, 6.5, 5.5, 2, 3)])


def houses_2():
    casa([(12, 79, -2, 8, 6, 2, 4), (-35.5, 79, 4, 8, 6, 2, 4), (-56, 73, 38, 8, 6, 2, 1), (65, 62, -62, 8, 6, 2, 1), (66, 50, -84, 8, 6, 2, 4), (64.5, 36, -76, 8, 6, 2, 1),
          (-69, 52, 84, 8, 6, 2, 4), (-67.5, 63.5, 62, 8, 6, 2, 1)])


HOUSES = (houses_1, houses_2)
SQUARES = [((0, 11.5), 15.5, 9)]  # centre, half its width and depth, for the scene check
JOINED = [("wall", "towers"), ("wall", "wall")]  # built into each other on purpose


# ---- buildings ----

def keep(lv):
    """The citadel: a square tower, then a terrace with domed turrets before it, at last two wings and a great dome."""
    h = (0, 11, 14, 16)[lv]
    with Spot(0, 1.6, z=0):
        tower(9.5 + lv * .6, h, ASHLAR, 4, lit=.6)
        if lv > 1:
            dome(0, 0, h + .6, 3.0 + lv * .35)
    sun(0, 1.6 - (9.5 + lv * .6) / 2 * .985, h * .72, 1.0 + lv * .25)
    if lv == 1:
        with Spot(6.6, -3.4, 0, z=0):
            hall(6, 5, 1, .5)
        arch(0, -3.75, 2.4, 2.6)
    if lv > 1:
        for s in (-1, 1):
            box((s * 5.1, -5, 2.4), (6.6, 2.6, 4.8), ASHLAR, bev=0)  # the terrace, its gateway between
            with Spot(s * 5.1, -5, z=0):
                merlons(6.6, 2.6, 4.8, ASHLAR, 1.4)
            cyl((s * 9.4, -4.8, -1), (s * 9.4, -4.8, 7 + lv), 2.1, ASHLAR, 1.9, 18)
            dome(s * 9.4, -4.8, 7 + lv, 2.0)
            for z in (3.4, 6.2):
                box((s * 9.4, -6.85, z), (.3, .2, 1.1), WINDOW if z > 5 else DARK, bev=0)
        box((0, -5, 4.35), (3.8, 2.6, .9), ASHLAR, bev=0)
        arch(0, -6.4, 3.0, 2.6)
    if lv > 2:
        for s in (-1, 1):
            with Spot(s * 9.0, 4.4, z=0):
                hall(7.4, 6.4, 3, wall=ASHLAR, door=None)  # entered from the terrace
            hang(s * 3.4, -4.45, 12, 1.4, 4.6)
        stack(9.0, 6.0, 9, 14.5, .5, 1.2)
    pole((3.2 if lv > 1 else 0, 1 if lv < 2 else -2.4, h + .5), 4.4, 3.2)
    for s in (-1, 1):
        torch(s * 2.7, -8 if lv > 1 else -5.6, 2.6)


def pikes(x, y, w=3.0):
    """A long rack of pikes, twice as high as a man."""
    for s in (-1, 1):
        beam((x + s * w / 2, y, 0), (x + s * w / 2, y, 1.9), .12)
    for z in (.7, 1.8):
        beam((x - w / 2, y, z), (x + w / 2, y, z), .09)
    for i in range(9):
        q = x - w / 2 + (i + .5) * w / 9
        cyl((q, y - .3, 0), (q, y + .12, 4.3), .03, PLANK, n=5)
        cyl((q, y + .12, 4.3), (q, y + .15, 4.7), .06, STEEL, .005, 5)


def barracks(lv):
    """The drill yard: a long arcaded hall behind an open square of trodden earth."""
    yard(17, 14, SOIL)
    with Spot(-1, 3.8, z=0):
        hall(12, 5, lv, .6, 2)
        for i in range(6):  # the arcade before it
            x = -5.6 + i * 2.24
            cyl((x, -3.9, 0), (x, -3.9, 2.45), .2, ASHLAR, n=10)
            box((x, -3.9, 2.5), (.6, .6, .2), ASHLAR, bev=0)
        beam((-5.9, -3.9, 2.7), (5.9, -3.9, 2.7), .26)
        box((0, -3.2, 2.86), (12.4, 1.9, .16), SHINGLE, (.17, 0, 0), 0)
    if lv > 1:
        with Spot(-6.4, 5.3, z=0):
            tower(3.4, 9.5, ASHLAR, 2, crown=False)
            dome(0, 0, 9.4, 1.5)
        hang(1.4, 1.2, 5.6, 1.2, 2)
    pikes(5.6, -1.6)
    for i in range(1 + lv * 2):
        straw_man(-5.6 + i * 1.7, -3.4 - (i % 2) * 1.1)
    for i in range(2):  # a drum on a stand of poles
        cyl((2.4 + i * .9, -4.6, 0), (2.4 + i * .9, -4.6, .75), .36, CLOTH, n=14)
        for z in (.02, .73):
            cyl((2.4 + i * .9, -4.6, z), (2.4 + i * .9, -4.6, z + .06), .39, WOOD, n=14)
    pole((7.8, -6.2, 0), 6.5, 2.4)
    torch(-7.6, -5.6)


def range_(lv):
    """The shooting ground: a loading bench under a roof, plank men before a bank of earth, kegs of powder well apart."""
    yard(17, 11, TURF)
    with Spot(-4.8, 2.6, 0, z=0):
        hall(6.4, 4.4, 1, .5, 2)
    for i in range(5):
        x = 1.0 + i * 1.75
        beam((x, 3.7, 0), (x, 3.7, 1.0), .14)
        box((x, 3.62, 1.35), (.62, .1, 1.1), PLANK, bev=0)
        cyl((x, 3.67, 2.1), (x, 3.57, 2.1), .24, PLANK, n=12)
        cyl((x, 3.56, 1.45), (x, 3.53, 1.45), .2, RED, n=12)
        for _ in range(3):
            cyl((x + R.uniform(-.22, .22), 3.56, R.uniform(.95, 1.8)), (x + R.uniform(-.02, .02), 3.6, 1.4), .045, DARK, n=6)
    mesh([(q, r, z) for q in (-.4, 9) for r, z in ((4.2, -.2), (5.1, 2.6), (6.3, -.2))], [(0, 3, 4, 1), (1, 4, 5, 2), (0, 1, 2), (3, 5, 4)], TURF, smooth=False)  # the bank stops the balls
    box((4.2, -2.4, .95), (6.6, .7, .1), PLANK, bev=0)  # the bench
    for x in (1.2, 4.2, 7.2):
        beam((x, -2.4, 0), (x, -2.4, .95), .14)
    for i in range(4):  # muskets laid on it
        x = 1.7 + i * 1.5
        cyl((x, -2.9, 1.04), (x + .1, -1.5, 1.06), .035, IRON, n=6)
        beam((x, -3.0, 1.04), (x + .04, -2.3, 1.05), .09, WOOD)
    fence([(-8, -4.8), (8, -4.8)])
    keg(-7.3, -.6), keg(-6.5, -.8), keg(-6.9, -1.5)
    torch(7.7, -4.4)


def sanctum(lv):
    """The engineers' hall: a wide front with a workshop door, a toothed brass wheel over it; then an observatory dome."""
    yard(17, 15, PAVE)
    h = 5.2 if lv == 1 else 6.8
    with Spot(1.2, 3, z=0):
        box((0, 0, h / 2), (13, 8, h), ASHLAR, bev=0)
        gable(13, 8, h, 3.0, SHINGLE, ASHLAR, frame=False)
        for i, (fc, lw) in enumerate(faces(13, 8)):
            for k in range(4 if i == 0 else 2):
                q = (k + .5) * lw / (4 if i == 0 else 2)
                if i == 0 and k in (1, 2):
                    continue
                fc.box(q, .03, h * .5, (1.2, .1, h * .5), WINDOW)
                for u in (-.3, .3):
                    fc.box(q + u, .09, h * .5, (.07, .08, h * .5), IRON)
                fc.box(q, .12, h * .77, (1.6, .3, .25), ROUGH)
            for q in (.3, lw - .3):
                fc.box(q, .15, h / 2, (.6, .5, h), ROUGH)
    arch(1.2, -1.55, 2.6, 2.3)
    c = V((1.2, -1.15, h - .1 if lv == 1 else h - .7))
    ring(c, .75, .13, GOLD, (pi / 2, 0, 0))
    for i in range(10):
        a = i * pi / 5
        box(c + V((cos(a) * .95, 0, sin(a) * .95)), (.24, .2, .24), GOLD, (0, -a, 0), 0)
    for a in (0, pi / 2):
        beam(c - V((cos(a), 0, sin(a))) * .7, c + V((cos(a), 0, sin(a))) * .7, .1, GOLD)
    stack(5.6, 5, h, h + 6, .5, 1.2)
    if lv > 1:
        with Spot(-5.6, 1.4, z=0):
            cyl((0, 0, -.5), (0, 0, 10), 2.5, ASHLAR, 2.3, 20)
            Face((-2.2, -2.42, 0), 0).door(2.2, 1.1, 2.1)
            for z in (4.4, 7.4):
                box((0, -2.36, z), (.7, .2, 1.5), WINDOW, bev=0)
            dome(0, 0, 10, 2.4, False)
            cyl((0, -.6, 12.0), (1.3, -3.6, 14.4), .34, GOLD, .46, 14)  # the great glass looks out of its slot
            box((.55, -1.95, 12.95), (.9, 1.2, .9), DARK, (rad(-38), 0, rad(22)), 0)
    for x, y, s in ((-3.2, -4.4, .9), (-2.1, -4.7, .7), (-2.9, -4.5, .0)):
        if s:
            chest(x, y, s, .2)
    ring((5.6, -4.4, .75), .72, .12, IRON, (.35, 0, 0))  # a wheel that waits for its cart
    beam((5.6, -3.6, 0), (5.6, -4.25, 1.2), .12)
    torch(-.8, -4.6), torch(3.4, -4.6)


def barrel_of(a, b, r):
    """A bronze gun barrel from its breech at a to the muzzle at b."""
    a, b = V(a), V(b)
    cyl(a, b, r, GOLD, r * .72, 16)
    for q in (0.02, .3, .62, .95):
        k = r * (1 - .28 * q) + .05
        cyl(a.lerp(b, q), a.lerp(b, q + .035), k, GOLD, n=16)
    ball(a - (b - a).normalized() * r * .5, r * .45, GOLD, 10, 8)
    d = (b - a).normalized()
    cyl(b, b + d * .03, r * .45, DARK, n=12)


def workshop(lv):
    """The foundry: a furnace hall open to the front, iron chimneys, a casting pit, guns on trestles; then a crane and a finished cannon."""
    yard(18, 13, SOIL)
    with Spot(3, 3, z=0):
        for s in (-1, 1):
            box((s * 5.1, 0, 1.9), (.8, 6, 3.8), ROUGH, bev=0)
        box((0, 2.7, 1.9), (11, .7, 3.8), ROUGH, bev=0)
        for x in (-1.7, 1.7):
            box((x, -2.7, 1.9), (.6, .6, 3.8), ROUGH, bev=0)
        beam((-5.4, -2.7, 3.7), (5.4, -2.7, 3.7), .4)
        gable(11, 6, 3.8, 2.6, SHINGLE, ROUGH, frame=False)
        for x in ((3,) if lv == 1 else (3, -3)):  # furnaces, their mouths glow
            cyl((x, 1.2, 0), (x, 1.2, 2.8), 1.3, ROUGH, 1.0, 14)
            box((x, -.02, .75), (.9, .3, .9), COALS, bev=0)
            lamp((x, -1.4, 1.6), 2400, GLOW, .4)
            stack(x, 1.4, 2.6, 9.6 + (x < 0) * 1.4, .7, 2.0)
    box((3, -2.7, .12), (3.0, 1.4, .3), ROUGH, bev=0)  # the casting pit
    box((3, -2.7, .3), (2.4, .8, .06), COALS, bev=0)
    for x in (-4.4, -6.8):  # a barrel on trestles
        for s in (-1, 1):
            beam((x, 2.2 + s * .55, 0), (x, 2.2, 1.1), .14)
    barrel_of((-3.8, 2.2, 1.35), (-7.6, 2.2, 1.35), .34)
    for i in range(6):  # bars of iron
        box((-4.6 - (i % 3) * .5, 5.0, .15 + (i // 3) * .25), (.42, 2.6, .22), IRON, bev=.02)
    for x, y, r in ((7.4, -4.6, .9), (6.2, -5.1, .6)):
        blob((x, y, .1), r, DARK)
    if lv > 1:
        with Spot(-3.6, -3.4, 128, z=0):  # a cannon on its carriage, ready to go
            axle(0, .95, .8)
            for s in (-1, 1):
                beam((s * .3, .6, .95), (s * .26, -2.9, .2), .22, FRESH)
            barrel_of((0, -1.1, 1.15), (0, 2.5, 1.55), .36)
        with Spot(-7.6, -1.6, 180, z=0):  # the crane that lifts it
            beam((0, 0, -.2), (0, 0, 6), .32)
            beam((0, 0, 5.6), (-2.8, -1.0, 6.6), .22), beam((0, 0, 3.8), (-1.7, -.6, 6.1), .16)
            beam((-2.7, -.96, 6.5), (-2.7, -.96, 3.2), .05, ROPE)
            cyl((-2.7, -.96, 3.0), (-2.7, -.96, 3.3), .14, IRON, n=8)
            for a in range(3):
                beam((cos(a * 2.1) * 1.3, sin(a * 2.1) * 1.3, 0), (0, 0, 2.4), .14)
    torch(8.4, -.8)


def coal_mine(lv):
    """A heap of spoil with a timbered mouth, rails and tubs; the winding tower over the shaft; then the engine house, then a second heap."""
    yard(15, 13, SOIL)
    for x, y, r in ((4.2, 3.6, 3.4), (1.8, 4.6, 2.6), (6.2, 4.4, 2.2), (5.6, 1.6, 2.0)):
        blob((x, y, .2), r, ASH)
    box((3.4, .6, 1.4), (3.2, 2.6, 2.8), ROUGH, bev=0)  # the mouth
    box((3.4, -.72, 1.05), (1.9, .12, 2.1), DARK, bev=0)
    for s in (-1, 1):
        beam((3.4 + s * 1.05, -.85, 0), (3.4 + s * 1.05, -.85, 2.3), .26)
    beam((2.0, -.85, 2.35), (4.8, -.85, 2.35), .3)
    for s in (-1, 1):  # rails
        beam((3.4 + s * .42, -.7, .3), (3.4 + s * .42, -5.6, .3), .09, IRON)
    for i in range(8):
        box((3.4, -1.1 - i * .62, .23), (1.35, .22, .1), WOOD, bev=0)
    for k in range(min(lv, 2)):  # tubs of coal
        y = -4.6 + k * 1.9
        box((3.4, y, .98), (1.15, 1.4, .75), PLANK, bev=0)
        for s in (-1, 1):
            for q in (-.42, .42):
                cyl((3.4 + s * .36, y + q, .5), (3.4 + s * .48, y + q, .5), .2, IRON, n=10)
        for i in range(5):
            blob((3.4 + R.uniform(-.3, .3), y + R.uniform(-.45, .45), 1.4), .28, DARK)
    c = V((-3.4, -.6, 0))
    top = 7.4 + lv * .6
    for q in (-1, 1):  # the winding tower
        for r in (-1, 1):
            beam(c + V((q * 1.6, r * 1.6, -.2)), c + V((q * .7, r * .7, top)), .26)
        for z in (.33, .66):
            k = 1.6 - .9 * z
            beam(c + V((-k, q * k, top * z)), c + V((k, q * k, top * z)), .15), beam(c + V((q * k, -k, top * z)), c + V((q * k, k, top * z)), .15)
    box(c + V((0, 0, top)), (2.0, 2.0, .2), PLANK, bev=0)
    for s in (-1, 1):
        beam(c + V((-.5, s * .4, top)), c + V((0, s * .4, top + 1.2)), .14), beam(c + V((.5, s * .4, top)), c + V((0, s * .4, top + 1.2)), .14)
    w = c + V((0, 0, top + 1.2))
    ring(w, .95, .1, GOLD, (pi / 2, 0, 0))
    for i in range(3):
        d = V((cos(i * pi / 3), 0, sin(i * pi / 3)))
        beam(w - d * .95, w + d * .95, .07, IRON)
    cyl(w - V((0, .5, 0)), w + V((0, .5, 0)), .09, IRON, n=8)
    beam(w + V((-.95, 0, 0)), c + V((-.95, 0, .9)), .05, ROPE)
    cyl(c + V((0, 0, -.1)), c + V((0, 0, .7)), 1.3, ROUGH, n=16), cyl(c + V((0, 0, .66)), c + V((0, 0, .73)), 1.05, DARK, n=16)
    if lv > 1:
        with Spot(-4.8, 4.0, z=0):  # its door is clear of the winding tower
            hall(5.4, 3.6, 1, None, 0, ASHLAR)
            stack(1.7, .4, 3.0, 10, .5, 1.8)
        beam(w + V((.95, 0, 0)), (-3.0, 2.2, 2.4), .05, ROPE)
    for x, y, r in ((-6.2, -4.4, 1.0), (-4.9, -4.9, .8), (-5.8, -5.3, .6)) + (((.2, -4.8, 1.0), (-.8, -4.4, .8)) if lv > 2 else ()):
        blob((x, y, .1), r, DARK)
    if lv > 2:
        with Spot(5.7, -2.6, -14, z=0):
            cart(None)
            for i in range(6):
                blob((R.uniform(-.4, .4), R.uniform(-.8, .8), 1.25), .36, DARK)
    torch(1.6, -1.6)


def market(lv):
    """Stalls round a well; then a merchants' hall on stone arches, its upper floor limewashed."""
    if lv > 1:
        with Spot(0, 3.6, z=0):
            for i in range(5):
                x = -4.6 + i * 2.3
                for y in (-2.3, 2.3):
                    cyl((x, y, 0), (x, y, 2.5), .24, ASHLAR, n=12)
                    box((x, y, 2.6), (.7, .7, .3), ASHLAR, bev=0)
            box((0, 0, 3.0), (10.2, 5.4, .5), ASHLAR, bev=0)
            box((0, 0, 4.6), (10, 5.2, 2.8), LIME, bev=0)
            for i, (fc, lw) in enumerate(faces(10, 5.2, 3.2)):
                n = round(lw / 2)
                for k in range(n):
                    fc.window((k + .5) * lw / n, 1.4, .8, 1.3, R.random() < .7)
            top = gable(10, 5.2, 6, 2.0, SHINGLE, LIME, frame=False)
            for i in range(10):  # the stair up through its floor
                box((3.9 - i * .36, .6, (i + 1) * .15), (.4, 1.2, (i + 1) * .3), ROUGH, bev=0)
            box((0, 0, top - .1), (1.9, 1.9, 1.6), LIME, bev=0)
            dome(0, 0, top + .7, .85)
            sun(0, -.95, top + .3, .45)
    with Spot(-.4, -3.0, z=0):
        well()
    s = [(-6.4, -1.6, 20, RED, 0), (5.4, -1.6, -18, CLOTH, 1)]
    s += [(-6.2, 3.4, 34, CLOTH, 2), (6, 3.4, -30, RED, 0)] if lv == 1 else [(-8.4, 3.4, 62, CLOTH, 2), (-3.6, -5.6, 8, GOLD, 2), (4.0, -5.6, -8, RED, 0)]
    for x, y, t, m, g in s:
        with Spot(x, y, t, z=0):
            stall(m, g)
            chest(1.75, .4, .6, .3), keg(-1.75, .5, .8, .28)
    torch(2.0, -3.4, 2.6)


def garita(x, y, z):
    """A little round sentry box under a copper cap."""
    cyl((x, y, z - 1.4), (x, y, z), .3, ASHLAR, 1.15, 14)
    cyl((x, y, z), (x, y, z + 2.4), 1.1, ASHLAR, n=14)
    box((x, y - 1.05, z + 1.4), (.4, .2, .9), DARK, bev=0)
    ball((x, y, z + 2.4), 1.2, SLATE, 14, 8)
    cyl((x, y, z + 3.4), (x, y, z + 4.2), .06, GOLD, .02, 6)


def wall(lv):
    """The back of the town and both sides, as far as the picture shows them."""
    h, m = (0, 5.5, 8.5)[lv], (None, ROUGH, ASHLAR)[lv]
    side = 5.2 if lv == 1 else 7.6  # up to the gatehouse
    wall_between((-76, 24), (-SIDE, WALL_Y), h, m)
    wall_between((-SIDE, WALL_Y), (GATE_X - side, WALL_Y), h, m)
    wall_between((GATE_X + side, WALL_Y), (SIDE, WALL_Y), h, m, stairs=(14,))
    wall_between((SIDE, WALL_Y), (76, 24), h, m)
    for s in (-1, 1):
        with Spot(s * SIDE, WALL_Y):
            tower(5.4, h + 1.6, m, 1)
    with Spot(GATE_X, WALL_Y):
        if lv == 1:
            gate(4.8, 2.2, 10.4, h + .9, 3.4, m)
            merlons(10.4, 3.4, h + .9, m)
        else:
            for s in (-1, 1):
                with Spot(s * 5.4, 0, z=0):
                    tower(4.8, 10.5, m, 2, lit=.8, crown=False)
                    dome(0, 0, 10.4, 2.1)
            gate(4.8, 3.0, 6.4, 9.1, 3.4, m)
            merlons(6.4, 3.4, 9.1, m)
            sun(0, -1.8, 7.3, .9)
            for s in (-1, 1):
                hang(s * 5.4, -2.6, 9.0, 1.3, 3.4)
        for s in (-1, 1):
            torch(s * 3.6, -3.4, 2.6)


def towers(lv):
    for x in ((52, -33) if lv == 1 else (52, 13, -33, -55)):
        with Spot(x, WALL_Y - .5):
            t = tower(6.4, 11 if lv == 1 else 13, ASHLAR if lv > 1 else ROUGH, 3, lit=.7)
            garita(-2.9, -2.9, t - .2)
            if lv > 1:
                barrel_of((.6, .2, t + .5), (.6, 3.6, t + .7), .3)  # a gun looks out over the land
                axle_at = V((.6, 1.2, t + .3))
                box(axle_at, (.9, 1.8, .5), WOOD, bev=0)
            pole((2.4, -2.4, t - .2), 3.8, 2.4)


# key: x, y, turn, the plot and the height of its scaffold (None: no plot, it shows nothing before it is built), levels, what builds it
BUILDINGS = {
    "wall": (0, 0, 0, None, 2, wall),
    "towers": (0, 0, 0, None, 2, towers),
    "keep": (KEEP[0], KEEP[1], -6, (15, 13, 17), 3, keep),
    "coal_mine": (MINE[0], MINE[1], 0, (14, 12, 7), 3, coal_mine),
    "sanctum": (-29, 50, 10, (16, 14, 11), 2, sanctum),
    "smithy": (43, 29.5, -12, (13, 10, 7), 2, old.smithy),
    "stable": (-45.8, 33, 12, (17, 12, 6), 1, lambda lv: old.stable(2)),
    "barracks": (25, 19.5, -6, (16, 13, 7), 2, barracks),
    "market": (3.5, 14, 0, (17, 11, 8), 2, market),
    "workshop": (-28.5, 18.5, 6, (17, 12, 7), 2, workshop),
    "range": (23, -8.5, -5, (16, 10, 5), 1, range_),
    "farm": (-24.5, -10, 3, (21, 12, 7), 3, old.farm),
}
FOLK = [{"pic": "townsman", "pace": 1.2}, {"pic": "townswoman", "pace": 1.1, "night": False}, {"pic": "dog", "pace": 2.0}]
WALKS = [
    {"after": "market", "at": [(-2, -20), (-1.2, -10), (-4, 0), (8, 4), (20, 3.6), (34, 8)]},
    {"after": "stable", "at": [(-9.5, 28), (-9, 50), (-12, 76)]},
    {"after": "stable", "at": [(-10, 34), (-18, 37.5), (-28, 40), (-40, 43)]},
    {"after": "market", "at": [(14, 3), (0, 5), (-24, 3), (-35, 5.6), (-45, 14)]},
]
