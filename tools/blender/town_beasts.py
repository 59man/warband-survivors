"""The Briarhorn Kin's war camp: hide tents and bone in a clearing of the old wood, a great fire in the middle, the den under an ancient tree."""
from town_kit import *  # noqa: F403
from town_kit import TOWN, GROUND

CAMERA = ((0, -62, 27), 12.5, 30)
SUN = (4.2, (1, .84, .62), .12)
SKY = (.46, .56, .56)
EXPOSURE = .1
DEN = (0, 50)
PALE = (52, 49)  # half axes of the palisade round (0, 16)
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
    road([(3, -32), (1, -12), (0, 4), (0, 20), (0, 38), (0, 45)], 6, SOIL)  # up to the den
    road([(-70, 23), (-50, 19), (-28, 14), (0, 10), (28, 14), (50, 20), (72, 25)], 5, SOIL)  # out of the camp on both sides
    road([(-1, -9), (-9, -7.4), (-17, -5.4)], 3, SOIL)  # to the pens
    road([(2, -9), (10, -7.4), (18.5, -5.6)], 3, SOIL)  # to the run
    road([(-26.5, 14), (-27.2, 18), (-27.8, 22.5)], 3, SOIL)  # to the totems
    road([(28, 14), (28.9, 18), (29.6, 24)], 3, SOIL)  # to the stone pit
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
    grown = []
    for i in range(170):  # the wood closes round the clearing
        a, q = R.uniform(0, pi), R.uniform(1.08, 2.6)
        x, y = cos(a) * 62 * q, 18 + sin(a) * 52 * q
        old = i % 4 == 0 and q < 1.7
        h = R.uniform(13, 19) if old else R.uniform(10, 17)
        r = h * (.36 if old else .2)
        if (y > 50 or abs(x) > 52) and abs(y - 23) > r + 4 and all((x - u) ** 2 + (y - v) ** 2 > (r + w) ** 2 for u, v, w in grown):  # not in each other, not on the road
            grown.append((x, y, r))
            (oak if old else tree_far)(x, y, h)
    with Spot(0, 0, z=0):  # the palisade, stake by stake from road to road round the back
        a, last = pi * .055, None
        while a < pi * .945:
            x, y = cos(a) * PALE[0], 16 + sin(a) * PALE[1]
            out = V((cos(a), sin(a), 0))
            foot, top = V((x, y, land(x, y))), 4 + R.uniform(-.5, .5)
            head = foot + out * -.3 + V((0, 0, top))
            cyl(foot - V((0, 0, .5)), head, .3, WOOD, .24, 7)
            cyl(head - V((0, 0, .02)), head + V((0, 0, .9)), .24, WOOD, .02, 7)
            rail = foot - out * .45 + V((0, 0, 2.6))
            if last:
                beam(last, rail, .2, ROPE)
            last = rail
            a += .72 / (V((-sin(a) * PALE[0], cos(a) * PALE[1])).length)
    for x, y, t in ((-8.5, -10, 10), (9.6, -10, -10)):
        with Spot(x, y, t):
            pike(0, 0)
    for x, y in ((-6, 0), (6.4, 0), (-7, 24), (7, 24)):
        with Spot(x, y):
            torch(0, 0, 2.6)


def beast_skull(p, r):
    """The long skull of a bull or a ram, looking to -y; the horns are put on by whoever sets it up."""
    x, y, z = p
    ball(p, r, BONE, 12, 8)
    cyl((x, y - r * .3, z - r * .05), (x, y - r * 1.45, z - r * 1.0), r * .78, BONE, r * .4, 10)
    for s in (-1, 1):
        ball((x + s * r * .56, y - r * .78, z + r * .02), r * .25, DARK, 8, 6)
        ball((x + s * r * .15, y - r * 1.45, z - r * .92), r * .11, DARK, 6, 5)


def tusk(foot, s, h, r):
    """A great tusk set in the ground: it swells outwards (to the side `s`) and its tip comes back."""
    at = lambda t: V(foot) + V((s * 1.3 * sin(pi * t) - s * .9 * t * t, 0, h * t))
    for i in range(8):
        cyl(at(i / 8), at((i + 1) / 8), r * (1 - i / 8.3), BONE, r * (1 - (i + 1) / 8.3), 9)


def pike(x, y, h=4.4):
    cyl((x, y, -1), (x, y, h), .1, WOOD, .07, 7)
    beast_skull((x, y, h + .2), .42)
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
    if door:  # one sees in; a small hearth in the middle, the flap tied back beside the opening
        cyl((0, 0, -.1), (0, 0, .25), .5, ROUGH, .4, 9), cyl((0, 0, .2), (0, 0, .32), .3, COALS, n=9)
        lamp((0, -r * .3, 1.2), 160, GLOW, .3)
        a = -pi / 2 - pi / n
        mesh([(cos(a) * r * 1.03, sin(a) * r * 1.03, 0), (cos(a - .3) * r * 1.1, sin(a - .3) * r * 1.1, .05), (cos(a) * r * .58, sin(a) * r * .58, h * .48)], [(0, 1, 2)], m or HIDE, .06, False)


def lean_to(w):
    """A roof of hides from two forked posts down to the ground behind, open to the front, straw under it."""
    n, k = max(3, round(w / 1.1)), 5
    line = [(-1.6, 2.3), (-.8, 2.05), (0, 1.65), (.8, 1.05), (1.7, -.05)]  # it sags a little
    mesh([(-w / 2 + w * i / n, y, z - .07 * (i % 2)) for y, z in line for i in range(n + 1)],
         [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(k - 1) for i in range(n)], HIDE, .06, False)
    for i in range(3):  # poles under the hides
        x = (i - 1) * (w / 2 - .15)
        beam((x, -1.75, 2.28), (x, 1.75, -.1), .12, WOOD)
    beam((-w / 2 - .25, -1.45, 2.16), (w / 2 + .25, -1.45, 2.16), .14, WOOD)
    for x in (-w / 2 + .1, w / 2 - .1):
        beam((x, -1.45, -.3), (x, -1.45, 2.2), .15, WOOD)
    mesh([(q * (w / 2 - .3), y, z) for y, z in ((-1.1, .05), (-1.0, .22), (.9, .22)) for q in (-1, 1)], [(0, 1, 3, 2), (2, 3, 5, 4)], STRAW, .1, False)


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
    tents([(-25, 47, 3, 0), (25, 47, 2.8, 1), (-41, 39, 3.2, 1), (40, 40, 3, 0), (-45, 5, 2.8, 2)])


def houses_2():
    tents([(-34, 48, 2.6, 2), (34, 48, 2.8, 0), (46, 6, 2.8, 1), (-14, 29, 2, 5), (14, 29, 2.1, 2)])


HOUSES = (houses_1, houses_2)
SQUARES = [((0, 13), 12, 9)]  # centre, half its width and depth, for the scene check
JOINED = [("wall", "towers")]  # built into each other on purpose


def totem_pole(x, y, h, r=.5):
    """Carved faces one over the other; the pole gets thinner, so each face sits on the wood of its own piece."""
    n = int(h / 1.4)
    for i in range(n):
        z, g = i * h / n, r * (1.05 - .3 * i / n)
        cyl((x, y, z), (x, y, z + h / n), g * 1.05, (WOOD, PLANK, RED)[i % 3], g * .95, 9)
        for s in (-1, 1):
            ball((x + s * g * .4, y - g * .85, z + h / n * .62), g * .22, BONE, 8, 6), ball((x + s * g * .4, y - g * 1.04, z + h / n * .62), g * .1, DARK, 6, 5)
        box((x, y - g * .92, z + h / n * .28), (g * .9, g * .3, g * .2), BONE if i % 2 else DARK, bev=0)
    beast_skull((x, y - .1, h + r * .7), r * 1.1)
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
        ball((0, 0, h * .41), 1.75, WOOD)  # the fork
    with Spot(0, 0, z=0):  # the mouth of the den between the roots
        cyl((0, 2.6, 0), (0, 1.4, 0), 3.0, WOOD, 2.8, 16), cyl((0, 1.6, .2), (0, 1.3, .2), 2.1, DARK, n=16)
        for i in range(7):
            a = pi * (.08 + i * .14)
            horn((cos(a) * 2.45, 1.5, sin(a) * 2.45), (cos(a), -.9, sin(a)), 1.6, .2)  # out of the rim
        beast_skull((0, 1.3, 3.4), .95)
        for s in (-1, 1):
            horn((s * .65, 1.3, 3.85), (s, 0, .4), 2.6, .26)
    if lv > 1:
        for s in (-1, 1):
            with Spot(s * 6.4, 1.8, s * -12, z=0):
                tent(2.8, 4.4)
            totem_pole(s * 3.7, -2.4, 4.6, .42)
    if lv > 2:
        for s in (-1, 1):  # a gate of tusks before it, their tips bent over the way
            for i in range(3):
                tusk((s * (2.7 + i * 1.6), -4.6 - i * .2, -.3), s, 5.6 - i, .36)
            pole((s * 8, -2.4, 0), 7.4, 2.8)
    else:
        pole((5.6, -2.6, 0), 6.4, 2.6)
    firepot(-2.4, -3.2), firepot(2.4, -3.2)


def pens(lv):
    with Spot(0, 1, z=0):
        yard(20, 15, SOIL)
    n = 14
    for i in range(n):  # a round fighting pit fenced with stakes
        a = 2 * pi * i / n
        if i not in (10, 11):
            p = V((-2.8 + cos(a) * 4.7, -2.4 + sin(a) * 3.0, 0))
            cyl(p, p + V((cos(a) * .3, sin(a) * .3, 1.7)), .13, WOOD, .03, 6)
            q = V((-2.8 + cos(a + 2 * pi / n) * 4.7, -2.4 + sin(a + 2 * pi / n) * 3.0, 0))
            if i != 9:
                e = a + 2 * pi / n
                beam(p + V((cos(a) * .18, sin(a) * .18, 1)), q + V((cos(e) * .18, sin(e) * .18, 1)), .1, WOOD)  # the stakes lean outwards
    for i in range(lv):
        straw_man(-4.6 + i * 1.7, -2.6 + (i % 2))
    with Spot(6.4, 4.4, -10, z=0):
        tent(2.4 + lv * .2, 3.8 + lv * .3)
    if lv > 1:
        with Spot(-6.4, 4.8, 8, z=0):
            tent(2.6, 3.8, m=CANVAS)
        spears(6.4, -3.2, 2.4)
    if lv > 2:
        with Spot(0, 5.4, z=0):
            tent(3.3, 5.4)
        totem_pole(9, -.6, 5, .45), pike(-8.8, -.6)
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
    back = [(1.7, 4.6), (-5.7, 4.6)] if lv > 1 else [(-2, 4.6), (-2, 4.6)]  # their shelter closes the gap
    fence([(3.4, 1.2), (3.4, 4.6), back[0]], 1.7, 3), fence([back[1], (-8.4, 4.6), (-8.4, -5.2), (3.4, -5.2), (3.4, -1)], 1.7, 3)
    for y in (-1, 1.2):  # the gate of the pen
        beam((3.4, y, -.2), (3.4, y, 2.2), .2, WOOD)
    for z in (.4, .9, 1.4):
        beam((3.4, -1, z), (3.4, 1.2, z), .12, PLANK)
    beam((3.42, -.9, .4), (3.42, 1.1, 1.4), .12, PLANK)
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
        with Spot(2.4, 5.5, z=0):
            lean_to(4.8)
        pike(8, -3)
    pike(.6, -4), torch(-1.6, -3.6)


def totem(lv):
    yard(15, 15, SOIL)
    cyl((0, 0, -.2), (0, 0, .3), 7.4, SOIL, 7, 24)
    n = 5 if lv == 1 else 7
    for i in range(n):
        a = pi * (i / (n - 1))
        x, y = cos(a) * 5.4, .6 + sin(a) * 3.8
        totem_pole(x, y, 4 + 2.2 * sin(a) + lv * .7, .45)
    box((0, -.4, .7), (2.6, 1.5, 1.0), ROUGH, bev=.12)  # the stone of offerings
    beast_skull((0, -.8, 1.55), .4)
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
