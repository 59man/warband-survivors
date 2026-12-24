"""The Briarhorn Kin's war camp: hide tents and bone in a clearing of the old wood, a great fire in the middle, the den under an ancient tree."""
from town_kit import *  # noqa: F403
from town_kit import TOWN, GROUND

CAMERA = ((0, -62, 27), 12.5, 30)
SUN = (4.2, (1, .84, .62), .12)
SKY = (.46, .56, .56)
EXPOSURE = .1
DEN = (0, 50)
TOWN.update(mound=(*DEN, 17, 3.5), edge=66, soil=MUD, grass=TURF)


def oak(x, y, h):
    """An old tree: thick, forked, with a wide crown."""
    with Spot(x, y):
        cyl((0, 0, -.5), (0, 0, h * .4), h * .07, WOOD, h * .05, 10)
        for i in range(5):
            a = i * 2 * pi / 5 + R.uniform(-.4, .4)
            cyl((cos(a) * h * .11, sin(a) * h * .11, -.3), (0, 0, h * .12), h * .025, WOOD, h * .04, 7)
            b = V((cos(a) * h * .22, sin(a) * h * .22, h * R.uniform(.55, .72)))
            cyl((0, 0, h * .36), b, h * .04, WOOD, h * .018, 8)
            for _ in range(3):
                blob(b + V((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-.2, .8))) * h * .1, h * R.uniform(.11, .17), LEAF)
        blob((0, 0, h * .86), h * .18, LEAF)


def land_and_roads():
    ground()
    road([(3, -32), (1, -12), (0, 4), (0, 20), (0, 38)], 6, SOIL)
    road([(-52, 20), (-28, 14), (0, 10), (28, 14), (54, 22)], 5, SOIL)
    with Spot(0, 13):
        GROUND.add(yard(24, 18, SOIL, .25))
        for i in range(11):  # the great fire
            a = i * 2 * pi / 11
            blob((cos(a) * 2.4, sin(a) * 2.2, .15), .55, ROUGH)
        for i in range(9):
            a = i * 2 * pi / 9
            cyl((cos(a) * 1.7, sin(a) * 1.6, 0), (cos(a) * .2, sin(a) * .2, 2.6), .16, WOOD, .1, 7)
        cyl((0, 0, 0), (0, 0, .4), 1.6, COALS, .8, 10)
        fire((0, -.3, .4), 2.6, 500), fire((-1, 0, .2), 1.3, 60), fire((1, 0, .2), 1.4, 60)
        smoke((0, 0, 3.4), 2)
        for i in range(7):  # logs to sit on
            a = pi * (1.08 + i * .14)
            p = V((cos(a) * 6.4, sin(a) * 5.6, .3))
            d = V((-sin(a), cos(a), 0))
            cyl(p - d, p + d, .3, WOOD, n=9)
    for i in range(150):  # the wood closes round the clearing
        a = R.uniform(0, pi)
        q = R.uniform(1.0, 2.6)
        x, y = cos(a) * 62 * q, 18 + sin(a) * 52 * q
        if y > 50 or abs(x) > 52:
            (oak if i % 4 == 0 and q < 1.7 else tree_far)(x, y, R.uniform(10, 17) if i % 4 else R.uniform(13, 19))
    for i in range(16):  # palisade and stakes, open towards us
        a = pi * (.06 + i * .0587)
        x, y = cos(a) * 52, 16 + sin(a) * 45
        with Spot(x, y, a * 180 / pi - 90):
            for k in range(9):
                cyl((-3.4 + k * .85, 0, -.3), (-3.4 + k * .85 + R.uniform(-.1, .1), -.5, 4 + R.uniform(-.5, .5)), .3, WOOD, .22, 7)
                cyl((-3.4 + k * .85, -.5, 4), (-3.4 + k * .85, -.6, 4.9), .22, WOOD, .02, 7)
            beam((-3.8, -.4, 2.6), (3.8, -.4, 2.6), .2, ROPE)
    for x, y, t in ((-8.5, -10, 10), (9.6, -10, -10)):
        with Spot(x, y, t):
            pike(0, 0)
    for x, y in ((-6, 0), (6.4, 0), (-7, 24), (7, 24)):
        with Spot(x, y):
            torch(0, 0, 2.6)


def pike(x, y, h=4.4):
    cyl((x, y, 0), (x, y, h), .1, WOOD, .07, 7)
    skull((x, y, h + .2), .42)
    for s in (-1, 1):
        horn((x + s * .3, y, h + .45), (s, 0, .5), 1.2, .11)


def tent(r, h, door=True, m=None):
    """A round tent of hides on poles that cross at the top."""
    n, k = 11, 4
    v = []
    for j in range(k + 1):
        for i in range(n):
            q = r * (1 - j / k * .92) * (1 + .05 * sin(j * 2 + i * 3))
            a = 2 * pi * i / n - pi / 2 + pi / n
            v.append((cos(a) * q, sin(a) * q, h * j / k))
    faces_ = [(j * n + i, j * n + (i + 1) % n, j * n + n + (i + 1) % n, j * n + n + i) for j in range(k) for i in range(n) if not (door and j < 2 and i == n - 1)]
    mesh(v, faces_, m or HIDE, .06, False)
    for i in range(n):
        a = 2 * pi * i / n - pi / 2 + pi / n
        cyl((cos(a) * r * 1.02, sin(a) * r * 1.02, 0), (-cos(a) * r * .16, -sin(a) * r * .16, h * 1.18), .07, WOOD, .05, 6)
    if door:
        box((0, -r * .74, h * .2), (r * .5, .1, h * .42), COALS if R.random() < .5 else DARK, (.35, 0, 0), 0)
        lamp((0, -r * 1.2, 1.2), 160, GLOW, .3)


def lean_to(w):
    """Hides over a ridge pole."""
    for s in (-1, 1):
        beam((s * w / 2, -.9, 0), (s * w / 2, 0, 2.4), .13, WOOD), beam((s * w / 2, .9, 0), (s * w / 2, 0, 2.4), .13, WOOD)
        mesh([(-w / 2, s * 1.7, 0), (w / 2, s * 1.7, 0), (w / 2, 0, 2.3), (0, 0, 2.1), (-w / 2, 0, 2.3)], [(0, 1, 2, 3, 4)], HIDE, .06, False)
    beam((-w / 2 - .3, 0, 2.4), (w / 2 + .3, 0, 2.4), .14, WOOD)


def tents(spots):
    for x, y, r, c in spots:
        with Spot(x, y, -x * .5):
            if c % 3 == 2:
                lean_to(r * 1.7)
            else:
                tent(r, r * 1.35, m=HIDE if c % 2 else CANVAS)
            if c % 2:
                pike(r + .6, -.8, 3)
            else:
                keg(r + .5, -1, .7, .3), hay(-r - .5, -.6, .7, .8)


def houses_1():
    tents([(-16, 46, 3, 0), (17, 47, 2.8, 1), (-41, 39, 3.2, 1), (40, 40, 3, 0), (-45, 5, 2.8, 2)])


def houses_2():
    tents([(-27, 50, 2.6, 2), (28, 51, 2.8, 0), (46, 6, 2.8, 1), (-10, 34, 2, 5), (12, 34, 2.1, 2)])


HOUSES = (houses_1, houses_2)
SQUARES = [((0, 13), 12, 9)]  # centre, half its width and depth, for the scene check
JOINED = [("wall", "towers")]  # built into each other on purpose


def totem_pole(x, y, h, r=.5):
    n = int(h / 1.4)
    for i in range(n):
        z = i * h / n
        cyl((x, y, z), (x, y, z + h / n * .93), r * (1.1 - .3 * i / n), (WOOD, PLANK, RED)[i % 3], r * (1.0 - .3 * i / n), 9)
        for s in (-1, 1):
            ball((x + s * r * .4, y - r * .85, z + h / n * .62), r * .2, BONE, 8, 6), ball((x + s * r * .4, y - r * 1.02, z + h / n * .62), r * .09, DARK, 6, 5)
        box((x, y - r * .92, z + h / n * .28), (r * .9, r * .2, r * .2), BONE if i % 2 else DARK, bev=0)
    skull((x, y - .1, h + r * .7), r * 1.1)
    for s in (-1, 1):
        horn((x + s * r * .7, y, h + r * .9), (s, 0, .35), 1.5 + r, .18)


def den(lv):
    yard(17, 13, SOIL)
    h = (0, 17, 20, 23)[lv]
    with Spot(0, 6, z=0):  # the ancient tree
        cyl((0, 0, -1), (0, 0, h * .42), 2.6, WOOD, 1.7, 14)
        for i in range(9):
            a = i * 2 * pi / 9
            tube([(cos(a) * q, sin(a) * q * .8, z) for q, z in ((1.6, 3.4), (2.8, 1.6), (4.4, .6), (6.4 + i % 3, -.2))], .5 - .05 * (i % 3), WOOD, False)
            b = V((cos(a) * h * .27, sin(a) * h * .2, h * (.62 + .1 * (i % 3))))
            cyl((0, 0, h * .4), b, .8, WOOD, .3, 8)
            for _ in range(4):
                blob(b + V((R.uniform(-1.8, 1.8), R.uniform(-1.8, 1.8), R.uniform(-.4, 1.8))), R.uniform(1.7, 2.9), LEAF)
        blob((0, 0, h * .9), 3.6, LEAF)
    with Spot(0, 0, z=0):  # the mouth of the den between the roots
        cyl((0, 2.6, 0), (0, 1.4, 0), 3.0, WOOD, 2.8, 16), cyl((0, 1.6, .2), (0, 1.3, .2), 2.1, DARK, n=16)
        for i in range(7):
            a = pi * (.08 + i * .14)
            horn((cos(a) * 2.4, 1.1, sin(a) * 2.5), (cos(a), -.5, sin(a)), 1.5, .2)
        skull((0, .8, 3.7), .95)
        for s in (-1, 1):
            horn((s * .7, .8, 4.2), (s, 0, .4), 2.6, .26)
    if lv > 1:
        for s in (-1, 1):
            with Spot(s * 6.4, 1.8, s * -12, z=0):
                tent(2.8, 4.4)
            totem_pole(s * 3.7, -2.4, 4.6, .42)
    if lv > 2:
        for s in (-1, 1):  # a gate of tusks before it
            for i in range(3):
                horn((s * (3 + i * 1.5), -4.6 - i * .2, 0), (-s * .15, 0, 1), 5.4 - i, .34)
            pole((s * 8, -2.4, 0), 7.4, 2.8)
    else:
        pole((5.6, -2.6, 0), 6.4, 2.6)
    firepot(-2.4, -3.2), firepot(2.4, -3.2)


def pens(lv):
    yard(17, 13, SOIL)
    n = 14
    for i in range(n):  # a round fighting pit fenced with stakes
        a = 2 * pi * i / n
        if i not in (10, 11):
            p = V((-2.4 + cos(a) * 5, -.8 + sin(a) * 3.9, 0))
            cyl(p, p + V((cos(a) * .3, sin(a) * .3, 1.7)), .13, WOOD, .03, 6)
            q = V((-2.4 + cos(a + 2 * pi / n) * 5, -.8 + sin(a + 2 * pi / n) * 3.9, 0))
            if i != 9:
                beam(p + V((0, 0, 1)), q + V((0, 0, 1)), .1, WOOD)
    for i in range(lv):
        straw_man(-4 + i * 1.7, -.6 + (i % 2))
    with Spot(5.2, 3.2, -10, z=0):
        tent(2.6 + lv * .2, 3.8 + lv * .3)
    if lv > 1:
        with Spot(-6, 4.4, 8, z=0):
            tent(2.6, 3.8, m=CANVAS)
        spears(5.4, -2.6, 2.4)
    if lv > 2:
        with Spot(0, 5, z=0):
            tent(3.3, 5.4)
        totem_pole(7.4, -.6, 5, .45), pike(-7.6, 0)
        pole((3, -4.6, 0), 6, 2.2)
    torch(3.6, -1.4)


def boar(x, y, turn, k=1.0):
    with Spot(x, y, turn, k, z=0):
        for i, (q, r) in enumerate(((-.75, .5), (-.3, .56), (.2, .62), (.65, .6))):
            ball((q, 0, .85), r, LEATHER, 12, 8)
        for i in range(8):
            cyl((-.8 + i * .22, 0, 1.3), (-.95 + i * .22, 0, 1.62), .08, DARK, .01, 5)
        for a in (-.6, .6):
            for s in (-1, 1):
                cyl((a, s * .28, 0), (a, s * .28, .6), .1, LEATHER, .14, 7)
        cyl((1, 0, .8), (1.75, 0, .62), .4, LEATHER, .19, 10)
        for s in (-1, 1):
            horn((1.55, s * .2, .55), (.5, s * .6, .3), .5, .06)
            cyl((.95, s * .3, 1.1), (.85, s * .42, 1.45), .1, LEATHER, .01, 6)


def run(lv):
    yard(18, 12, SOIL)
    fence([(-8.4, 4.6), (-8.4, -5.2), (3.4, -5.2), (3.4, 4.6), (-8.4, 4.6)], 1.7, 3)
    for x, y in ((-8.4, -5.2), (3.4, -5.2)):
        pike(x, y, 2.6)
    for i in range(1 + lv):
        boar(-6 + i * 3.2, -2.4 + (i % 2) * 3.4, (20, 160, -30)[i % 3], 1.1)
    for i in range(10):
        ball((-2.6 + R.uniform(-1, 1), 3 + R.uniform(-.4, .4), .15), .2, STRAW, 7, 5)
    with Spot(6.4, 1.6, z=0):
        lean_to(4.4)
    if lv > 1:
        with Spot(6.2, -3, z=0):  # saddles of hide on a rail
            beam((-1.7, 0, 1.2), (1.7, 0, 1.2), .14, WOOD)
            for s in (-1.7, 1.7):
                beam((s, 0, 0), (s, 0, 1.2), .14, WOOD)
            for i in range(3):
                cyl((-1.3 + i * 1.1, 0, 1.2), (-.6 + i * 1.1, 0, 1.2), .36, HIDE, n=12)
        with Spot(-2, 5.4, z=0):
            lean_to(7)
        totem_pole(8.2, 4, 4, .38)
    torch(4.6, -4.4)


def stone_pit(lv):
    yard(17, 12, SOIL)
    for i in range(26 + lv * 6):  # a heap of boulders
        a, q = R.uniform(0, 2 * pi), R.uniform(0, 1) ** .6
        blob((-4.6 + cos(a) * 3.4 * q, 2 + sin(a) * 2.6 * q, .3 + (1 - q) * 2.4), R.uniform(.5, 1.0), ROUGH)
    for i in range(lv):  # a cradle for hurling, bent trees and rope
        with Spot(3 + i * 4, .6 + i * 1.4, -12, z=0):
            for s in (-1, 1):
                tube([(s * 1.6, 0, 0), (s * 1.5, .1, 2.2), (s * 1.1, .5, 4), (s * .5, 1.2, 5)], .19, WOOD, False)
                cyl((s * .5, 1.2, 5), (0, -1.4, 1.5), .04, ROPE, n=5)
            beam((-1.6, 0, .3), (1.6, 0, .3), .3, WOOD), beam((0, -2.2, .3), (0, 2, .3), .3, WOOD)
            mesh([(-.5, -1.6, 1.5), (.5, -1.6, 1.5), (.5, -1, 1.25), (-.5, -1, 1.25)], [(0, 1, 2, 3)], HIDE, .08)
            blob((0, -1.35, 1.7), .5, ROUGH)
    for i in range(4):
        cyl((-7 + i * .62, -4.8, .3), (-7 + i * .62, -1.6, .3), .28, WOOD, n=9)
    if lv > 1:
        with Spot(-1, 5, z=0):
            lean_to(6)
        pike(8, -3)
    pike(.6, -4), torch(-1.6, -3.6)


def totem(lv):
    cyl((0, 0, -.2), (0, 0, .3), 7.4, SOIL, 7, 24)
    n = 5 if lv == 1 else 7
    for i in range(n):
        a = pi * (i / (n - 1))
        x, y = cos(a) * 5.4, .6 + sin(a) * 3.8
        totem_pole(x, y, 4 + 2.2 * sin(a) + lv * .7, .45)
    box((0, -.4, .7), (2.6, 1.5, 1.0), ROUGH, bev=.12)  # the stone of offerings
    skull((0, -.8, 1.55), .4)
    for s in (-1, 1):
        firepot(s * 2.7, -2, .9)
        ball((s * .8, -.5, 1.35), .18, BONE, 8, 6)
    if lv > 1:
        with Spot(0, 1, z=0):
            totem_pole(0, 1.2, 10.5, .85)
            fire((0, -2.1, 1.2), .9, 120)
        for i in range(9):
            a = pi + (i + .5) * pi / 9
            box((cos(a) * 6.6, sin(a) * 4.6, .7), (.7, .45, 1.9), ROUGH, (0, 0, a), .08)


BUILDINGS = {
    "den": (DEN[0], DEN[1], 0, (13, 10, 9), 3, den),
    "stone_pit": (31, 29, -14, (16, 11, 6), 2, stone_pit),
    "totem": (-29, 29, 10, (13, 10, 8), 2, totem),
    "run": (26, -2, -8, (17, 11, 5), 2, run),
    "pens": (-26, -1, 8, (16, 12, 6), 3, pens),
}
FOLK = [{"pic": "goatman", "pace": 1.2}, {"pic": "goatling", "pace": 1.4}, {"pic": "goatman", "pace": 1.0}, {"pic": "boar", "pace": .9}, {"pic": "goatling", "pace": 1.2}]
WALKS = [
    {"after": "stone_pit", "at": [(0, 38), (-3, 27), (-14, 18), (-34, 14)]},
    {"after": "pens", "at": [(3, -20), (1, -10), (0, 2), (-10, 6), (-9, 16)]},
    {"after": "pens", "at": [(-16, 9), (0, 5), (14, 8), (30, 14)]},
]
