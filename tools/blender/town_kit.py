"""Arguments, materials and parts for the painted towns: town.py (the renderer) and town_<kind>.py (one faction's town)."""
import argparse
import os
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint  # noqa: E402
import skulls  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("kind")
ap.add_argument("--only", default="")
ap.add_argument("--percent", type=int, default=100)
ap.add_argument("--samples", type=int, default=64)
ap.add_argument("--view", type=int, default=-1)
ap.add_argument("--hour", default="day")
ap.add_argument("--work", default="")
ap.add_argument("--out", default="")
ap.add_argument("--check", action="store_true")
ap.add_argument("--look", default="")
A = ap.parse_args(sys.argv[sys.argv.index("--") + 1:])
KIND = A.kind
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "ui", "town", KIND)
SIZE = (2560, 1440)
HAZE = {"humans": (.30, .33, .36), "dead": (.16, .20, .19), "cult": (.32, .25, .20), "beasts": (.27, .30, .27), "crown": (.36, .33, .28)}[KIND]
S = paint.start(paint.NIGHT or (75, 420, .92, HAZE))
from paint import *  # noqa: E402,F403  (after start: it makes the materials)

# ---- more materials, by faction ----

TINTS = {  # another colour, and another colour of the patches on it, for a material of the Lantern Holds
    "humans": {},
    "crown": {"shingle": ((.21, .082, .045), (.12, .06, .04)), "slate": ((.075, .15, .115), (.05, .095, .075)), "thatch": ((.18, .075, .045), (.11, .06, .04)),
              "ashlar": ((.33, .26, .165), (.21, .165, .105)), "rough stone": ((.225, .175, .115), (.13, .105, .07)), "limewash": ((.52, .45, .34), (.34, .27, .185)),
              "beam": ((.055, .032, .02), None), "mud": ((.17, .125, .08), (.12, .11, .05)), "turf": ((.125, .115, .05), (.16, .13, .07)),
              "paving": ((.25, .205, .145), (.17, .135, .095)), "soil": ((.125, .082, .05), None), "leaf": ((.06, .07, .026), None), "team cloth": ((.50, .29, .03), None)},
    "dead": {"shingle": ((.045, .045, .052), (.03, .045, .038)), "slate": ((.05, .055, .066), (.04, .06, .05)), "thatch": ((.085, .078, .06), (.05, .06, .045)),
             "ashlar": ((.10, .105, .115), (.055, .08, .068)), "rough stone": ((.075, .078, .085), (.045, .065, .05)), "limewash": ((.17, .165, .15), (.09, .10, .085)),
             "beam": ((.035, .028, .026), None), "planks": ((.085, .07, .058), None), "fresh timber": ((.17, .14, .11), None), "mud": ((.06, .058, .055), (.045, .06, .045)),
             "turf": ((.052, .062, .045), (.075, .07, .055)), "paving": ((.105, .11, .115), (.06, .08, .065)), "soil": ((.045, .04, .038), None), "leaf": ((.03, .04, .03), None),
             "canvas": ((.21, .20, .18), None), "team cloth": ((.055, .13, .10), None), "crop": ((.12, .12, .07), None), "straw": ((.18, .16, .11), None)},
    "cult": {"shingle": ((.075, .035, .03), (.04, .035, .035)), "slate": ((.06, .045, .048), (.085, .04, .03)), "thatch": ((.10, .075, .055), (.06, .05, .045)),
             "ashlar": ((.19, .075, .05), (.09, .045, .038)), "rough stone": ((.115, .062, .05), (.06, .045, .04)), "limewash": ((.24, .16, .115), (.12, .075, .06)),
             "beam": ((.04, .025, .02), None), "planks": ((.11, .065, .045), None), "mud": ((.125, .10, .088), (.075, .062, .058)), "turf": ((.115, .10, .065), (.15, .12, .085)),
             "paving": ((.15, .115, .10), (.09, .07, .065)), "soil": ((.075, .06, .055), None), "leaf": ((.10, .07, .035), None), "canvas": ((.34, .24, .17), None),
             "team cloth": ((.20, .018, .014), None)},
    "beasts": {"shingle": ((.10, .075, .045), None), "mud": ((.13, .092, .058), (.07, .085, .035)), "turf": ((.06, .085, .032), (.10, .09, .045)), "paving": ((.15, .115, .08), None),
               "leaf": ((.032, .06, .022), None), "rough stone": ((.13, .13, .115), (.055, .08, .035)), "canvas": ((.27, .19, .115), (.16, .10, .06)), "team cloth": ((.24, .11, .02), None)},
}[KIND]
_mat = mat


def mat(name, col, *a, **k):
    if name in TINTS:
        col, patch = TINTS[name]
        if patch and k.get("blotch"):
            k["blotch"] = (patch, k["blotch"][1])
    return _mat(name, col, *a, **k)


GLOW = (.22, 1, .42) if KIND == "dead" else (1, .47, .16)  # corpse-light

SHINGLE = mat("shingle", (.105, .06, .04), .8, scale=3, var=.5, bump=.9, rows=(.42, .34), blotch=((.06, .065, .035), .5))
SLATE = mat("slate", (.085, .095, .115), .6, scale=3, var=.4, bump=.9, rows=(.4, .3), blotch=((.06, .075, .06), .4))
THATCH = mat("thatch", (.21, .16, .08), .95, scale=5, stretch=(9, .8, 1), var=.5, bump=1.0, blotch=((.10, .09, .05), .5))
ASHLAR = mat("ashlar", (.225, .215, .20), .9, scale=4, var=.35, bump=.9, stones=2.6 if KIND == "cult" else 1.7, blotch=((.12, .13, .10), .25))
ROUGH = mat("rough stone", (.15, .145, .14), .95, scale=3, var=.5, bump=1.2, stones=.55, blotch=((.08, .09, .05), .3))
LIME = mat("limewash", (.40, .345, .265), .95, scale=1.6, var=.35, bump=.4, blotch=((.24, .19, .14), .6))
BEAM = mat("beam", (.062, .036, .022), .8, scale=4, stretch=(5, 5, 1), bump=.6)
PLANK = mat("planks", (.17, .115, .07), .85, scale=4, stretch=(1, 7, 7), var=.4, bump=.6)
FRESH = mat("fresh timber", (.36, .245, .13), .8, scale=4, stretch=(1.5, 1.5, 1.5), var=.3, bump=.4)
MUD = mat("mud", (.125, .095, .066), .85, scale=.9, var=.45, bump=1.0, blotch=((.085, .095, .045), .09))
TURF = mat("turf", (.085, .095, .045), .95, scale=1.4, var=.5, bump=1.0, blotch=((.13, .11, .06), .06))
PAVE = mat("paving", (.20, .185, .165), .6, scale=2, var=.35, bump=1.1, stones=2.6, blotch=((.13, .11, .08), .2))
SOIL = mat("soil", (.095, .062, .04), .95, scale=2.5, var=.5, bump=1.1)
CROP = mat("crop", (.24, .20, .075), .95, scale=6, stretch=(1, 1, .5), var=.5, bump=1.0)
LEAF = mat("leaf", (.05, .07, .028), .95, scale=2.5, var=.6, bump=1.2)
STRAW = mat("straw", (.36, .27, .12), .95, scale=7, stretch=(6, 1, 1), var=.45, bump=.9)
CANVAS = mat("canvas", (.37, .32, .24), .95, scale=2, var=.3, bump=.4)
CLOTH = mat("team cloth", (.045, .08, .20), .9, scale=2, var=.35, bump=.4)
ROPE = mat("rope", (.27, .20, .12), .95, scale=12, var=.4, bump=.6)
WINDOW = mat("window", (.20, .85, .34) if KIND == "dead" else (1, .42, .10), scale=1.2, var=.5, emit=5)
COALS = mat("coals", (.12, 1, .30) if KIND == "dead" else (1, .26, .04), scale=5, var=.8, emit=9)

TOWN = {}          # the land of this faction: town_<kind>.py fills it (mound, edge, soil, grass)
BONE = mat("bone", (.42, .38, .27), .85, scale=6, var=.35, bump=.5)
OLD_BONE = mat("old bone", (.29, .25, .165), .9, scale=5, var=.5, bump=.8, blotch=((.12, .085, .045), .55))
HIDE = mat("hide", (.23, .145, .08), .95, scale=1.3, var=.55, bump=.8, blotch=((.36, .27, .17), .5))
ASH = mat("ash", (.17, .16, .155), .95, scale=3, var=.5, bump=.9)

GROUND = set()     # what a shadow falls on
ROADS = []         # (points, width), for the scene check
PLACES = []        # the objects of everything built in an outermost Spot, for the scene check
MARKS = {"fire": [], "torch": [], "smoke": [], "flag": [], "door": [], "front": [], "yard": []}  # (place, size); the game draws what moves; doors and yards are for the check


# ---- placing ----

class Spot:
    """Everything built inside `with Spot(x, y, turn)` stands there, turned by `turn` degrees."""

    def __init__(self, x, y, turn=0.0, k=1.0, z=None):
        self.m = Matrix.Translation((x, y, land(x, y) if z is None else z)) @ Matrix.Rotation(rad(turn), 4, "Z") @ Matrix.Scale(k, 4)
        self.k = k

    depth = 0

    def __enter__(self):
        Spot.depth += 1
        self.old = len(MADE)
        self.n = {k: len(v) for k, v in MARKS.items()}

    def __exit__(self, *_):
        Spot.depth -= 1
        if not Spot.depth:
            PLACES.append(MADE[self.old:])
        for o in MADE[self.old:]:
            o.matrix_basis = self.m @ o.matrix_basis
        for k, v in MARKS.items():
            v[self.n[k]:] = [(self.m @ p, s * self.k) for p, s in v[self.n[k]:]]


def fire(p, size, e=130, kind="fire"):
    MARKS[kind].append((V(p), size))
    lamp(V(p) + V((0, 0, size)), e * 7, GLOW, .3)


def smoke(p, size=1.0):
    MARKS["smoke"].append((V(p), size))


def pole(p, h, flag=2.6):
    """A flagpole; the game hangs the faction's cloth on it."""
    p = V(p)
    cyl(p, p + V((0, 0, h)), .07, BEAM, .045, 8)
    ball(p + V((0, 0, h)), .11, GOLD)
    MARKS["flag"].append((p + V((0, 0, h - .15)), flag))


# ---- parts of buildings ----

def beam(a, b, t=.2, m=None):
    a, b = V(a), V(b)
    d = b - a
    o = box((a + b) / 2, (t, t, d.length), m or BEAM, bev=0)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = d.to_track_quat("Z", "Y")
    return o


class Face:
    """One upright side of a building: `at(s, out, z)` is a point s along it from the left, `out` in front of it."""

    def __init__(self, p, ang):
        self.p, self.a = V(p), ang
        self.u, self.n = V((cos(ang), sin(ang), 0)), V((sin(ang), -cos(ang), 0))

    def at(self, s, out, z):
        return self.p + self.u * s + self.n * out + V((0, 0, z))

    def box(self, s, out, z, size, m, tilt=0.0):
        return box(self.at(s, out, z), size, m, (0, tilt, self.a), bev=0)

    def window(self, s, z, w=.8, h=1.0, lit=True):
        self.box(s, .02, z, (w, .1, h), WINDOW if lit else DARK)
        for q in (-1, 1):
            self.box(s + q * w / 2, .08, z, (.11, .14, h + .16), BEAM)
            self.box(s, .08, z + q * h / 2, (w + .16, .14, .11), BEAM)
        self.box(s, .08, z, (.05, .1, h), BEAM)
        self.box(s, .08, z, (w, .1, .05), BEAM)

    def slit(self, s, z, h=1.1, lit=False, out=0.0):
        self.box(s, .02 + out, z, (.24, .1, h), WINDOW if lit else DARK)

    def door(self, s, w=1.2, h=2.2, m=None):
        MARKS["door"].append((self.at(s, 0, 0), w))
        MARKS["front"].append((self.at(s, 1, 0), w))
        self.box(s, .03, h / 2, (w, .14, h), m or PLANK)
        for q in (-1, 1):
            self.box(s + q * (w / 2 + .08), .08, h / 2, (.2, .24, h + .1), BEAM)
        self.box(s, .08, h + .08, (w + .4, .26, .22), BEAM)
        for z in (.45, h - .45):
            self.box(s, .12, z, (w * .92, .05, .1), IRON)

    def frame(self, w, h, z0=0.0, lit=.55, door=None, windows=True):
        """Posts, rails and braces of a timbered floor, windows between them."""
        n = max(2, round(w / 1.55))
        b = w / n
        for i in range(n + 1):
            self.box(min(max(i * b, .1), w - .1), .05, z0 + h / 2, (.2, .16, h), BEAM)
        for z in (.1, h * .36, h - .1):
            self.box(w / 2, .06, z0 + z, (w, .16, .19), BEAM)
        for i in range(n):
            c = (i + .5) * b
            if door is not None and i == door % n:
                Face(self.at(0, 0, z0), self.a).door(c, min(1.15, b * .8), h * .74)
            elif i in (0, n - 1) and n > 2:
                self.box(c, .045, z0 + h * .66, (.16, .13, h * .72), BEAM, (.72 if i else -.72))
            elif windows and (i + n) % 2 == 0:
                self.window(c, z0 + h * .66, b * .55, h * .36, R.random() < lit)


def faces(w, d, z=0.0, y=0.0):
    """Front, right and left side of a body w wide and d deep round the origin."""
    return [(Face((-w / 2, y - d / 2, z), 0), w), (Face((w / 2, y - d / 2, z), pi / 2), d), (Face((-w / 2, y + d / 2, z), -pi / 2), d)]


def gable(w, d, z, rise, m, wall, over=.55, y=0.0, frame=True, ridge=None):
    """A pitched roof with its ridge along x; returns the height of the ridge."""
    a = atan2(rise, d / 2)
    run = (d / 2 + over) / cos(a)
    for s in (-1, 1):
        mid = V((0, y + s * (d / 2 + over) / 2, z + rise - tan(a) * (d / 2 + over) / 2 + .1))
        box(mid, (w + 2 * over, run, .2), m, (-s * a, 0, 0), bev=0)
        for e in (-1, 1):  # barge boards
            box(mid + V((e * (w / 2 + over), 0, .02)), (.12, run + .1, .32), BEAM, (-s * a, 0, 0), bev=0)
    box((0, y, z + rise + .22), (w + 2 * over + .1, .3, .22), ridge or BEAM, bev=0)
    for e in (-1, 1):
        x = e * w / 2
        mesh([(x - .1, y - d / 2, z), (x - .1, y + d / 2, z), (x - .1, y, z + rise), (x + .1, y - d / 2, z), (x + .1, y + d / 2, z), (x + .1, y, z + rise)],
             [(0, 2, 1), (3, 4, 5), (0, 3, 5, 2), (1, 2, 5, 4), (0, 1, 4, 3)], wall, smooth=False)
        if frame:
            for q in (-.5, 0, .5):
                beam((x + e * .1, y + q * d / 2, z), (x + e * .1, y + q * d / 2, z + rise * (1 - abs(q))), .16)
            beam((x + e * .12, y - d / 4, z + rise / 2), (x + e * .12, y + d / 4, z + rise / 2), .16)
    return z + rise


def chimney(x, y, z0, z1, w=.9, m=None, size=1.0):
    box((x, y, (z0 + z1) / 2), (w, w, z1 - z0), m or ROUGH, bev=0)
    box((x, y, z1), (w * 1.25, w * 1.25, .25), m or ROUGH, bev=0)
    box((x, y, z1 + .15), (w * .6, w * .6, .1), DARK, bev=0)
    smoke((x, y, z1 + .3), size)


def house(w, d, floors=1, h=2.9, rise=None, base=None, wall=None, roof=None, door=1, lit=.55, jut=.3, chim=None, frame=True):
    """A gabled house, its long side to the front. `base`: the material of a stone ground floor."""
    wall, roof = wall or LIME, roof or SHINGLE
    z = 0.0
    box((0, 0, .1), (w + .4, d + .4, .5), ROUGH, bev=0)
    for f in range(floors):
        ww, dd = w + 2 * jut * f, d + 2 * jut * f
        stone = base and f == 0
        box((0, 0, z + h / 2), (ww, dd, h), base if stone else wall, bev=0)
        for i, (fc, lw) in enumerate(faces(ww, dd, z)):
            if stone:
                n = max(1, round(lw / 3))
                for k in range(n):
                    if i == 0 and door is not None and k == door % n:
                        fc.door((k + .5) * lw / n, 1.3, 2.2)
                    else:
                        fc.window((k + .5) * lw / n, h * .6, .7, .9, R.random() < lit)
            elif frame:
                fc.frame(lw, h, 0, lit, door if i == 0 and f == 0 else None)
            else:  # bare walls have a door and windows too
                n = max(1, round(lw / 2.4))
                for k in range(n):
                    if i == 0 and f == 0 and door is not None and k == door % n:
                        fc.door((k + .5) * lw / n, 1.3, 2.2)
                    else:
                        fc.window((k + .5) * lw / n, h * .58, .75, 1, R.random() < lit)
        if f:
            for k in range(int(ww / .9)):  # joist ends under the floor that juts out
                box((-ww / 2 + .45 + k * .9, -dd / 2 + .1, z - .06), (.18, .5, .2), BEAM, bev=0)
        z += h
    ww, dd = w + 2 * jut * (floors - 1), d + 2 * jut * (floors - 1)
    top = gable(ww, dd, z, rise or dd * .52, roof, wall, frame=frame)
    if chim is not None:
        chimney(chim * ww / 2, dd * .18, z, top + .9)
    return top


def merlons(w, d, z, m, step=1.5, size=(.85, .5, .9)):
    for s in (-1, 1):
        for i in range(max(2, round(w / step))):
            x = -w / 2 + (i + .5) * w / max(2, round(w / step))
            box((x, s * (d / 2 - size[1] / 2), z + size[2] / 2), size, m, bev=.05)
        for i in range(max(2, round(d / step))):
            y = -d / 2 + (i + .5) * d / max(2, round(d / step))
            box((s * (w / 2 - size[1] / 2), y, z + size[2] / 2), (size[1], size[0], size[2]), m, bev=.05)


def tower(w, h, m=None, slits=3, crown=True, roof=None, lit=.3, d=None):
    """A square tower with a jutting crown; `roof`: a steep pointed roof of that material on it. Returns its top."""
    m, d = m or ASHLAR, d or w
    mesh([(q * a * w / 2, r * a * d / 2, z) for a, z in ((1.12, -1), (1.12, .6), (1, 1.6), (.97, h)) for q, r in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
         [(i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k) for i in range(3) for k in range(4)] + [(12, 13, 14, 15)], m, smooth=False)
    for fc, lw in faces(w, d):
        for i in range(slits):
            z = 2.8 + i * (h - 4) / max(1, slits - 1) if slits > 1 else h * .6
            fc.slit(lw * (.5 + .22 * (-1) ** i * (i % 3 > 0)), z, lit=R.random() < lit, out=-.015 * lw * max(0, z - 1.6) / (h - 1.6))  # the wall leans in
        if crown:
            for i in range(round(lw / 1.1)):
                fc.box((i + .5) * lw / round(lw / 1.1), .25, h - .35, (.4, .6, .7), m)
    if crown:
        box((0, 0, h + .3), (w + 1.1, d + 1.1, .6), m, bev=.05)
        merlons(w + 1.1, d + 1.1, h + .6, m)
    if roof:
        k, z = w * .42, h + (.6 if crown else 0)
        box((0, 0, z + .7), (2 * k, 2 * k * d / w, 1.4), m, bev=0)
        mesh([(q * k * 1.25, r * k * 1.25 * d / w, z + 1.3) for q, r in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(0, 0, z + 1.3 + w * 1.1)],
             [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], roof, smooth=False)
        return z + 1.3 + w * 1.1
    return h + .6


def wall_between(a, b, h, m, walk=True, stairs=()):
    """A stretch of town wall from a to b, the town on its right hand. `stairs`: how far along it a flight leads up to the walk."""
    a, b = V((*a, 0)), V((*b, 0))
    u, length = (b - a).normalized(), (b - a).length
    n = max(1, round(length / 7))
    bay = length / n
    top = lambda k: min(land(*(a + u * bay * q).xy) for q in (k, k + 1)) + h
    with Spot(a.x, a.y, degrees(atan2(u.y, u.x)), z=0):
        for k in range(n):
            x, t = k * bay, top(k)
            box((x + bay / 2, 0, t - h / 2 - 1), (bay + .05, 2.6, h + 2), m, bev=0)
            c = round(bay / 1.6)
            for i in range(c):
                box((x + (i + .5) * bay / c, 1.05, t + .5), (.95, .5, 1.0), m, bev=.05)
            if walk:  # the walk behind the battlements on the town's side: posts carry it and its rail
                box((x + bay / 2, -1.9, t - .9), (bay + .05, 1.5, .18), PLANK, bev=0)
                for i in range(4):
                    q = x + (i + .5) * bay / 4
                    beam((q, -2.5, t - h - .3), (q, -2.5, t + .2), .2)
                    beam((q, -2.5, t - 2.2), (q, -1.3, t - 1), .14)
                    if not any(abs(q + bay / 8 - s) < 1.2 for s in stairs):
                        for z in (-.3, .12):
                            beam((q, -2.5, t + z), (min(q + bay / 4, length), -2.5, t + (z if i < 3 or k == n - 1 else top(k + 1) - t + z)), .1)
        for s in stairs if walk else ():
            t = top(int(s / bay))
            z0, z1 = t - h, t - .84
            c = round((z1 - z0) / .3)
            foot = s - c * .34
            for i in range(c):
                box((foot + (i + .5) * .34, -3.2, z0 + (i + 1) * (z1 - z0) / c - .06), (.42, 1.1, .12), PLANK, bev=0)
            for y in (-2.75, -3.65):
                beam((foot, y, z0 - .1), (s, y, z1 - .2), .22)
            for i in range(0, c + 1, 4):
                z = z0 + i * (z1 - z0) / c
                beam((foot + i * .34, -3.7, z0 - .3), (foot + i * .34, -3.7, z + 1), .13)
            beam((foot, -3.7, z0 + .95), (s, -3.7, z1 + .95), .1)


def wall_run(x0, x1, y, h, m, walk=True, stairs=()):
    wall_between((x0, y), (x1, y), h, m, walk, stairs)


def gate(w, spring, wide, top, deep, m, ring=None, swing=100, arched=False):
    """A town gate one can see and walk through: an arched passage w wide in a block `wide` x `deep`, its two leaves open to the town
    by `swing` degrees; `arched`: the leaves reach up to the arch instead of ending where it springs."""
    MARKS["door"].append((V((0, -deep / 2, 0)), w))
    MARKS["front"].append((V((0, -deep / 2 - 1, 0)), w))
    for s in (-1, 1):
        q = (wide - w) / 2
        box((s * (w + q) / 2, 0, top / 2 - .5), (q, deep, top + 1), m, bev=0)
        with Spot(s * w / 2, -deep / 2 - .15, s * swing, z=0):  # the leaf, hung on the side of the passage
            r = w / 2
            if arched:
                top_of = lambda u: spring + (r * r - (r - u) ** 2) ** .5
                plate([(0, .08), (-s * r, .08)] + [(-s * r * i / 10, top_of(r * i / 10)) for i in range(10, -1, -1)], (0, 0, 0), .16, PLANK)
                for i in range(1, 5):  # the joints between the planks
                    u = r * i / 5
                    box((-s * u, 0, top_of(u) / 2), (.025, .2, top_of(u) - .1), DARK, bev=0)
                for z in (.45, 1.6, spring - .1):
                    box((-s * r / 2, 0, z), (r + .05, .24, .15), IRON, bev=0)
                    for k in range(5):
                        rivet(V((-s * r * (k + .5) / 5, -.12, z)), .035, IRON)
            else:
                box((-s * w / 4, 0, spring / 2 + .1), (w / 2, .16, spring), PLANK, bev=0)
                for z in (.5, spring - .4):
                    box((-s * w / 4, 0, z), (w / 2 + .05, .22, .16), IRON, bev=0)
    n = 12
    arc = [(cos(pi * i / n) * w / 2, spring + sin(pi * i / n) * w / 2) for i in range(n + 1)]
    v = [(x, y, z) for y in (-deep / 2, deep / 2) for x, z in arc + [(x, top) for x, _ in arc]]
    k, e = 2 * (n + 1), n + 1
    mesh(v, [f for i in range(n) for f in ((i, i + 1, e + i + 1, e + i), (k + i, k + e + i, k + e + i + 1, k + i + 1), (i, k + i, k + i + 1, i + 1), (e + i, e + i + 1, k + e + i + 1, k + e + i))], m, smooth=False)
    for y in (-deep / 2, deep / 2):  # the cut stones round the arch
        for i in range(n):
            a = pi * (i + .5) / n
            box((cos(a) * (w / 2 + .2), y, spring + sin(a) * (w / 2 + .2)), (.6, .3, (w / 2 + .5) * pi / n), ring or ASHLAR, (0, -a, 0), .03)
        for s in (-1, 1):
            box((s * (w / 2 + .2), y, spring / 2), (.6, .3, spring), ring or ASHLAR, bev=.03)


# ---- small things ----

def fence(pts, h=1.1, rails=2):
    for a, b in zip(pts, pts[1:]):
        a, b = V((*a, 0)), V((*b, 0))
        n = max(1, round((b - a).length / 1.6))
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            cyl(p, p + V((R.uniform(-.05, .05), R.uniform(-.05, .05), h * R.uniform(.92, 1.12))), .07, PLANK, .06, 6)
        for k in range(rails):
            z = V((0, 0, h * (.4 + .42 * k)))
            beam(a + z, b + z, .09, PLANK)


def keg(x, y, h=.95, r=.34):
    cyl((x, y, 0), (x, y, h / 2), r * .85, WOOD, r, 12)
    cyl((x, y, h / 2), (x, y, h), r, WOOD, r * .85, 12)
    for z in (.22, .78):
        cyl((x, y, z * h - .03), (x, y, z * h + .03), r * 1.0, IRON, n=12)


def chest(x, y, s, a=0.0):
    box((x, y, s / 2), (s, s, s), PLANK, (0, 0, a), .03)
    for q in (-1, 1):
        box((x, y, s / 2 + q * s * .42), (s * 1.06, s * 1.06, s * .13), BEAM, (0, 0, a), 0)


def hay(x, y, r=1.1, h=1.4):
    cyl((x, y, 0), (x, y, h * .55), r, STRAW, r * .92, 12)
    cyl((x, y, h * .55), (x, y, h), r * .92, STRAW, r * .15, 12)


def wheel(p, r, m=None):
    p = V(p)
    ring(p, r, r * .1, m or BEAM, (0, pi / 2, 0))
    for i in range(4):
        a = i * pi / 4
        beam(p - V((0, cos(a), sin(a))) * r, p + V((0, cos(a), sin(a))) * r, .07)


def axle(y, half, r, z=None):
    """Two wheels and the axle that joins them."""
    z = z or r
    beam((-half - .12, y, z), (half + .12, y, z), .16)
    for s in (-1, 1):
        wheel((s * half, y, z), r)


def cart(load=None):
    """A two-wheeled cart, its shafts to the front."""
    box((0, 0, .85), (1.5, 2.4, .12), PLANK, bev=0)
    beam((-1.0, .1, .7), (1.0, .1, .7), .18)
    for s in (-1, 1):
        box((s * .75, 0, 1.12), (.08, 2.4, .45), PLANK, bev=0)
        wheel((s * .92, .1, .62), .62)
        beam((s * .5, -1.2, .82), (s * .4, -3, .35), .1)
    if load == "hay":
        for i in range(5):
            ball((R.uniform(-.4, .4), R.uniform(-.8, .8), 1.25 + R.uniform(0, .3)), .55, STRAW)
    elif load:
        for x, y in ((-.35, -.6), (.35, -.5), (-.3, .3), (.35, .45)):
            keg(x, y, 1.7, .3)


def stall(m, goods=0):
    for x in (-1.3, 1.3):
        for y, h in ((-.9, 2.1), (.9, 2.6)):
            beam((x, y, 0), (x, y, h), .1)
    n = 7
    for i in range(n):  # striped awning
        box((-1.5 + (i + .5) * 3 / n, 0, 2.42), (3 / n, 2.3, .06), m if i % 2 else CANVAS, (atan2(.5, 1.8), 0, 0), bev=0)
        box((-1.5 + (i + .5) * 3 / n, -1.13, 1.96), (3 / n, .05, .3), m if i % 2 else CANVAS, bev=0)
    box((0, -.35, .85), (2.6, .9, .1), PLANK, bev=0)
    box((0, -.75, .42), (2.6, .08, .8), PLANK, bev=0)
    for i in range(9):
        q = V((-1.05 + (i % 5) * .5, -.5 + (i // 5) * .35, 1.0))
        if goods == 0:
            ball(q, .13, RED if i % 2 else GOLD)
        elif goods == 1:
            box(q, (.36, .25, .2), CANVAS if i % 2 else BLUE, bev=.03)
        else:
            cyl(q - V((0, 0, .08)), q + V((0, 0, .2)), .12, ROOF if i % 2 else LEATHER, .08, 8)


def well():
    cyl((0, 0, -.2), (0, 0, .95), 1.1, ROUGH, n=16)
    cyl((0, 0, .9), (0, 0, .97), .85, DARK, n=16)
    for s in (-1, 1):
        beam((s * 1.1, 0, 0), (s * 1.1, 0, 2.6), .16)
    cyl((-1.1, 0, 2.1), (1.1, 0, 2.1), .1, WOOD, n=8)
    with Spot(0, 0, z=0):
        gable(2.4, 1.8, 2.55, .8, SHINGLE, PLANK, .2, frame=False)


def torch(x, y, h=2.2):
    cyl((x, y, 0), (x, y, h), .06, BEAM, n=6)
    cyl((x, y, h - .12), (x, y, h + .12), .1, IRON, .17, 8)
    fire((x, y, h + .1), .36, 70, "torch")  # out by day


def firepot(x, y, k=1.0):
    for a in (0, 2.1, 4.2):
        cyl((x + cos(a) * .42 * k, y + sin(a) * .42 * k, 0), (x + cos(a) * .2 * k, y + sin(a) * .2 * k, .9 * k), .035 * k, IRON, n=6)
    cyl((x, y, .8 * k), (x, y, 1.2 * k), .24 * k, IRON, .42 * k, 12)
    cyl((x, y, 1.12 * k), (x, y, 1.24 * k), .36 * k, COALS, .3 * k, 10)
    fire((x, y, 1.2 * k), .7 * k, 150 * k)


def straw_man(x, y):
    cyl((x, y, 0), (x, y, 1.9), .06, BEAM, n=6)
    beam((x - .6, y, 1.4), (x + .6, y, 1.4), .08)
    cyl((x, y, .8), (x, y, 1.5), .24, STRAW, .27, 10)
    ball((x, y, 1.75), .17, CANVAS)


def spears(x, y, w=2.2):
    for s in (-1, 1):
        beam((x + s * w / 2, y, 0), (x + s * w / 2, y, 1.2), .1)
    beam((x - w / 2, y, 1.1), (x + w / 2, y, 1.1), .08)
    for i in range(6):
        q = x - w / 2 + (i + .5) * w / 6
        cyl((q, y - .35, 0), (q, y + .1, 2.3), .025, PLANK, n=5)
        cyl((q, y + .1, 2.3), (q, y + .16, 2.65), .06, STEEL, .005, 5)


def tree(x, y, h, leaves=True):
    with Spot(x, y):
        def branch(a, d, l, r, deep):
            b = a + d * l
            cyl(a, b, r, WOOD, r * .62, 6)
            if deep == 0 and leaves:
                blob(b, l * R.uniform(.9, 1.4), LEAF)
            for _ in range(3) if deep else ():
                turn = V((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-.05, .7)))
                branch(b, (d + turn * .8).normalized(), l * R.uniform(.6, .8), r * .6, deep - 1)
        branch(V((0, 0, -.2)), V((R.uniform(-.1, .1), 0, 1)).normalized(), h * .34, h * .035, 2 if leaves else 3)


def blob(p, r, m):
    """A rough lump: leaves, a rock, a heap."""
    n, k = 9, 6
    v = [V(p) + V((cos(2 * pi * i / n) * sin(pi * j / k), sin(2 * pi * i / n) * sin(pi * j / k), cos(pi * j / k) * .85)) * r * R.uniform(.78, 1.15) for j in range(k + 1) for i in range(n)]
    return mesh(v, [(j * n + i, j * n + (i + 1) % n, j * n + n + (i + 1) % n, j * n + n + i) for j in range(k) for i in range(n)], m, smooth=False)


# ---- land ----

def smooth(a, b, x):
    t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def land(x, y):
    t = TOWN
    z = .12 * sin(x * .31 + y * .17) + .08 * sin(x * .13 - y * .41)
    kx, ky, r, h = t["mound"]
    z += h * (1 - smooth(r * .55, r * 1.35, ((x - kx) ** 2 + (y - ky) ** 2 * 1.2) ** .5))
    far = smooth(t["edge"], t["edge"] + 90, y)
    return z + far * (6 + 7 * sin(x * .021 + 1.3) + 5 * sin(x * .047 + y * .02)) + smooth(t["edge"] + 60, 420, y) * (26 + 10 * sin(x * .012 + 2))


def ground():
    ys = [-32 + i * 1.5 for i in range(80)]
    while ys[-1] < 520:
        ys.append(ys[-1] * 1.05 + 1)
    n = 121
    v = []
    for y in ys:
        half = 44 + max(0, y + 32) * .74
        v += [(-half + 2 * half * i / (n - 1), y, land(-half + 2 * half * i / (n - 1), y)) for i in range(n)]
    quads = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(len(ys) - 1) for i in range(n - 1)]
    town = [q for q in quads if ys[q[0] // n] < TOWN["edge"] + 4]
    GROUND.add(mesh(v, town, TOWN["soil"]))
    GROUND.add(mesh(v, [q for q in quads if ys[q[0] // n] >= TOWN["edge"] + 4], TOWN["grass"]))


def curve(pts, step=1.2):
    """A smooth line through the points."""
    p = [V(q).to_2d() for q in pts]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        n = max(2, int((c - b).length / step))
        for i in range(n):
            t = i / n
            out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [p[-2]]


def road(pts, w, m=None):
    """A road over the land; a path of another material lies a little lower, so that the paving goes over it where they meet."""
    line = curve(pts)
    ROADS.append((line, w))
    v = []
    side = (-1, -.7, -.35, 0, .35, .7, 1)
    for i, p in enumerate(line):
        d = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
        nrm = V((d.y, -d.x))
        for q in side:
            e = p + nrm * q * w / 2 * (1 + .1 * sin(i * 1.7 + q))
            v.append((e.x, e.y, land(e.x, e.y) + (-.12 if abs(q) == 1 else .045 if m else .07)))
    k = len(side)
    GROUND.add(mesh(v, [(j * k + i, j * k + i + 1, (j + 1) * k + i + 1, (j + 1) * k + i) for j in range(len(line) - 1) for i in range(k - 1)], m or PAVE))


def yard(w, d, m, z=.2):
    """The trodden ground of a building's plot: an uneven patch laid on the land."""
    for q, r in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        MARKS["yard"].append((V((q * w / 2, r * d / 2, 0)), 0))
    n = 28
    rim = [(cos(2 * pi * i / n), sin(2 * pi * i / n)) for i in range(n)]
    sq = [(max(-1, min(1, c * 1.35)) * w / 2 * R.uniform(.97, 1.05), max(-1, min(1, s * 1.35)) * d / 2 * R.uniform(.97, 1.05)) for c, s in rim]
    o = mesh([(0, 0, z)] + [(x * .85, y * .85, z) for x, y in sq] + [(x, y, -.3) for x, y in sq],
             [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)] + [(1 + i, 1 + n + i, 1 + n + (i + 1) % n, 1 + (i + 1) % n) for i in range(n)], m)
    return o


def ram(m=None, cover=None, head=None):
    """A log on ropes under the roof of a cart, its head to the front. `head`: what is built there instead of the iron."""
    m = m or FRESH
    for y in (-1.5, 1.5):
        axle(y, 1.3, .5)
        for s in (-1, 1):
            beam((s * 1.05, y, .6), (0, y, 2.75), .18, m)
    for s in (-1, 1):
        beam((s * 1.05, -2.2, .66), (s * 1.05, 2.2, .66), .22, m)
        box((s * .43, 0, 2.1), (.1, 4.6, 1.75), cover or HIDE, (0, -s * atan2(1.05, 2.15), 0), 0)
    beam((0, -2.35, 2.8), (0, 2.35, 2.8), .2, m)
    cyl((0, -3.1, 1.3), (0, 2.2, 1.3), .27, WOOD, n=10)
    if head:
        head()
    else:
        cyl((0, -3.5, 1.3), (0, -3.0, 1.3), .2, IRON, .33, 10)
    for y in (-1.2, 1.2):
        beam((0, y, 1.4), (0, y, 2.75), .06, ROPE)


def thrower(m=None, arm=None):
    """A stone thrower: the weight hangs on the short end of its arm, the sling on the long one."""
    m = m or FRESH
    for y in (-1.7, 1.7):
        axle(y, 1.45, .6)
    for s in (-1, 1):
        beam((s * 1.0, -2.6, .72), (s * 1.0, 2.6, .72), .28, m)
        beam((s * 1.0, -1.4, .72), (s * 1.0, 0, 3.5), .22, m)
        beam((s * 1.0, 1.4, .72), (s * 1.0, 0, 3.5), .22, m)
    for y in (-2.5, 2.5):
        beam((-1.1, y, .72), (1.1, y, .72), .24, m)
    beam((-1.25, 0, 3.45), (1.25, 0, 3.45), .24, m)
    beam((0, 1.0, 2.35), (0, -2.7, 6.5), .24, arm or WOOD)
    box((0, 1.05, 1.75), (1.2, .9, 1.1), PLANK, bev=0)
    for z in (1.4, 2.1):
        box((0, 1.05, z), (1.28, .98, .12), IRON, bev=0)
    beam((0, -2.7, 6.5), (0, -2.9, 3.6), .05, ROPE)
    ball((0, -2.9, 3.5), .2, LEATHER)


# ---- what stands on a plot before and while something is built ----

def plot(w, d):
    yard(w, d, SOIL)
    c = [(-w / 2 + .6, -d / 2 + .6), (w / 2 - .6, -d / 2 + .6), (w / 2 - .6, d / 2 - .6), (-w / 2 + .6, d / 2 - .6)]
    for i, p in enumerate(c):
        q = c[(i + 1) % 4]
        cyl((*p, -.2), (*p, 1.2), .08, FRESH, .06, 6)
        tube([(p[0] + (q[0] - p[0]) * t / 6, p[1] + (q[1] - p[1]) * t / 6, .95 - .3 * sin(pi * t / 6)) for t in range(7)], .025, ROPE, False)
    for i in range(7):
        box((-w * .22 + R.uniform(-.1, .1), d * .1 + (i % 4) * .32, .2 + (i // 4) * .14), (3.0, .28, .12), FRESH, (0, 0, R.uniform(-.05, .05)), 0)
    for i in range(9):
        blob((w * .2 + R.uniform(-.9, .9), R.uniform(-.7, .7), .25), R.uniform(.25, .45), ROUGH)


def scaffold(w, d, h):
    """Poles, decks and ladders round the front and the two sides."""
    lifts = max(1, round(h / 2.3))
    for fc, lw in faces(w + 1.6, d + 1.6):
        n = max(2, round(lw / 2.4))
        for i in range(n + 1):
            for out in (.1, 1.2):
                cyl(fc.at(lw * i / n, out, -.2), fc.at(lw * i / n, out, lifts * 2.3 + 1.1), .06, FRESH, .05, 6)
        for k in range(1, lifts + 1):
            z = k * 2.3
            fc.box(lw / 2, .65, z, (lw + .3, 1.05, .08), PLANK)
            for out in (.1, 1.2):
                beam(fc.at(-.3, out, z - .1), fc.at(lw + .3, out, z - .1), .09, FRESH)
            beam(fc.at(-.2, 1.2, z + .95), fc.at(lw + .2, 1.2, z + .95), .07, FRESH)
        for i in range(n):
            if i % 2 == 0:
                beam(fc.at(lw * i / n, 1.27, 0), fc.at(lw * (i + 1) / n, 1.27, 2.3 * lifts), .07, FRESH)
        for k in range(lifts):
            s = lw * (.3 if k % 2 else .62)
            for q in (-.22, .22):
                beam(fc.at(s + q, 1.5, k * 2.3), fc.at(s + q + .5, .75, k * 2.3 + 2.9), .06, FRESH)
            for r in range(7):
                a = fc.at(s - .22, 1.5, k * 2.3).lerp(fc.at(s + .28, .75, k * 2.3 + 2.9), (r + .5) / 7)
                beam(a, a + fc.u * .44, .045, FRESH)


# ---- larger parts that more than one town has ----

def tree_far(x, y, h):
    z = land(x, y)
    cyl((x, y, z - 1), (x, y, z + h * .5), .3, WOOD, .15, 5)
    for k in range(3):
        cyl((x, y, z + h * (.22 + k * .24)), (x, y, z + h * (.62 + k * .2)), h * (.2 - k * .045), LEAF, .05, 7)


def arch(x, y, w, h):
    """A dark gateway with a round stone arch, its front at y."""
    MARKS["door"].append((V((x, y, 0)), w))
    MARKS["front"].append((V((x, y - 1, 0)), w))
    box((x, y + .55, h / 2), (w, .5, h), DARK, bev=0)
    for s in (-1, 1):
        box((x + s * (w / 2 + .25), y + .25, h / 2), (.55, .8, h), ASHLAR, bev=.04)
    n = 9
    for i in range(n):
        a = pi * (i + .5) / n
        box((x + cos(a) * (w / 2 + .25), y + .25, h + sin(a) * (w / 2 + .25)), (.62, .8, .55), ASHLAR, (0, -a + pi / 2, 0), .04)
    cyl((x, y + .8, h), (x, y + .35, h), w / 2, DARK, n=20)


def hang(x, y, z, w, h):
    """A long cloth in the faction's colour down a wall."""
    plate([(-w / 2, 0), (w / 2, 0), (w / 2, -h), (0, -h - w * .5), (-w / 2, -h)], (x, y, z), .05, CLOTH, 0)
    cyl((x - w * .62, y, z), (x + w * .62, y, z), .06, BEAM, n=6)
    for s in (-1, 1):  # brackets into the wall
        beam((x + s * w * .56, y, z), (x + s * w * .56, y + .5, z), .08)


def shed(w, d, n, roof=None):
    """An open-fronted row of `n` bays: stalls, a workshop."""
    for i in range(n + 1):
        beam((-w / 2 + i * w / n, -d / 2, 0), (-w / 2 + i * w / n, -d / 2, 2.7), .22)
    box((0, d / 2 - .1, 1.35), (w, .2, 2.7), PLANK, bev=0)
    for s in (-1, 1):
        box((s * (w / 2 - .1), 0, 1.35), (.2, d, 2.7), PLANK, bev=0)
    beam((-w / 2, -d / 2, 2.7), (w / 2, -d / 2, 2.7), .24)
    return gable(w, d, 2.7, d * .5, roof or SHINGLE, PLANK)


def row(spots):
    for x, y, turn, w, d, fl, c in spots:
        with Spot(x, y, turn):
            house(w, d, fl, roof=SLATE if c % 3 == 0 else SHINGLE if c % 3 == 1 else THATCH, base=ROUGH if c % 2 else None, door=c % 4, chim=(-.6, .5, .7)[c % 3], lit=.6)


def bone_head(kind, p, r):
    """One of the shared skulls (skulls.py) at p, `r` times its size, looking to -y: old stained bone, dark in the depths."""
    me = skulls.mesh(kind)
    if not me.materials:
        me.materials.append(OLD_BONE)
        me.materials.append(DARK)
        me.polygons.foreach_set("material_index", [int(skulls.deep(kind, f.center)) for f in me.polygons])
    o = bpy.data.objects.new("skull", me)
    bpy.context.scene.collection.objects.link(o)
    o.location, o.scale = p, (r, r, r)
    MADE.append(o)
    return o


def skull(p, r, turn=0.0):
    """A man's skull that looks to -y."""
    with Spot(p[0], p[1], turn, z=p[2]):
        bone_head("man", (0, 0, 0), r)


def rib(x, y, h, w):
    """A pair of great ribs, bent over a path."""
    for s in (-1, 1):
        p = [V((x + s * w * cos(a * pi / 14) ** .6, y, h * sin(a * pi / 14))) for a in range(0, 7)]
        for i, (a, b) in enumerate(zip(p, p[1:])):
            cyl(a, b, .24 - i * .03, BONE, .21 - i * .03, 8)


def horn(a, d, l, r, m=None):
    """A curved horn from `a` along `d`, bending up."""
    a, d = V(a), V(d).normalized()
    for i in range(5):
        b = a + d * l / 5
        cyl(a, b, r * (1 - i / 5), m or BONE, r * (1 - (i + 1) / 5.2), 8)
        a, d = b, (d + V((0, 0, .32))).normalized()
