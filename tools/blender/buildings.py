"""Renders one picture per town building and level for the town screen: sepia Freestyle ink lines over a light wash,
transparent background, so the drawing sits on the parchment. Writes assets/ui/buildings/<key>_<level>.png, 512 x 512,
for every key in CampaignData.BUILDINGS (and a faction's own buildings, CampaignData.FACTION_BUILDINGS: the Dead's
graveyard) and every level 0 (empty plot: stakes and rope) to its last.

Run:  blender -b -P tools/blender/buildings.py -- [--style humans|dead|beasts|cult] [--only keep,wall] [--samples N] [--size 512]

The shapes are the parts of city.py (keep, tower, wall, gate, barracks, stall) put together, plus a few new parts here
(palisade, yard, weapon racks, hall, plot). Three-quarter view from above, orthographic. All levels of one building share
one frame (scale and centre), so a bigger level is drawn bigger. Workbench engine (flat wash, no textures) plus Freestyle.
Adding a building: write `def <key>(level)` returning its parts, add it to BUILDINGS below (and to CampaignData).
"""
import argparse
import os
import sys
from math import radians as rad

import bpy
from mathutils import Vector as V

sys.dont_write_bytecode = True  # no tools/blender/__pycache__
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import city  # noqa: E402  (the kit: pieces, palette, Kit)

OUT = os.path.join(city.ROOT, "assets", "ui", "buildings")
INK = "#3b2a1a"
WASH = "#f0dfb2"


class WashKit(city.Kit):
    """A Kit whose faces get one material per palette colour: a light sepia wash tinted by that colour."""

    def finish(self):
        idx = [self.names[f[self.cols]] for f in self.bm.faces]
        names = list(self.names)
        ob = super().finish()
        me = ob.data
        me.materials.clear()
        for n in names:
            mat = bpy.data.materials.new(n)
            h = city.PALETTE[n]
            lum = sum(int(h[i:i + 2], 16) for i in (1, 3, 5)) / 765  # 0 black .. 1 white; palette is dark, so 0.1 .. 0.5
            col = tuple(c * min(0.55 + lum * 0.9, 1.0) for c in city.lin(WASH))  # a sepia wash, darker where the colour is
            if n == "team":
                col = city.lin("#a8553f")  # banners: faded blood red
            elif n == "mud":
                col = city.lin("#d2c096")  # the ground a building stands on stays parchment-light
            elif n == "dark":
                col = city.lin("#6a553c")
            mat.diffuse_color = (*col, 1.0)
            me.materials.append(mat)
        for p, n in zip(me.polygons, idx):
            p.material_index = names.index(n)
        return ob


def part(fn, x=0.0, y=0.0, rz=0.0, s=1.0, sx=None, sy=None):
    """Build one kit piece (or any function(m)) as an object, placed on the ground at (x, y), turned rz degrees."""
    m = WashKit("part")
    fn(m)
    ob = m.finish()
    ob.location = (x, y, 0)
    ob.rotation_euler = (0, 0, rad(rz))
    ob.scale = (sx or s, sy or s, s)
    return ob


# ================================================================ new parts
def slab(w, d, col="mud", z=0.1):
    return lambda m: m.box((0, 0, 0), (w, d, z * 2), col)


def stakes(w, d):
    """An empty plot: a mud patch, corner stakes with a rope between them, a pile of stones and a few planks."""
    def f(m):
        m.box((0, 0, 0.0), (w, d, 0.2), "mud")
        pts = [(-w / 2 + 0.6, -d / 2 + 0.6), (w / 2 - 0.6, -d / 2 + 0.6), (w / 2 - 0.6, d / 2 - 0.6), (-w / 2 + 0.6, d / 2 - 0.6)]
        for i, p in enumerate(pts):
            m.box((p[0], p[1], 0.9), (0.3, 0.3, 1.8), "timber_light", taper=0.7)
            q = pts[(i + 1) % 4]
            n = 4
            for k in range(n):  # rope in short straight runs, sagging a little
                a = (p[0] + (q[0] - p[0]) * k / n, p[1] + (q[1] - p[1]) * k / n)
                b = (p[0] + (q[0] - p[0]) * (k + 1) / n, p[1] + (q[1] - p[1]) * (k + 1) / n)
                sag = 0.35 * (1 - abs(2 * (k + 0.5) / n - 1) ** 2)
                ln = ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2) ** 0.5
                ang = 90 if abs(b[0] - a[0]) < 1e-6 else 0
                m.box(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 1.5 - sag), (ln + 0.1, 0.1, 0.1) if ang == 0 else (0.1, ln + 0.1, 0.1), "cloth")
        for (x, y, r) in ((-1.0, 0.4, 20), (0.2, -0.6, 70), (0.9, 0.7, 5)):
            m.box((x, y, 0.4), (0.9, 0.7, 0.5), "stone", rot=(0, 0, r))
        for (x, y, r, ln) in ((-w / 4, -d / 4, 15, 2.4), (-w / 4 + 0.4, -d / 4 + 0.5, 12, 2.4), (w / 5, d / 4, 100, 2.0)):
            m.box((x, y, 0.35), (ln, 0.4, 0.2), "timber", rot=(0, 0, r))
    return f


def palisade(y0, y1, x=0.0, h=4.0, skip=()):
    """A row of pointed logs along Y from y0 to y1 with two lashed rails; `skip` is a list of (a, b) gaps."""
    def f(m):
        y = y0 + 0.3
        while y < y1:
            if not any(a < y < b for a, b in skip):
                hh = h + ((int(y * 7) % 3) - 1) * 0.25
                m.box((x, y, hh / 2), (0.55, 0.55, hh), "timber_light", taper=0.9)
                m.pyramid((x, y, hh), (0.5, 0.5), 0.7, "timber")
            y += 0.62
        for z in (1.2, 2.8):
            for a, b in ((y0, y1),) if not skip else [(y0, skip[0][0]), (skip[0][1], y1)]:
                m.box((x - 0.35, (a + b) / 2, z), (0.18, b - a, 0.2), "timber")
    return f


def fence(w, d, h=1.3):
    """A low timber fence round a yard w by d (a gap in the middle of the -x side)."""
    def f(m):
        n = int(w // 1.5) + 1
        for i in range(n + 1):
            for sy in (-1, 1):
                m.box((-w / 2 + i * w / n, sy * d / 2, h / 2), (0.2, 0.2, h), "timber_light")
        k = int(d // 1.5) + 1
        for i in range(k + 1):
            for sx in (-1, 1):
                if sx == -1 and abs(-d / 2 + i * d / k) < 1.6:
                    continue
                m.box((sx * w / 2, -d / 2 + i * d / k, h / 2), (0.2, 0.2, h), "timber_light")
        for z in (0.5, 1.0):
            for sy in (-1, 1):
                m.box((0, sy * d / 2, z), (w, 0.1, 0.1), "timber")
            m.box((w / 2, 0, z), (0.1, d, 0.1), "timber")
            for a, b in ((-d / 2, -1.6), (1.6, d / 2)):
                m.box((-w / 2, (a + b) / 2, z), (0.1, b - a, 0.1), "timber")
    return f


def rack(m):
    """A weapon rack: frame with a rail, spears and a shield leaning on it."""
    for y in (-1.1, 1.1):
        m.box((0, y, 0.9), (0.2, 0.2, 1.8), "timber")
    m.box((0, 0, 1.3), (0.2, 2.4, 0.15), "timber")
    m.box((0, 0, 0.5), (0.2, 2.4, 0.15), "timber")
    for i, y in enumerate((-0.8, -0.4, 0.0, 0.4, 0.8)):
        m.box((0.1, y, 1.3), (0.1, 0.1, 2.6), "timber_light", rot=(0, 8, 0))
        m.pyramid((0.1 + 0.18, y, 2.6), (0.22, 0.22), 0.45, "iron")
    m.box((-0.2, -1.3, 0.55), (0.15, 0.9, 1.0), "team", rot=(0, -10, 0))


def dummy(m):
    """A training post with a cross bar, a straw sack and a shield."""
    m.box((0, 0, 1.0), (0.3, 0.3, 2.0), "timber", taper=0.85)
    m.box((0, 0, 1.6), (0.2, 1.5, 0.2), "timber")
    m.box((0, 0, 1.2), (0.7, 0.7, 0.9), "thatch", taper=0.8)
    m.box((-0.3, 0.7, 1.5), (0.1, 0.7, 0.7), "team")


def hall(w, d, h=3.2):
    """An open-sided covered market hall: posts, a gable roof, a long table with goods."""
    def f(m):
        m.box((0, 0, 0.0), (w, d, 0.3), "stone_dark")
        for x in (-w / 2 + 0.6, 0.0, w / 2 - 0.6):
            for y in (-d / 2 + 0.6, d / 2 - 0.6):
                m.box((x, y, h / 2 + 0.15), (0.4, 0.4, h), "timber")
        city.gable(m, w / 2, d / 2, h + 0.15, 2.2, 0.5, "tile", x_over=0.5)
        m.box((0, 0, 1.0), (w - 2.0, 1.0, 0.15), "timber_light")
        for x in (-w / 2 + 1.5, w / 2 - 1.5):
            m.box((x, 0, 0.6), (0.2, 0.9, 0.9), "timber")
        for x in (-2.0, -0.5, 1.2):
            m.box((x, 0.1, 1.35), (0.7, 0.6, 0.5), "cloth_dark")
        m.box((0, d / 2 + 0.3, 3.0), (0.2, 0.2, 1.0), "iron")
    return f


def barrels(m):
    for (x, y, r) in ((0, 0, 0.45), (0.9, 0.2, 0.4), (0.4, 0.9, 0.4)):
        m.box((x, y, r + 0.2), (r * 2, r * 2, r * 2 + 0.2), "timber", taper=1.0)
        m.box((x, y, r + 0.2), (r * 2.15, r * 2.15, 0.1), "iron")
    m.box((-0.5, -0.9, 0.35), (0.8, 0.8, 0.7), "timber_light", rot=(0, 0, 30))


# ================================================================ the buildings
def keep(level):
    if level == 0:
        return [part(stakes(14, 14))]
    if level == 1:  # a lone tower with a lean-to hut and a fence yard
        return [part(slab(24, 18), 0, 0), part(city.tower, 4, 0, s=1.7), part(city.house, -5.5, 5, s=0.75),
                part(fence(12, 12), -7, -1.5, s=1)]
    if level == 2:  # the tower with a hall against it
        return [part(slab(28, 20), 0, 0), part(city.tower, 8, 0, s=1.8), part(city.barracks, -3.5, 0, s=0.8),
                part(city.house, -9, -7, s=0.7)]
    ob = [part(slab(34, 34), 0, 0), part(city.keep, 2, 0, s=0.85)]  # a castle: keep inside a curtain wall with towers
    r = 14.0
    for sgn in (-1, 1):  # side walls along X, back wall along Y; the front (-x) has the gate between wall stubs
        for i in range(-3, 4):
            ob.append(part(city.wall, i * 4.0 * 1.0, sgn * r, rz=90))
    for i in range(-3, 4):
        ob.append(part(city.wall, r, i * 4.0))
    for y in (-13, -9, -5, 5, 9, 13):
        ob.append(part(city.wall, -r, y))
    ob.append(part(city.gate, -r, 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            ob.append(part(city.tower, sx * r, sy * r, s=0.9))
    return ob


def barracks(level):
    if level == 0:
        return [part(stakes(12, 8))]
    ob = [part(slab(32, 17), -2, 0), part(city.barracks, 6, 0), part(fence(12, 12), -9, 0)]
    ob += [part(rack, -6, 4.5, rz=0), part(rack, -6, -4.5, rz=0), part(dummy, -11, -2), part(dummy, -11, 2.5)]
    if level >= 2:  # a second wing, a taller banner, more racks
        ob = [part(slab(36, 24), -2, 2), part(city.barracks, 6, 0, sx=1.0), part(city.barracks, 6 - 4.0, -9.5, rz=0, s=1.0),
              part(fence(12, 14), -9, 0), part(rack, -6, 5.5), part(rack, -6, -5.5), part(dummy, -11, -3),
              part(dummy, -11, 3), part(dummy, -8, 0)]
        tall = lambda m: (m.box((0, 0, 4.0), (0.3, 0.3, 8.0), "timber_light"),
                          m.panel(0, [(-0.15, 7.8), (-2.6, 7.8), (-2.6, 3.8), (-1.4, 4.7), (-0.15, 3.8)], 0.08, "team"))
        ob.append(part(tall, -1, 6.5))
    if level == 3:  # veteran halls: a third wing closing the yard, a keep-like tower, more racks, banners and a palisade
        ob += [part(city.barracks, 6, 9.5), part(city.tower, -4.0, -9.5, s=1.1), part(rack, -6, 0), part(dummy, -8, -5.5),
               part(palisade(-12, 12, -15.5)), part(tall, -4, -6.5), part(tall, 2, -6.5)]
    return ob


def market(level):
    if level == 0:
        return [part(stakes(10, 7))]
    if level == 1:
        return [part(city.market), part(barrels, -4, -5.2), part(barrels, 4.5, 5.3, rz=90)]
    ob = [part(slab(26, 20, "stone_wet"), 0, 0), part(hall(11, 6.5), 7, 0)]
    for x in (-2.0, -9.0):
        ob.append(part(lambda m: city.stall(m, 0, 0, 1, ("rust", "cloth")), x, -6.5))
        ob.append(part(lambda m: city.stall(m, 0, 0, -1, ("cloth", "cloth_dark")), x, 6.5))
    ob.append(part(lambda m: city.stall(m, 0, 0, 1, ("cloth_dark", "rust")), 7.5, -7.0))
    ob.append(part(lambda m: city.stall(m, 0, 0, -1, ("rust", "cloth")), 7.5, 7.0))
    ob.append(part(well, -5.5, 0))
    ob += [part(barrels, -11, 0.5), part(barrels, 0.5, -8.5, rz=30)]
    return ob


def well(m):
    from math import cos, pi, sin
    ring = lambda r, z: [V((r * cos(2 * pi * j / 8), r * sin(2 * pi * j / 8), z)) for j in range(8)]
    m.solid([ring(1.2, 0.0), ring(1.2, 1.0)], "stone")
    m.solid([ring(0.8, 1.0), ring(0.8, 1.02)], "dark")
    for s in (-1, 1):
        m.box((0, s * 1.0, 1.6), (0.14, 0.14, 1.6), "timber")
    m.box((0, 0, 2.45), (0.24, 2.3, 0.16), "timber")


def wall(level):
    if level == 0:
        return [part(stakes(6, 22))]
    if level == 1:  # palisade each side of a stone gatehouse, a mud bank at the foot
        ob = [part(city.gate, 0, 0, s=1.0), part(slab(5, 36), 0, 0)]
        ob.append(part(palisade(-17, -3.2, 0.0)))
        ob.append(part(palisade(3.2, 17, 0.0)))
        return ob
    ob = [part(city.gate, 0, 0)]  # stone wall, a gatehouse, a buttress at each end
    for i in range(1, 5):
        for s in (-1, 1):
            ob.append(part(city.wall, 0, s * (2.0 + i * 4.0)))
    for s in (-1, 1):
        ob.append(part(lambda m: m.box((0, 0, 3.4), (3.0, 3.0, 6.8), "stone_dark", taper=0.9), 0, s * 19.5))
    return ob


def towers(level):
    if level == 0:
        return [part(stakes(7, 7), 0, -6), part(stakes(7, 7), 0, 6)]
    if level == 1:  # one tower on a stub of the wall
        ob = [part(city.tower, 0, 0, s=1.5)]
        for s in (-1, 1):
            for i in range(2):
                ob.append(part(city.wall, 0, s * (6.0 + i * 4.0)))
        return ob
    ob = []  # two towers and the wall between them
    for s in (-1, 1):
        ob.append(part(city.tower, 0, s * 9.0, s=1.5))
    for i in range(-1, 2):
        ob.append(part(city.wall, 0, i * 4.0 * 1.0 + 0.0))
    for s in (-1, 1):
        ob.append(part(city.wall, 0, s * 15.0))
    return ob


def range_(level):
    if level == 0:
        return [part(stakes(12, 8))]
    return [part(slab(21, 12), 0, 0), part(city.range_, 3, 0), part(rack, -5, 4.2), part(dummy, -6.5, -2.5)]


def stable(level):
    if level == 0:
        return [part(stakes(12, 8))]
    ob = [part(slab(30, 17), 0, 0), part(city.stable, 4, 0), part(fence(10, 12), -9, 0)]
    if level == 2:  # a second long hall behind it and a taller banner
        ob = [part(slab(32, 27), 0, -4), part(city.stable, 4, 0), part(city.stable, 4, -11, s=0.9),
              part(fence(10, 12), -9, -4)]
    return ob


def smithy(level):
    if level == 0:
        return [part(stakes(10, 7))]
    ob = [part(slab(24, 16), 0, 0), part(city.smithy, 2, 0)]
    if level == 2:  # a second forge shed and stacked ingots and charcoal
        ob = [part(slab(28, 22), 0, -3), part(city.smithy, 2, 0), part(city.smithy, 2, -8.5, s=0.8), part(barrels, -8, 3)]
    return ob


def furrows(w, d):
    def f(m):
        m.box((0, 0, 0.0), (w, d, 0.16), "mud")
        for i in range(int(d // 1.5)):
            m.box((0, -d / 2 + 1.0 + i * 1.5, 0.28), (w - 1, 0.5, 0.26), "thatch")
    return f


def stack(m):
    m.box((0, 0, 0.8), (1.8, 1.8, 1.6), "thatch", taper=0.6)
    m.box((0, 0, 1.7), (1.0, 1.0, 0.6), "thatch", taper=0.4)


def farm(level):
    if level == 0:
        return [part(stakes(12, 8))]
    if level == 1:  # one field and a small barn
        return [part(slab(26, 16), 0, 0), part(city.farm, 5, 0), part(furrows(8, 12), -8, 0), part(stack, -11, 5)]
    if level == 2:  # two fields, the barn, hay
        return [part(slab(30, 26), 0, 0), part(city.farm, 6, 0), part(furrows(8, 12), -8, -5), part(furrows(8, 8), -8, 5),
                part(stack, -11, 6), part(stack, 0, 8)]
    return [part(slab(42, 28), -3, 0), part(city.farm, 7, 0), part(city.farm, 7, -9.5, s=0.8), part(furrows(8, 12), -8, -4),
            part(furrows(8, 8), -8, 6), part(furrows(8, 6), -17, 0), part(stack, -11, 6), part(stack, 0, 8)]


# ---- the sanctum (the Dead's candles and the Humans' lamps are the same house: a chapel yard) and the siege workshop
def chapel(m, long=12.0, wide=7.0, h=4.0, spire=5.0):
    """A stone chapel, ridge along X, door and a round window on the -x gable, a bell tower with a slate spire at the +x end."""
    hx, hy = long / 2, wide / 2
    m.box((0, 0, 0.3), (long, wide, 0.6), "stone_dark")
    m.box((0, 0, 0.6 + h / 2), (long - 0.4, wide - 0.4, h), "stone")
    for x in (-hx + 0.9, -hx / 3, hx / 3):  # buttresses
        for sy in (-1, 1):
            m.box((x, sy * (hy - 0.1), 0.6 + h / 2), (0.7, 0.7, h), "stone_light", taper=0.8)
    for x in (-hx * 0.55, 0.0, hx * 0.45):  # pointed windows
        for sy in (-1, 1):
            y0, y1 = sorted((sy * (hy - 0.25), sy * (hy + 0.05)))
            m.box((x, sy * (hy - 0.15), 2.9), (0.8, 0.14, 1.6), "dark")
            m.prism_y([(x - 0.4, 3.7), (x + 0.4, 3.7), (x, 4.5)], y0, y1, "dark")
    city.gable(m, hx - 0.2, hy - 0.2, 0.6 + h, 3.0, 0.6, "slate", x_over=0.6)
    m.box((-hx - 0.05, 0, 2.0), (0.2, 1.8, 2.8), "timber")                     # door
    m.box((-hx - 0.06, 0, 0.6 + h + 1.3), (0.12, 1.1, 1.1), "dark")             # round window
    tx = hx - 1.4
    m.box((tx, 0, 0.6 + (h + 4.4) / 2), (3.0, 3.0, h + 4.4), "stone_dark")       # bell tower
    for sy in (-1, 1):
        m.box((tx, sy * 1.52, h + 3.4), (0.9, 0.1, 1.4), "dark")
        m.box((tx + sy * 1.52, 0, h + 3.4), (0.1, 0.9, 1.4), "dark")
    m.pyramid((tx, 0, h + 5.0), (3.5, 3.5), spire, "slate")
    m.box((-hx - 0.9, -hy + 0.4, 2.4), (0.14, 0.14, 4.8), "timber_light")          # banner on a pole by the door
    m.panel(-hx - 0.9, [(-hy + 0.33, 4.7), (-hy - 0.95, 4.7), (-hy - 0.95, 3.0), (-hy - 0.3, 3.5), (-hy + 0.33, 3.0)], 0.06, "team")


def gravestone(m):
    m.box((0, 0, 0.5), (0.25, 0.9, 1.0), "stone_light")
    m.box((0, 0, 1.15), (0.25, 0.9, 0.3), "stone_light", taper=0.55)


def barrow(m):
    """A barrow: a long ridge of dark earth with a stone doorway in its -x end and bone spikes along its top."""
    m.prism_x([(-6.6, 0.0), (6.6, 0.0), (0.0, 3.4)], -6.0, 6.0, "mud")
    for x in (-5.0, -1.7, 1.7, 5.0):
        m.box((x, 0, 3.6 - abs(x) * 0.5), (0.4, 0.4, 1.6), "bone", taper=0.25)
    m.box((-6.5, 0, 1.5), (1.2, 3.4, 3.0), "stone_dark")                     # the door frame
    m.box((-7.0, 0, 1.3), (0.8, 2.0, 2.1), "dark")                           # the black doorway
    m.box((-6.4, -1.2, 3.2), (0.5, 1.0, 0.6), "bone", rot=(0, 0, 25))        # a skull above the door


def candle_stand(m):
    """A tall iron stand with a dish and three candles."""
    m.box((0, 0, 0.8), (0.14, 0.14, 1.6), "iron")
    m.box((0, 0, 1.65), (0.9, 0.9, 0.12), "iron")
    for (x, y, hh) in ((0.0, 0.0, 0.9), (0.28, 0.2, 0.6), (-0.25, -0.2, 0.7)):
        m.box((x, y, 1.7 + hh / 2), (0.14, 0.14, hh), "bone")
        m.box((x, y, 1.7 + hh + 0.1), (0.1, 0.1, 0.2), "team")


def skulls(m):
    """A heap of bones and skulls beside the chapel (the Dead's sanctum keeps its dead)."""
    for (x, y, z, r) in ((0, 0, 0.4, 0.5), (0.8, 0.3, 0.35, 0.45), (-0.7, 0.4, 0.35, 0.45), (0.3, -0.7, 0.35, 0.45), (0.1, 0.1, 0.95, 0.42), (0.6, -0.4, 0.8, 0.38)):
        m.box((x, y, z), (r * 1.6, r * 1.5, r * 1.5), "bone", taper=0.75)
    m.box((0.1, -0.1, 1.5), (0.5, 0.3, 0.4), "bone", rot=(0, 0, 20))


def graveyard(level):
    """The Dead's graveyard (phase 8 Part 2 Task 1): a yard of graves round a barrow that grows with its level."""
    if level == 0:
        return [part(stakes(14, 12))]
    if level == 1:  # a fenced corner with three graves and a heap of bones
        return [part(slab(24, 18), 0, 0), part(fence(10, 12), -6, 0), part(gravestone, 3, -5, rz=90, s=1.5),
                part(gravestone, 6, 0, rz=90, s=1.5), part(gravestone, 3, 5, rz=90, s=1.5),
                part(skulls, 7, -6.5, s=1.5)]
    if level == 2:  # two rows of graves, a candle stand and the first barrow
        return [part(slab(34, 26), 0, 0), part(barrow, 6, 0, s=0.65), part(fence(10, 22), -12, 0),
                part(gravestone, -4, -6, rz=90, s=1.6), part(gravestone, -9, -6, rz=90, s=1.6),
                part(gravestone, -4, 6, rz=90, s=1.6), part(gravestone, -9, 6, rz=90, s=1.6),
                part(skulls, -13, -9, s=1.6), part(candle_stand, -13, 9, s=1.8)]
    return [part(slab(42, 30), 0, 0), part(barrow, 9, 0, s=0.8), part(fence(10, 26), -16, 0),
            part(gravestone, -4, -9, rz=90, s=1.7), part(gravestone, -10, -9, rz=90, s=1.7),
            part(gravestone, -4, 9, rz=90, s=1.7), part(gravestone, -10, 9, rz=90, s=1.7),
            part(skulls, -18, -10, s=1.8), part(skulls, -18, 10, s=1.8),
            part(candle_stand, -14, 0, s=1.9), part(candle_stand, 2, 12, s=1.6)]


def ram_frame(m):
    """A ram under a short pitched roof on four wheels: a long log slung beneath it, the iron head sticking out at the -x end."""
    m.box((-0.8, 0, 1.45), (9.0, 0.8, 0.8), "timber_light")
    m.box((-5.6, 0, 1.45), (1.0, 1.15, 1.15), "iron", taper=0.7)
    m.box((-5.0, 0, 1.45), (0.35, 1.25, 1.25), "iron")                         # the iron band behind the head
    for x in (-1.9, 1.9):
        for sy in (-1, 1):
            m.box((x, sy * 1.2, 1.9), (0.25, 0.25, 3.3), "timber")
            m.box((x, sy * 1.55, 0.7), (1.1, 0.3, 1.4), "timber_light")        # wheel
    m.prism_x([(-1.7, 3.4), (1.7, 3.4), (0.0, 4.6)], -2.7, 2.7, "timber")
    m.prism_x([(-1.6, 3.4), (1.6, 3.4), (0.0, 4.5)], -2.75, 2.75, "cloth")     # hide covering on the roof
    for x in (-1.9, 1.9):
        m.box((x, 0, 2.7), (0.12, 0.12, 0.9), "cloth_dark")                    # sling ropes


def sawyer_shed(m):
    """An open timber shed with a long bench and a stack of beams."""
    for x in (-3.5, 3.5):
        for sy in (-1, 1):
            m.box((x, sy * 2.2, 1.6), (0.3, 0.3, 3.2), "timber")
    city.gable(m, 3.5, 2.2, 3.2, 1.6, 0.5, "thatch", x_over=0.5)
    m.box((0, 0, 0.55), (6.0, 1.2, 0.2), "timber_light")
    for x in (-2.5, 2.5):
        m.box((x, 0, 0.3), (0.3, 1.0, 0.6), "timber")
    for i in range(3):
        m.box((-1.0 + i * 1.2, 0, 0.8), (1.0, 0.5, 0.3), "timber_light", rot=(0, 0, 8 * i))


def log_pile(m, n=3):
    for row in range(n):
        for i in range(n - row):
            m.box((0, (i - (n - row - 1) / 2) * 0.62, 0.3 + row * 0.5), (2.8, 0.55, 0.5), "timber_light" if (i + row) % 2 else "timber")


def ladders(m):
    """Siege ladders stacked against a rack: two rails and rungs, leaning."""
    for k, y in enumerate((-0.6, 0.0, 0.6)):
        for sx in (-0.45, 0.45):
            m.box((sx, y, 1.9), (0.1, 0.12, 3.9), "timber_light", rot=(0, 14, 0), pivot=(sx, y, 0.0))
        for z in (0.7, 1.5, 2.3, 3.1):
            m.box((0, y, z), (0.95, 0.1, 0.08), "timber", rot=(0, 14, 0), pivot=(0, y, 0.0))


def mangonel(m):
    """A throwing engine: two skids, an A-frame, an axle, a long arm with a bucket and a counterweight box."""
    for sy in (-1, 1):
        m.box((0, sy * 1.3, 0.3), (5.2, 0.5, 0.6), "timber")
        m.box((0, sy * 1.3, 1.5), (0.45, 0.45, 2.4), "timber_light")
        for sx in (-1, 1):
            m.box((sx * 0.9, sy * 1.3, 1.0), (0.3, 0.3, 2.4), "timber", rot=(0, -sx * 22, 0), pivot=(sx * 0.9, sy * 1.3, 1.0))
    m.box((0, 0, 2.75), (0.35, 3.2, 0.35), "iron")
    a = (0, 0, 2.75)
    m.box((-2.2, 0, 3.6), (6.4, 0.4, 0.4), "timber_light", rot=(0, 24, 0), pivot=a)           # the arm, throwing end to -x
    m.box((-4.3, 0, 4.6), (1.4, 1.4, 0.5), "stone_dark")                                      # sling bucket
    m.box((1.7, 0, 1.75), (1.5, 1.5, 1.7), "stone_dark")                                      # counterweight box


def workshop_hall(m):
    """14 x 8: a long timber-framed workshop, tile roof, the -x gable open with a hoist beam over the doorway, a forge chimney."""
    m.box((0, 0, 0.4), (14.0, 8.0, 0.8), "stone_dark")
    m.box((0, 0, 2.55), (13.6, 7.6, 3.5), "plaster")
    for x in (-6.5, -3.25, 0.0, 3.25, 6.5):
        for y in (-3.8, 3.8):
            m.box((x, y, 2.55), (0.32, 0.32, 3.5), "timber")
    for z in (1.3, 3.6):
        for y in (-3.8, 3.8):
            m.box((0, y, z), (13.6, 0.18, 0.2), "timber")
    for x in (-1.6, 1.6, 4.8):
        for y in (-3.85, 3.85):
            m.box((x, y, 2.6), (1.1, 0.12, 1.0), "dark")
    m.box((-6.85, 0, 2.2), (0.2, 4.6, 3.0), "dark")                     # the wide open doorway
    m.box((-7.3, 0, 4.5), (1.8, 0.3, 0.3), "timber")                   # hoist beam
    m.box((-7.9, 0, 3.7), (0.1, 0.1, 1.6), "cloth_dark")
    m.box((-7.9, 0, 2.8), (0.5, 0.5, 0.4), "iron")
    city.gable(m, 6.8, 3.8, 4.3, 2.4, 0.6, "tile", x_over=0.5)
    m.box((3.0, 2.0, 7.2), (1.2, 1.2, 2.6), "stone_light")              # forge chimney
    for k in range(3):
        m.box((4.5 + k * 0.4, -5.2 + k * 0.1, 0.35 + k * 0.4), (3.2, 0.5, 0.4), "timber_light")


def sanctum(level):
    if level == 0:
        return [part(stakes(14, 12))]
    if level == 1:  # a small chapel in a fenced yard with a few graves and a candle stand
        return [part(slab(28, 18), 0, 0), part(chapel, 4, 0, s=1.0), part(fence(10, 14), -8, 0),
                part(gravestone, -10.5, -4.5, rz=90, s=1.5), part(gravestone, -10.5, 4.5, rz=90, s=1.5),
                part(gravestone, -7.5, 1.0, rz=90, s=1.5), part(candle_stand, -2.2, -5.5, s=1.6), part(skulls, 9.5, -6.5, s=1.3)]
    ob = [part(slab(36, 28), -1, 0), part(lambda m: chapel(m, 16.0, 9.0, 5.0, 8.0), 5, 2, s=1.1),
          part(lambda m: chapel(m, 8.0, 5.5, 3.6, 0.0), 0.5, -9, rz=90, s=1.1)]  # a side chapel: a cross-shaped church
    for y in (-2.5, 6.5):
        ob.append(part(candle_stand, -6.5, y, s=1.8))
    for (x, y) in ((-13, -7), (-13, 7), (-16, 0), (-10, 9.5), (-10, -9.5), (-12.5, 0)):
        ob.append(part(gravestone, x, y, rz=90, s=1.6))
    ob += [part(skulls, 12, -8, s=1.5), part(fence(9, 22), -13.5, 0)]
    return ob


def workshop(level):
    if level == 0:
        return [part(stakes(14, 10))]
    if level == 1:  # a workshop hall, a ram in the yard before it, logs and ladders
        return [part(slab(32, 18), 0, 0), part(workshop_hall, 8, 0, s=1.0), part(ram_frame, -5.5, 1, s=1.2),
                part(log_pile, 4, -7.2, rz=90, s=1.2), part(ladders, -12, -6.5, rz=90, s=1.4)]
    return [part(slab(40, 26), 0, 0), part(workshop_hall, 12, -6, s=1.0), part(workshop_hall, 12, 6.5, s=1.0),
            part(ram_frame, -9, -7, s=1.15), part(mangonel, -1, 6.8, s=1.45),
            part(log_pile, 3, -2, rz=0, s=1.2), part(ladders, -15, 0, rz=90, s=1.4), part(ladders, -15, 3, rz=90, s=1.4)]


# ---- the Beasts' camp (phase 8 Part 5): hide tents and totems inside a log palisade, drawn with the beasts style kit
def pole(h, r=0.3):
    return lambda m: city.totem(m, (0, 0, 0), h, r)


def den(level):
    """The camp's core (a Keep's role): the great long hall of logs with its totems, a palisade round it at level 3."""
    if level == 0:
        return [part(stakes(14, 12))]
    k = (0.7, 0.9, 1.1)[level - 1]
    e = 17 * k / 2 + 3.5  # the hall's edge and a little more
    ob = [part(slab(17 * k + 14, 17 * k + 12)), part(city.keep, 0, 0, s=k), part(pole(6.5 + level), -e, 0)]
    for i in range(level):
        ob.append(part(city.house, -e + 1.5, -5 + 5 * i - 2.5 * (level - 1), rz=20 * i, s=0.8))
    if level == 3:
        ob += [part(palisade(-e - 1, e + 1, -e - 2)), part(palisade(-e - 1, e + 1, e + 2)), part(pole(9), -e, 6), part(pole(9), -e, -6)]
    return ob


def pens(level):
    """Hires and promotes (a Barracks' role): fenced pens of beasts and hide tents, a weapon rack, taller banners."""
    if level == 0:
        return [part(stakes(12, 8))]
    ob = [part(slab(32, 18), -2, 0), part(city.barracks, 6, 0, s=0.8), part(fence(10, 10), -8, 0), part(city.house, -8, 0, s=0.6),
          part(rack, -6, 6), part(pole(5), -12, 5)]
    if level >= 2:
        ob += [part(slab(36, 24), -2, 2), part(fence(10, 10), -8, -9), part(city.house, -8, -9, s=0.6), part(city.barracks, 6, -9, s=0.8),
               part(rack, -6, -6), part(pole(6), -12, -5)]
    if level == 3:
        ob += [part(palisade(-14, 12, -15)), part(city.house, 4, 9, s=0.9), part(pole(8), -14, 0)]
    return ob


def run(level):
    """The stable's role: a fenced paddock with a long lean-to, a second one and a totem at level 2."""
    if level == 0:
        return [part(stakes(12, 8))]
    ob = [part(slab(30, 17)), part(city.stable, 4, 0, s=0.9), part(fence(12, 14), -9, 0), part(pole(4), -13, 6)]
    if level == 2:
        ob = [part(slab(32, 27), 0, -4), part(city.stable, 4, 0, s=0.9), part(city.stable, 4, -11, s=0.8),
              part(fence(12, 24), -9, -5), part(pole(5), -14, 6), part(pole(5), -14, -16)]
    return ob


def stone_pit(level):
    """The siege workshop's role: a pit of heaped stones, logs and ladders; at level 2 a ram, a throwing arm and a shed."""
    if level == 0:
        return [part(stakes(10, 7))]
    heap = lambda m: (m.box((0, 0, 0.5), (3, 2.4, 1.0), "stone", taper=0.5), m.box((0.5, 0.4, 1.2), (1.6, 1.4, 0.7), "stone_light", taper=0.4))
    ob = [part(slab(30, 22)), part(heap, -4, -5), part(heap, 0, 6, s=1.2), part(log_pile, 3, -2, rz=0, s=1.2),
          part(ladders, -10, 0, rz=90, s=1.4), part(palisade(-10, 10, -14))]
    if level == 2:
        ob = [part(slab(40, 26), 0, 0), part(city.workshop, 12, -6, s=1.0), part(ram_frame, -9, -7, s=1.15),
              part(mangonel, -1, 6.8, s=1.45), part(heap, -12, 6), part(heap, -4, -9, s=1.2), part(log_pile, 3, -2, rz=0, s=1.2),
              part(ladders, -15, 2, rz=90, s=1.4), part(palisade(-12, 12, -19))]
    return ob


def totem_yard(level):
    """The armour's role: carved poles, a bone fire and a heap of hides; a ring of three poles at level 2."""
    if level == 0:
        return [part(stakes(10, 7))]
    fire = lambda m: (m.box((0, 0, 0.3), (2.2, 2.2, 0.6), "stone_dark", taper=0.8), city.brazier(m, (0, 0, 0.6), 0.9))
    hides = lambda m: (m.box((0, 0, 0.5), (2.4, 1.8, 1.0), "hide", taper=0.6), m.box((0.3, 0.2, 1.1), (1.5, 1.2, 0.5), "hide_dark", taper=0.5))
    ob = [part(slab(24, 18)), part(pole(10, 0.45), 4, 0), part(fire, -4, 0), part(hides, -6, 5), part(skulls, 0, -7, s=1.2)]
    if level == 2:
        ob += [part(slab(30, 24)), part(pole(8, 0.4), -1, 8), part(pole(8, 0.4), -1, -8), part(hides, -9, -6), part(fence(10, 10), -12, 0)]
    return ob


# ---- the Cult's set (phase 8 Part 4 data, Part 5 pictures): dark brick, braziers, pyres, iron spikes
def spikes(w, d, h=1.6):
    """An iron-spiked fence round a yard w by d (the -x side open in the middle)."""
    def f(m):
        for sy in (-1, 1):
            for i in range(int(w // 1.0) + 1):
                city.cone(m, (-w / 2 + i * 1.0, sy * d / 2, 0), 0.14, h, "iron", n=4)
        for sx in (-1, 1):
            for i in range(int(d // 1.0) + 1):
                y = -d / 2 + i * 1.0
                if sx == -1 and abs(y) < 1.6:
                    continue
                city.cone(m, (sx * w / 2, y, 0), 0.14, h, "iron", n=4)
    return f


def pyre(m, h=3.0):
    """Logs laid crosswise in a pile with a stake in the middle and flames on top."""
    n = max(int(h / 0.5), 2)
    for i in range(n):
        for k in (0, 1):
            m.box((0, 0, 0.25 + i * 0.4), (2.8 - i * 0.2, 0.4, 0.4) if k == 0 else (0.4, 2.8 - i * 0.2, 0.4), "timber_light" if i % 2 else "timber")
    m.box((0, 0, h / 2 + 0.6), (0.3, 0.3, h + 1.2), "iron")
    for dx, dy in ((0.4, 0.2), (-0.3, 0.4), (0.0, -0.5)):
        city.cone(m, (dx, dy, 0.4 + n * 0.4), 0.45, 1.5, "flame", n=4)


def cage(m):
    """A hanging iron cage on a post, a gallows arm."""
    m.box((0, 0, 2.0), (0.3, 0.3, 4.0), "timber")
    m.box((-0.8, 0, 3.9), (1.8, 0.2, 0.2), "timber")
    for dx in (-1.4, -0.7):
        for dy in (-0.35, 0.35):
            m.box((dx, dy, 2.9), (0.08, 0.08, 1.2), "iron")
    m.box((-1.05, 0, 3.5), (0.9, 0.9, 0.1), "iron")
    m.box((-1.05, 0, 2.3), (0.9, 0.9, 0.1), "iron")


def pyre_yard(level):
    """Hires and promotes (a Barracks' role): a spiked yard with a pyre, a hall and banners, more wings with each level."""
    if level == 0:
        return [part(stakes(12, 8))]
    ob = [part(slab(32, 17), -2, 0), part(city.barracks, 6, 0), part(spikes(12, 12), -9, 0), part(pyre, -9, 0, s=0.8),
          part(rack, -6, 4.5), part(rack, -6, -4.5)]
    if level >= 2:
        ob += [part(slab(36, 24), -2, 2), part(city.barracks, 2, -9.5), part(rack, -6, 5.5), part(pyre, -13, 6, s=0.6)]
    if level == 3:
        ob += [part(city.barracks, 6, 9.5), part(city.tower, -4, -9.5, s=1.1), part(palisade(-12, 12, -15.5)), part(cage, -4, 6.5)]
    return ob


def penitent_hall(level):
    """The range's role: a hall of whipping posts and chains behind iron spikes."""
    if level == 0:
        return [part(stakes(12, 8))]
    return [part(slab(21, 12)), part(city.range_, 3, 0), part(spikes(8, 10), -7, 0), part(cage, -6, 4.2), part(rack, -3, -4.5),
            part(pyre, -9, 0, s=0.5)]


def temple(level):
    """The sanctum's role: a dark chapel with braziers either side of its door; at level 2 a second chapel and a pyre court."""
    if level == 0:
        return [part(stakes(12, 8))]
    ob = [part(slab(26, 16)), part(chapel, 0, 0), part(lambda m: city.brazier(m, (0, 0, 0), 1.0), -9, 2), part(lambda m: city.brazier(m, (0, 0, 0), 1.0), -9, -2)]
    if level == 2:
        ob = [part(slab(32, 24), -2, 0), part(chapel, 0, 0, s=1.0), part(chapel, 0, -9, s=0.8, rz=0),
              part(lambda m: city.brazier(m, (0, 0, 0), 1.2), -10, 2), part(lambda m: city.brazier(m, (0, 0, 0), 1.2), -10, -2),
              part(pyre, -13, -9, s=0.8), part(spikes(8, 10), -14, 2)]
    return ob


def martyr_works(level):
    """The siege workshop's role: a workshop beside iron cages, a pyre and ladders."""
    if level == 0:
        return [part(stakes(10, 7))]
    return [part(slab(40, 26), 0, 0), part(city.workshop, 12, -6, s=1.0), part(city.workshop, 12, 6.5, s=1.0),
            part(ram_frame, -9, -7, s=1.15), part(cage, -2, 6), part(cage, -2, 10), part(pyre, -10, 6, s=0.8),
            part(ladders, -15, 0, rz=90, s=1.4)]


# The Humans' set is BUILDINGS (drawn by default: `--style humans`). A style draws its own keys to <key>_<level>.png and the
# shared keys it keeps in its own style kit to <style>/<key>_<level>.png (the city screen looks there first).
BUILDINGS = {"keep": (keep, 3), "barracks": (barracks, 3), "market": (market, 2), "wall": (wall, 2), "towers": (towers, 2),
             "range": (range_, 1), "stable": (stable, 2), "farm": (farm, 3), "smithy": (smithy, 2),
             "sanctum": (sanctum, 2), "workshop": (workshop, 2)}
OWN = {"dead": {"graveyard": (graveyard, 3)},
       "beasts": {"den": (den, 3), "pens": (pens, 3), "run": (run, 2), "stone_pit": (stone_pit, 2), "totem": (totem_yard, 2)},
       "cult": {"pyre_yard": (pyre_yard, 3), "penitent_hall": (penitent_hall, 1), "temple": (temple, 2), "martyr_works": (martyr_works, 1)}}
SHARED = {"dead": ["keep", "barracks", "range", "stable", "sanctum", "workshop", "market", "smithy", "wall", "towers"],
          "beasts": [],
          "cult": ["keep", "market", "farm", "smithy", "wall", "towers"]}  # CampaignData.buildings_of(kind): test_town_kits checks


# ================================================================ render
def setup(size, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    d = sc.display
    d.render_aa = "16" if samples >= 16 else ("8" if samples >= 8 else "FXAA")
    sh = d.shading
    sh.light, sh.color_type = "FLAT", "MATERIAL"
    sh.show_shadows, sh.shadow_intensity = True, 0.35
    sh.show_cavity = False
    sh.show_specular_highlight = False
    d.light_direction = (-0.35, 0.55, 0.75)
    sc.render.use_freestyle = True
    vl = bpy.context.view_layer
    vl.use_freestyle = True
    fs = vl.freestyle_settings
    for ls in list(fs.linesets):
        fs.linesets.remove(ls)
    ls = fs.linesets.new("ink")
    ls.select_silhouette = ls.select_border = ls.select_crease = True
    ls.select_by_visibility = True
    fs.crease_angle = rad(115)
    st = ls.linestyle
    st.color = city.lin(INK)
    st.thickness = size / 512 * 2.4
    st.thickness_position = "CENTER"
    mod = st.geometry_modifiers.new("wobble", "PERLIN_NOISE_1D")
    mod.frequency, mod.amplitude, mod.seed = 4.0, size / 512 * 1.2, 7
    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    cam.data.type = "ORTHO"
    cam.data.clip_end = 1000
    sc.camera = cam
    return cam


def clear():
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        bpy.data.objects.remove(o)


def extents(objs, cam):
    """min/max of every object's box corners in camera space (x right, y up)."""
    bpy.context.view_layer.update()  # new objects have no world matrix until then
    inv = cam.matrix_world.to_3x3().inverted()
    lo, hi = [1e9, 1e9], [-1e9, -1e9]
    for ob in objs:
        for c in ob.bound_box:
            p = inv @ (ob.matrix_world @ V(c))
            lo = [min(lo[0], p.x), min(lo[1], p.y)]
            hi = [max(hi[0], p.x), max(hi[1], p.y)]
    return lo, hi


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--style", default="humans", choices=["humans", "dead", "beasts", "cult"])
    ap.add_argument("--samples", type=int, default=16)
    ap.add_argument("--size", type=int, default=512)
    args = ap.parse_args(argv)
    city.set_style(args.style)
    jobs = {k: (v, OUT) for k, v in BUILDINGS.items()} if args.style == "humans" else {}
    if args.style != "humans":
        jobs = {k: (v, OUT) for k, v in OWN[args.style].items()}
        jobs.update({k: (BUILDINGS[k], os.path.join(OUT, args.style)) for k in SHARED[args.style]})
    for _, out in jobs.values():
        os.makedirs(out, exist_ok=True)
    cam = setup(args.size, args.samples)
    cam.rotation_euler = V((0.55, 0.45, -0.70)).to_track_quat("-Z", "Y").to_euler()  # from the front-left, above
    bpy.context.view_layer.update()
    fwd = cam.matrix_world.to_3x3() @ V((0, 0, -1))
    sc = bpy.context.scene
    for key, ((fn, last), out) in jobs.items():
        if args.only and key not in args.only.split(","):
            continue
        # one frame for the whole building: measure every level, then render each one in that frame
        lo, hi = [1e9, 1e9], [-1e9, -1e9]
        for lv in range(1, last + 1):
            objs = fn(lv)
            a, b = extents(objs, cam)
            lo, hi = [min(lo[0], a[0]), min(lo[1], a[1])], [max(hi[0], b[0]), max(hi[1], b[1])]
            clear()
        cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
        cam.data.ortho_scale = max(hi[0] - lo[0], hi[1] - lo[1]) * 1.12
        right, up = cam.matrix_world.to_3x3() @ V((1, 0, 0)), cam.matrix_world.to_3x3() @ V((0, 1, 0))
        cam.location = right * cx + up * cy - fwd * 200
        for lv in range(0, last + 1):
            objs = fn(lv)
            if lv == 0:  # the plot gets its own frame, centred, at the size of the first level's footprint
                a, b = extents(objs, cam)
                cam.data.ortho_scale = max(b[0] - a[0], b[1] - a[1]) * 1.6
                cam.location = right * (a[0] + b[0]) / 2 + up * (a[1] + b[1]) / 2 - fwd * 200
            sc.render.filepath = os.path.join(out, "%s_%d.png" % (key, lv))
            bpy.ops.render.render(write_still=True)
            print("BUILDING %s_%d %s" % (key, lv, os.path.getsize(sc.render.filepath)))
            clear()
            if lv == 0:
                cam.data.ortho_scale = max(hi[0] - lo[0], hi[1] - lo[1]) * 1.12
                cam.location = right * cx + up * cy - fwd * 200


main()
