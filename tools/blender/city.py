"""Builds the city kit of Warband Survivors from primitives and exports one .glb per piece into assets/models/city/.

Run:  blender -b -P tools/blender/city.py -- [--style humans|dead|beasts|cult|crown] [--only wall,gate] [--render]
Other styles (phase 8 Part 5) write the same pieces to assets/models/city/<style>/ at the Humans' sizes: another palette,
plus detail added inside the Humans' bounds (STYLED below). The default style, humans, is the plain kit above.

Conventions (as units.py, but pieces are scenery): metres, Z up, origin at the middle of the footprint on the ground,
the part below Z = 0 is a plinth that hides the join with uneven ground. The front faces -X, the gate side of the
town. Wall and gate are "linear": their long side runs along Y and their thickness along X, so a wall piece laid along
x is turned a quarter. One mesh per piece, flat shaded, colours as vertex colours (one surface), no textures.
Blender (x, y, z) arrives in Godot as (x, z, -y), so the sim plane (x, y) is Blender (x, -y).

Piece sizes (x by y by z): wall 8x4x6, wall_broken 8x4x1.3, gate 8x6x7 (8 m thick like CityLayouts.WALL_T), tower 6x6x10, keep 16x16x14, house 6x5, barracks 14x8, market 12x8, range 12x8, stable 12x8, smithy 10x7, farm 12x8, sanctum 12x8, workshop 12x8,
door 2.6x3.2x3.8 (origin on the wall's inner face, not the footprint's middle, see door()).
Adding a piece: write a function with the @piece decorator, add its block key to the layout data.
"""
import argparse
import os
import sys
from math import atan2, cos, degrees, pi, radians as rad, sin

import bmesh
import bpy
from mathutils import Euler, Vector as V

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cycles_gpu import use_gpu  # noqa: E402
import skulls  # noqa: E402

try:
    ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
except NameError:
    ROOT = os.getcwd()
OUT_DIR = os.path.join(ROOT, "assets", "models", "city")
PREVIEW_DIR = os.path.join(ROOT, "build", "preview")

# Muted and dirty on purpose (docs/design.md section 5): stone grey, dark timber, mud, rust. "team" is the faction
# banner area: the one place a side colour may go later.
PALETTE = {
    "stone": "#66675f", "stone_dark": "#444541", "stone_light": "#7d7d72", "stone_wet": "#383a38",
    "timber": "#3c2815", "timber_light": "#5a4026", "plaster": "#756a52", "thatch": "#5d4d2b",
    "slate": "#363a40", "tile": "#5a3626", "rust": "#6a3a1b", "iron": "#33353a", "mud": "#2a2017",
    "cloth": "#5f5745", "cloth_dark": "#3a352d", "dark": "#0f0d0b", "team": "#27365a", "bone": "#9a917a",
    "glow": "#7aa08a", "brass": "#a87a2c", "coal": "#1b1a1c", "ember": "#d8722a", "flame": "#e8a03c", "paint": "#8a2f1f", "hide": "#6f5b3c", "hide_dark": "#4a3c28",
}


def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


PIECES = {}


def piece(key):
    def deco(fn):
        PIECES[key] = fn
        return fn
    return deco


class Kit:
    """One piece under construction: every part is a closed solid written into one bmesh, a colour per face."""

    def __init__(self, key):
        self.key = key
        self.bm = bmesh.new()
        self.cols = self.bm.faces.layers.int.new("col")
        self.names = []

    def _face(self, verts, col):
        if col not in self.names:
            self.names.append(col)
        try:
            self.bm.faces.new(verts)[self.cols] = self.names.index(col)
        except ValueError:
            pass  # duplicate face

    def solid(self, rings, col, rot=(0, 0, 0), pivot=(0, 0, 0), at=(0, 0, 0)):
        """Closed solid through rings (lists of points of equal size, a one-point ring is an apex). rot (degrees about
        x, y, z) turns it about `pivot` first, then `at` moves it."""
        e = Euler([rad(a) for a in rot], "XYZ").to_matrix()
        pv, at = V(pivot), V(at)
        vr = [[self.bm.verts.new(pv + e @ (V(p) - pv) + at) for p in r] for r in rings]
        for a, b in zip(vr, vr[1:]):
            k = len(a)
            for j in range(k):
                if len(b) == 1:
                    self._face((a[j], a[(j + 1) % k], b[0]), col)
                else:
                    self._face((a[j], a[(j + 1) % k], b[(j + 1) % k], b[j]), col)
        if len(vr[0]) > 2:
            self._face(vr[0][::-1], col)
        if len(vr[-1]) > 2:
            self._face(vr[-1], col)

    def box(self, c, s, col, taper=1.0, **kw):
        """Box centred on c with size s; the top is `taper` times the base. `rot` turns it about its own centre, or `pivot`."""
        kw.setdefault("pivot", c)  # not the piece's origin: that threw turned rubble into walls and into the air
        hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        t = taper
        c = V(c)
        rect = lambda x, y, z: [V((c.x - x, c.y - y, z)), V((c.x + x, c.y - y, z)),
                                V((c.x + x, c.y + y, z)), V((c.x - x, c.y + y, z))]
        self.solid([rect(hx, hy, c.z - hz), rect(hx * t, hy * t, c.z + hz)], col, **kw)

    def pyramid(self, c, s, h, col):
        """Square roof: base size s=(sx, sy) at height c.z, apex h above it."""
        c = V(c)
        base = [V((c.x + sx * s[0] / 2, c.y + sy * s[1] / 2, c.z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.solid([base, [V((c.x, c.y, c.z + h))]], col)

    def prism_y(self, pts, y0, y1, col):
        """A polygon in the XZ plane pushed along Y from y0 to y1 (wall sections)."""
        self.solid([[V((u, y0, v)) for u, v in pts], [V((u, y1, v)) for u, v in pts]], col)

    def prism_x(self, pts, x0, x1, col, **kw):
        """A polygon in the YZ plane pushed along X from x0 to x1 (gable roofs)."""
        self.solid([[V((x0, u, v)) for u, v in pts], [V((x1, u, v)) for u, v in pts]], col, **kw)

    def panel(self, x, pts, t, col):
        """A flat cloth or board standing in the YZ plane at x, polygon (y, z) thickness t (banners)."""
        self.prism_x(pts, x - t / 2, x + t / 2, col)

    def crown(self, half, z, mh, col, step=2.0, ml=1.2, mt=0.7, sides="xy"):
        """Merlons round a square of half-width `half`, on top at z, mh high."""
        n = max(int(2 * half / step), 2)
        for i in range(n):
            p = -half + (i + 0.5) * 2 * half / n
            for s in (-1, 1):
                if "x" in sides:
                    self.box((p, s * (half - mt / 2), z + mh / 2), (ml, mt, mh), col)
                if "y" in sides:  # a hair lower: the tops of the corner merlons must not lie in one plane
                    self.box((s * (half - mt / 2), p, z + mh / 2 - 0.01), (mt, ml, mh), col)

    def bounds(self):
        """((min x, y, z), (max x, y, z)) of everything built so far."""
        pts = [v.co for v in self.bm.verts]
        return tuple(min(p[i] for p in pts) for i in range(3)), tuple(max(p[i] for p in pts) for i in range(3))

    def finish(self):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        lay = bm.loops.layers.float_color.new("Col")
        for f in bm.faces:  # a little per-face variation so flat stone does not look like plastic
            c = lin(PALETTE[self.names[f[self.cols]]])
            k = 1.0 + (((f.index * 2654435761) % 1000) / 1000.0 - 0.5) * 0.14
            for lp in f.loops:
                lp[lay] = (min(c[0] * k, 1), min(c[1] * k, 1), min(c[2] * k, 1), 1.0)
        me = bpy.data.meshes.new(self.key)
        bm.to_mesh(me)
        bm.free()
        me.shade_flat()
        me.color_attributes.active_color = me.color_attributes["Col"]  # the glTF exporter writes the active one
        me.color_attributes.render_color_index = me.color_attributes.find("Col")
        me.materials.append(bpy.data.materials.new("surface"))
        ob = bpy.data.objects.new(self.key, me)
        bpy.context.scene.collection.objects.link(ob)
        ob["key"] = self.key
        return ob


# ================================================================ pieces
@piece("wall")
def wall(m):
    """8 x 4 x 6: a battered stone wall, 8 m thick, with a walkway between two rows of merlons, tiled along a wall rect."""
    m.prism_y([(-4.0, -0.5), (4.0, -0.5), (3.88, 1.2), (-3.88, 1.2)], -2, 2, "stone_dark")
    m.prism_y([(-3.88, 1.2), (3.88, 1.2), (3.4, 5.2), (-3.4, 5.2)], -2, 2, "stone")
    m.box((0, 0, 5.22), (5.2, 4.0, 0.08), "stone_dark")
    for y in (-1.0, 1.0):
        for x in (-2.8, 2.8):
            m.box((x, y, 5.6), (1.0, 1.2, 0.8), "stone_light")


@piece("corner")
def corner(m):
    """8 x 8 x 6: the block that joins two sides of the wall, the same walkway, a merlon on each corner."""
    m.prism_y([(-4.0, -0.5), (4.0, -0.5), (3.88, 1.2), (-3.88, 1.2)], -4, 4, "stone_dark")
    m.box((0, 0, 3.2), (7.76, 7.76, 4.0), "stone", taper=0.88)
    m.box((0, 0, 5.22), (6.76, 6.76, 0.08), "stone_dark")  # inside the merlons' faces
    for y in (-2.8, 2.8):
        for x in (-2.8, 2.8):
            m.box((x, y, 5.6), (1.2, 1.2, 0.8), "stone_light")


@piece("wall_broken")
def wall_broken(m):
    """8 x 4 x 1.3: a wall piece a mangonel broke (phase 7 Task 14b), a breach: the battered footing cut low and a heap
    of fallen blocks across the whole thickness, low enough that troops walking through it stay in sight."""
    m.prism_y([(-4.0, -0.5), (4.0, -0.5), (3.9, 0.35), (-3.9, 0.35)], -2, 2, "stone_dark")
    for (x, y, rz, sx, sz, col) in (
        (-2.9, -1.2, 15, 1.3, 0.8, "stone"), (-1.6, 0.9, 40, 1.1, 1.0, "stone_light"), (-0.3, -0.6, 70, 1.4, 0.7, "stone"),
        (1.0, 1.3, 25, 1.0, 0.9, "stone_light"), (2.3, -1.0, 55, 1.2, 1.1, "stone"), (3.2, 0.8, 5, 0.9, 0.6, "stone_wet"),
        (-3.4, 1.4, 80, 0.8, 0.5, "stone_wet"), (0.6, -1.6, 35, 0.9, 0.5, "stone_light"), (-1.0, 1.7, 60, 0.7, 0.4, "stone"),
    ):
        m.box((x, y, 0.35 + sz / 2), (sx, sx * 0.8, sz), col, rot=(0, 8, rz))
    m.box((-4.4, -0.3, 0.2), (1.0, 2.6, 0.4), "stone_wet", rot=(0, 0, 10))  # spilt out on the attackers' side


def door_leaf(m, c, size, pivot=None, rot=(0, 0, 0), straps=True):
    """A timber door leaf (plane YZ, thickness X) with two iron straps."""
    kw = {"pivot": pivot, "rot": rot} if pivot else {}
    m.box(c, size, "timber", **kw)
    if straps:
        for dz in (-size[2] * 0.3, size[2] * 0.3):
            m.box((c[0] - size[0] / 2 - 0.04, c[1], c[2] + dz), (0.1, size[1] * 0.96, 0.22), "iron", **kw)


def gatehouse(m):
    """The stone around the opening: 4 m wide and 4.6 m high, two piers and a lintel, merlons on top. 8 m deep."""
    for s in (-1, 1):
        m.box((0, s * 2.5, 2.15), (8.0, 1.0, 5.3), "stone")  # up to the lintel, no two faces in one plane
        m.box((0, s * 2.5, 0.55), (8.1, 1.1, 1.3), "stone_dark")
    m.box((0, 0, 5.6), (8.0, 6.0, 1.6), "stone")
    m.box((0, 0, 6.42), (5.2, 6.0, 0.08), "stone_dark")
    for y in (-2.2, -0.75, 0.75, 2.2):
        for x in (-2.8, 2.8):
            m.box((x, y, 6.7), (1.0, 1.0, 0.6), "stone_light")


@piece("gate")
def gate(m):
    """8 x 6 x 7: gatehouse with two closed timber doors in its front (the doors stand 0.45 m behind the front face)."""
    gatehouse(m)
    for s in (-1, 1):
        door_leaf(m, (-3.55, s * 1.0, 2.3), (0.4, 1.95, 4.6))
    m.box((-3.8, 0, 2.3), (0.12, 0.14, 4.6), "iron")


@piece("gate_open")
def gate_open(m):
    """The same gatehouse, both doors swung inwards (+X, the town side) against the piers."""
    gatehouse(m)
    for s in (-1, 1):
        door_leaf(m, (-3.55, s * 1.0, 2.3), (0.4, 1.95, 4.6), pivot=(-3.55, s * 2.0, 2.3), rot=(0, 0, s * 80))


@piece("gate_broken")
def gate_broken(m):
    """The same gatehouse, the opening clear: one leaf hanging from its top hinge, the other split and fallen."""
    gatehouse(m)
    m.box((-3.3, 0, 0.03), (2.6, 3.8, 0.06), "mud")  # scorched ground
    door_leaf(m, (-3.55, -1.0, 2.3), (0.4, 1.95, 4.6), pivot=(-3.55, -2.0, 4.5), rot=(10, 0, -38))
    door_leaf(m, (-3.55, 1.5, 3.8), (0.4, 1.0, 1.4), pivot=(-3.55, 2.0, 4.5), rot=(-18, 0, 20), straps=False)
    for (x, y, rz, ln) in ((-4.1, 0.6, 70, 1.6), (-4.5, 1.4, 20, 1.2), (-3.8, 1.9, -35, 1.0), (-4.7, 0.1, 110, 0.9)):
        m.box((x, y, 0.15), (0.2, ln, 0.22), "timber_light", rot=(0, 0, rz))  # planks
    for (x, y, rz) in ((-4.4, -1.0, 20), (-3.7, 1.2, 55), (-2.1, -0.4, 10), (-4.9, 1.7, 80)):
        m.box((x, y, 0.2), (0.55, 0.45, 0.4), "stone_wet", rot=(0, 0, rz))  # rubble


@piece("keep")
def keep(m):
    """16 x 16 x 14: a square keep on a stone plinth, a smaller tower on top, four corner turrets with pointed roofs,
    a timber door on the front and a banner above it (the banner is the `team` colour)."""
    m.box((0, 0, 0.45), (16, 16, 1.9), "stone_dark", taper=0.97)
    m.box((0, 0, 5.6), (14, 14, 8.4), "stone", taper=0.97)
    m.crown(7.0, 9.8, 0.9, "stone_light", step=2.0)
    m.box((0, 0, 11.4), (9.4, 9.4, 3.2), "stone", taper=0.97)
    m.crown(4.7, 12.9, 1.1, "stone_light", step=1.8)
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = (sx * 6.0, sy * 6.0)
            m.box((c[0], c[1], 5.5), (4.2, 4.2, 12.0), "stone_light", taper=0.95)
            m.pyramid((c[0], c[1], 11.3), (5.0, 5.0), 2.7, "slate")
    m.box((-7.05, 0, 3.15), (0.3, 3.4, 3.5), "stone_light")  # door frame
    m.box((-7.2, 0, 3.0), (0.2, 2.4, 3.2), "timber")
    m.box((-7.3, 0, 3.0), (0.1, 0.12, 3.2), "iron")
    for dz in (2.2, 3.8):
        m.box((-7.32, 0, dz), (0.08, 2.3, 0.2), "iron")
    for y in (-4.5, 4.5):  # arrow slits
        for z in (5.5, 8.0):
            m.box((-7.0, y, z), (0.15, 0.3, 1.3), "dark")
    for x in (-3.5, 0.0, 3.5):
        for s in (-1, 1):
            m.box((x, s * 6.95, 6.0), (0.3, 0.15, 1.3), "dark")
    for y in (-2.0, 2.0):
        m.box((-4.65, y, 11.8), (0.15, 0.3, 1.2), "dark")
    for y in (-1.3, 1.3):  # brackets that hold the banner pole to the wall
        m.box((-7.0, y, 8.6), (0.7, 0.1, 0.1), "iron")
    m.box((-7.3, 0, 8.6), (0.12, 3.0, 0.12), "iron")  # banner pole and banner
    m.panel(-7.3, [(-1.0, 8.55), (1.0, 8.55), (1.0, 5.4), (0.0, 6.2), (-1.0, 5.4)], 0.08, "team")


@piece("tower")
def tower(m):
    """6 x 6 x 10: a square stone tower on the wall line, a little taller than the 6 m wall, overhanging crenellated top,
    arrow slits on every side, a banner (the `team` colour) on the gate side. Its shots leave from the top, 10 m."""
    m.box((0, 0, 0.45), (6.0, 6.0, 1.9), "stone_dark", taper=0.97)
    m.box((0, 0, 5.0), (5.4, 5.4, 7.2), "stone", taper=0.95)
    m.box((0, 0, 9.0), (6.2, 6.2, 0.8), "stone_dark")
    m.crown(3.1, 9.4, 0.6, "stone_light", step=1.5, ml=1.0)
    for z in (4.2, 7.0):
        for s in (-1, 1):
            m.box((s * 2.64, 0, z), (0.2, 0.3, 1.3), "dark")
            m.box((0, s * 2.64, z), (0.3, 0.2, 1.3), "dark")
    m.box((-2.8, 0, 3.4), (0.12, 3.0, 0.12), "iron")  # banner pole and banner
    m.panel(-2.85, [(-0.7, 3.35), (0.7, 3.35), (0.7, 1.4), (0.0, 1.9), (-0.7, 1.4)], 0.06, "team")


@piece("tower_broken")
def tower_broken(m):
    """The same tower broken by a mangonel (phase 7 Ruling 13): its crown is gone, a few merlon stumps and a cracked deck
    left (still at 9.4 m: the men on its block stay there), a scar down the outer face and rubble at its foot."""
    m.box((0, 0, 0.45), (6.0, 6.0, 1.9), "stone_dark", taper=0.97)
    m.box((0, 0, 5.0), (5.4, 5.4, 7.2), "stone", taper=0.95)
    m.box((0.3, 0.2, 9.0), (5.6, 5.8, 0.8), "stone_dark", rot=(2, -3, 0))  # the deck, cracked and sagging
    for (x, y, h) in ((-2.6, -2.6, 0.5), (2.6, -2.6, 0.3), (2.6, 2.6, 0.6)):
        m.box((x, y, 9.2 + h / 2), (1.0, 1.0, h + 0.4), "stone_light", rot=(0, 0, 12))  # merlon stumps
    m.box((-2.72, 0.6, 6.4), (0.12, 1.6, 4.0), "dark", rot=(8, 0, 0))  # a scar down the outer face
    for z in (4.2, 7.0):
        for s in (-1, 1):
            m.box((0, s * 2.64, z), (0.3, 0.2, 1.3), "dark")
    for (x, y, rz, sz) in ((-3.6, -1.0, 20, 0.9), (-3.9, 1.2, 55, 0.7), (-3.3, 2.6, 10, 0.6), (-4.2, -2.4, 70, 0.8)):
        m.box((x, y, sz / 2), (sz, sz * 0.8, sz), "stone_light", rot=(0, 0, rz))  # fallen crown stones on the outer side


def gable(m, hx, hy, z0, ridge, over, col, x_over=0.5):
    """Roof with the ridge along X over a footprint hx by hy (half sizes), eaves at z0, ridge `ridge` above."""
    ex, ey = hx + x_over, hy + over
    m.prism_x([(-ey, z0), (ey, z0), (0, z0 + ridge)], -ex, ex, col)


@piece("house")
def house(m):
    """6 x 5 x 5.2: a plaster and timber house on a stone footing, thatch gable roof, chimney, door on the -x end."""
    m.box((0, 0, 0.35), (6.0, 5.0, 1.7), "stone_dark")
    m.box((0, 0, 2.05), (5.8, 4.8, 2.4), "plaster")
    for x in (-2.9, 0.0, 2.9):  # timber frame
        for y in (-2.4, 2.4):
            m.box((x, y, 2.05), (0.2, 0.2, 2.4), "timber")
    for z in (0.9, 3.25):
        for y in (-2.4, 2.4):
            m.box((0, y, z), (5.8, 0.16, 0.18), "timber")
        m.box((-2.9, 0, z), (0.16, 4.8, 0.18), "timber")
    gable(m, 2.9, 2.4, 3.2, 2.0, 0.5, "thatch")
    m.box((1.4, -1.2, 4.8), (0.8, 0.8, 1.8), "stone")  # chimney
    m.box((-2.95, 0, 1.45), (0.12, 1.2, 1.9), "timber_light")  # door
    for y in (-1.6, 1.6):
        m.box((-2.95, y, 2.3), (0.1, 0.6, 0.6), "dark")  # shutters


@piece("barracks")
def barracks(m):
    """14 x 8 x 6.3: a long stone and timber hall, slate roof, big double door on the -x end, a banner pole."""
    m.box((0, 0, 0.5), (14.0, 8.0, 2.0), "stone_dark")
    m.box((0, 0, 2.75), (13.6, 7.6, 3.5), "stone")
    for x in (-6.0, -3.0, 0.0, 3.0, 6.0):
        for y in (-3.8, 3.8):
            m.box((x, y, 2.75), (0.3, 0.3, 3.5), "timber")
    for x in (-4.5, 4.5):  # windows between the posts
        for y in (-3.85, 3.85):
            m.box((x, y, 3.2), (0.8, 0.12, 0.9), "dark")
    gable(m, 6.8, 3.8, 4.5, 2.2, 0.6, "slate", x_over=0.4)
    m.box((3.0, 0, 6.7), (1.0, 1.0, 1.4), "stone_light")  # chimney
    m.box((-6.85, 0, 1.9), (0.2, 3.0, 3.2), "timber")  # double door
    m.box((-6.95, 0, 1.9), (0.1, 0.1, 3.2), "iron")
    for dz in (1.0, 2.8):
        m.box((-6.97, 0, dz), (0.08, 2.9, 0.2), "iron")
    m.box((-7.6, -2.8, 1.8), (0.14, 0.14, 4.4), "timber_light")  # banner pole and banner
    m.panel(-7.6, [(-2.8 - 0.07, 3.9), (-2.8 - 1.3, 3.9), (-2.8 - 1.3, 2.4), (-2.8 - 0.65, 2.9), (-2.8 - 0.07, 2.4)], 0.06, "team")


def stall(m, cx, cy, flip, cols):
    """A market stall 3.4 x 2.4: four posts, a striped sloping canopy, a counter with crates."""
    for x in (-1.5, 1.5):
        for y in (-1.0, 1.0):
            m.box((cx + x, cy + y, 1.25), (0.14, 0.14, 2.5), "timber")
    m.box((cx, cy + flip * 0.6, 0.55), (3.0, 0.7, 1.1), "timber_light")
    for i in range(4):
        m.box((cx - 1.275 + i * 0.85, cy, 2.55), (0.85, 3.0, 0.1), cols[i % 2], rot=(flip * 14, 0, 0), pivot=(cx, cy, 2.5))
    m.box((cx - 0.8, cy + flip * 0.6, 1.3), (0.6, 0.5, 0.4), "timber")
    m.box((cx + 0.5, cy + flip * 0.55, 1.25), (0.5, 0.5, 0.3), "cloth_dark")


@piece("market")
def market(m):
    """12 x 8 x 3: cobbled square, four striped stalls, a stone well in the middle."""
    m.box((0, 0, 0.0), (12.0, 8.0, 0.3), "stone_wet")
    for x in (-3.3, 3.3):
        stall(m, x, -2.5, 1, ("rust", "cloth"))
        stall(m, x, 2.5, -1, ("cloth", "cloth_dark"))
    ring = lambda r, z: [V((r * cos(2 * pi * j / 8), r * sin(2 * pi * j / 8), z)) for j in range(8)]
    m.solid([ring(0.95, 0.0), ring(0.95, 0.9)], "stone")
    m.solid([ring(0.6, 0.9), ring(0.6, 0.92)], "dark")
    for s in (-1, 1):
        m.box((0, s * 0.8, 1.4), (0.12, 0.12, 1.4), "timber")
    m.box((0, 0, 2.15), (0.2, 1.8, 0.14), "timber")


@piece("range")
def range_(m):
    """12 x 8 x 4: a practice range. A covered firing shed (open front, thatch roof) at the back (+x), a mud lane with
    three straw butts on posts at the -x end, a rack of bows and a banner pole."""
    m.box((0, 0, 0.0), (12.0, 8.0, 0.2), "mud")
    for y in (-3.4, 3.4):  # shed: back wall, posts, roof
        m.box((3.4, y, 1.5), (0.3, 0.3, 3.0), "timber")
    m.box((5.3, 0, 1.5), (0.4, 7.2, 3.0), "timber_light")
    m.box((1.8, 0, 3.05), (4.4, 7.4, 0.2), "timber")
    gable(m, 2.2, 3.7, 3.1, 1.2, 0.3, "thatch", x_over=0.3)
    for y in (-2.2, 0.0, 2.2):  # the butts
        m.box((-5.17, y, 0.9), (0.2, 0.2, 1.8), "timber", taper=0.9)
        m.box((-5.0, y, 1.5), (0.6, 1.5, 1.5), "thatch", taper=0.85)
        m.box((-5.35, y, 1.5), (0.1, 0.9, 0.9), "bone")
        m.box((-5.4, y, 1.5), (0.08, 0.35, 0.35), "team")
    for y in (-2.2, 0.0, 2.2):  # arrows in the ground along the lane
        m.box((-1.0, y + 0.5, 0.3), (0.05, 0.05, 0.6), "timber_light", rot=(0, 15, 0))
    m.box((1.2, 3.8, 0.7), (0.2, 1.6, 0.14), "timber")  # bow rack
    for y in (3.05, 4.55):  # its legs
        m.box((1.2, y, 0.38), (0.14, 0.12, 0.76), "timber")
    for y in (3.1, 3.5, 3.9):
        m.box((1.2, y, 0.9), (0.05, 0.05, 1.5), "timber_light")
    m.box((-1.0, -2.9, 1.8), (0.14, 0.14, 3.6), "timber_light")  # banner pole and banner
    m.panel(-1.0, [(-2.9 - 0.07, 3.5), (-2.9 - 1.0, 3.5), (-2.9 - 1.0, 2.3), (-2.9 - 0.55, 2.7), (-2.9 - 0.07, 2.3)], 0.06, "team")


@piece("sanctum")
def sanctum(m):
    """12 x 8 x 9: a small stone chapel. A nave with a steep slate roof, a square bell tower at the +x end with a pyramid
    cap, a pointed door and a lamp over it on the -x end, narrow dark windows, the faction banner on the tower."""
    m.box((0, 0, 0.4), (10.0, 6.4, 1.6), "stone_dark")
    m.box((-0.8, 0, 2.6), (8.36, 6.0, 3.6), "stone")
    gable(m, 4.2, 3.0, 4.4, 2.8, 0.4, "slate", x_over=0.3)
    for x in (-3.4, -1.0, 1.4):  # narrow windows
        for y in (-3.02, 3.02):
            m.box((x, y, 3.0), (0.5, 0.1, 1.5), "dark")
    m.box((4.3, 0, 3.9), (2.8, 2.8, 7.8), "stone_light")  # bell tower
    m.box((4.3, 0, 7.0), (2.9, 2.9, 0.3), "stone_dark")
    for y in (-1.41, 1.41):
        m.box((4.3, y, 6.3), (0.9, 0.08, 1.0), "dark")  # bell openings
    m.pyramid((4.3, 0, 7.8), (3.2, 3.2), 2.2, "slate")
    m.box((-5.02, 0, 1.6), (0.12, 1.4, 2.4), "timber")  # door with a pointed head
    m.box((-5.07, 0, 3.4), (0.2, 0.4, 0.4), "bone")  # the lamp
    m.panel(5.75, [(0.5, 5.9), (-0.5, 5.9), (-0.5, 4.3), (0.0, 4.7), (0.5, 4.3)], 0.06, "team")  # banner on the tower


@piece("workshop")
def workshop(m):
    """12 x 8 x 5: a siege workshop. An open timber shed with a plank roof over a half-built ram (frame, wheels, log), a
    pile of logs, a ladder against the shed, a banner pole."""
    m.box((0, 0, 0.0), (12.0, 8.0, 0.2), "mud")
    for x in (-1.0, 2.0, 5.0):  # shed posts
        for y in (-3.4, 3.4):
            m.box((x, y, 1.8), (0.3, 0.3, 3.6), "timber")
    m.box((2.0, 3.6, 1.8), (6.4, 0.3, 3.6), "timber_light")  # back wall
    m.box((2.0, 0, 3.7), (6.8, 7.6, 0.2), "timber")
    gable(m, 3.2, 3.6, 3.7, 1.3, 0.3, "tile", x_over=0.3)
    for x in (0.6, 3.4):  # the ram on the floor: frame, wheels, log
        for y in (-1.2, 1.2):
            m.box((x, y, 0.45), (0.25, 0.9, 0.9), "timber_light")
    m.box((2.0, 0, 1.0), (3.6, 2.2, 0.22), "timber")
    m.box((2.0, 0, 1.35), (4.6, 0.5, 0.5), "timber_light")
    m.box((4.4, 0, 1.35), (0.5, 0.6, 0.6), "iron")
    for y in (-2.6, -2.0, -1.4):  # log pile in the yard
        m.box((-4.0, y, 0.3), (3.0, 0.5, 0.5), "timber_light")
    m.box((-4.0, -2.0, 0.8), (3.0, 0.5, 0.5), "timber")
    for y in (-0.4, 0.4):  # a ladder leaning on the shed
        m.box((-1.4, 2.4 + y, 1.6), (0.1, 0.1, 3.4), "timber_light", rot=(0, -12, 0), pivot=(-1.4, 2.4, 0))
    m.box((-4.8, 3.0, 1.8), (0.14, 0.14, 3.6), "timber_light")  # banner pole and banner
    m.panel(-4.8, [(3.0 - 0.07, 3.5), (3.0 - 1.0, 3.5), (3.0 - 1.0, 2.3), (3.0 - 0.55, 2.7), (3.0 - 0.07, 2.3)], 0.06, "team")


@piece("stable")
def stable(m):
    """12 x 8 x 5: a long plaster stable with a tiled roof, four stalls with half doors on the -y side, a hay loft
    door on the -x end, a trough and a hitching rail in front of the stalls."""
    m.box((0, 0.6, 0.4), (12.0, 6.0, 1.6), "stone_dark")
    m.box((0, 0.6, 2.2), (11.6, 5.6, 2.4), "plaster")
    for x in (-5.5, -2.75, 0.0, 2.75, 5.5):
        for y in (-2.2, 3.4):
            m.box((x, y, 2.2), (0.3, 0.3, 2.4), "timber")
    for i, x in enumerate((-4.1, -1.4, 1.4, 4.1)):  # four stalls: dark openings with half doors on the front (-y) side
        m.box((x, -2.25, 1.9), (2.0, 0.12, 1.8), "dark")
        m.box((x, -2.35, 1.3), (1.96, 0.12, 0.9), "timber_light")
    m.prism_x([(-2.9 + 0.6, 3.4), (3.5 + 0.6, 3.4), (0.6, 5.2)], -6.2, 6.2, "tile")
    m.box((-5.86, 0.6, 2.2), (0.14, 1.6, 1.6), "dark")  # loft door in the end
    m.box((-5.88, 0.6, 3.1), (0.2, 1.8, 0.2), "timber")
    m.box((0, -3.0, 0.35), (8.0, 0.5, 0.5), "timber")  # trough
    m.box((0, -3.0, 0.15), (7.9, 0.2, 0.3), "timber_light")
    for x in (-3.5, 0.0, 3.5):  # hitching rail
        m.box((x, -3.8, 0.8), (0.18, 0.18, 1.6), "timber")
    m.box((0, -3.8, 1.4), (8.0, 0.14, 0.14), "timber")
    m.box((4.3, 2.0, 4.7), (0.9, 0.9, 1.4), "stone_light")  # chimney
    m.box((-5.9, 3.0, 4.0), (0.14, 0.14, 2.0), "timber_light")  # banner on the end
    m.panel(-5.9, [(3.0 - 0.07, 5.0), (3.0 - 1.1, 5.0), (3.0 - 1.1, 3.7), (3.0 - 0.6, 4.1), (3.0 - 0.07, 3.7)], 0.06, "team")


@piece("smithy")
def smithy(m):
    """10 x 7 x 6: a low stone forge with a slate roof, a big stone chimney on the back, an open front (-x) with the
    forge, an anvil on a stump, a water barrel and a heap of ingots and charcoal."""
    m.box((0, 0, 0.4), (10.0, 7.0, 1.6), "stone_dark")
    m.box((1.0, 0, 2.4), (8.0, 6.6, 2.4), "stone")
    for y in (-3.3, 3.3):  # open lean-to front: posts and roof
        m.box((-4.4, y, 1.7), (0.3, 0.3, 3.0), "timber")
    m.box((-3.4, 0, 3.15), (3.6, 7.0, 0.2), "timber")
    m.prism_x([(-3.5, 3.1), (3.5, 3.1), (0, 4.6)], -4.6, -2.2, "slate")
    gable(m, 4.0, 3.3, 3.6, 1.9, 0.5, "slate", x_over=0.4)
    m.box((3.4, 0, 4.7), (1.6, 1.8, 5.4), "stone_dark", taper=0.8)  # chimney
    m.box((3.4, 0, 7.4), (1.4, 1.6, 0.3), "stone_light")
    m.box((-2.9, 0, 2.2), (0.12, 2.2, 1.9), "dark")  # the forge mouth
    m.box((-3.0, 0, 1.3), (0.5, 2.6, 0.5), "rust")  # glow bed
    m.box((-5.2, -1.6, 0.4), (0.9, 0.5, 0.5), "iron")  # anvil on a stump
    m.box((-5.2, -1.6, 0.0), (0.8, 0.8, 0.5), "timber", taper=0.85)
    m.box((-5.2, -1.6, 0.8), (1.2, 0.45, 0.25), "iron")
    for (x, y, r) in ((-5.3, 1.6, 0.45), (-4.4, 2.4, 0.4)):  # barrel and crate
        m.box((x, y, r), (r * 2, r * 2, r * 2), "timber")
        m.box((x, y, r), (r * 2.15, r * 2.15, 0.1), "iron")
    for i in range(3):  # ingots
        m.box((-5.0 + i * 0.3, 0.6, 0.2 + 0.0), (0.5, 0.2, 0.2), "iron")
    m.box((-5.0, 0.6, 0.4), (0.5, 0.2, 0.2), "iron")
    m.box((-4.9, 3.0, 1.6), (0.14, 0.14, 3.2), "timber_light")  # banner pole and banner
    m.panel(-4.9, [(3.0 - 0.07, 3.2), (3.0 - 1.0, 3.2), (3.0 - 1.0, 2.0), (3.0 - 0.55, 2.4), (3.0 - 0.07, 2.0)], 0.06, "team")


@piece("farm")
def farm(m):
    """12 x 8 x 5: a barn with a thatch roof at the back (+x), a plot of furrows with a scarecrow in front, a haystack
    and a fence post run along the -y edge."""
    m.box((0, 0, 0.0), (12.0, 8.0, 0.16), "mud")
    m.box((3.48, 0, 0.5), (4.96, 7.0, 1.0), "stone_dark")  # barn
    m.box((3.5, 0, 2.0), (4.8, 6.8, 2.2), "timber_light")
    for y in (-3.2, 3.2):
        for x in (1.3, 3.5, 5.7):
            m.box((x, y, 2.0), (0.25, 0.25, 2.2), "timber")
    m.prism_x([(-4.0, 3.1), (4.0, 3.1), (0, 5.4)], 1.0, 6.0, "thatch")
    m.box((1.05, 0, 1.6), (0.12, 2.4, 2.6), "timber")  # big door
    m.box((1.0, 0, 1.6), (0.08, 0.1, 2.6), "iron")
    for i in range(5):  # furrows
        m.box((-3.2, -3.0 + i * 1.5, 0.2), (5.2, 0.45, 0.25), "thatch")
        m.box((-3.2, -2.25 + i * 1.5, 0.12), (5.2, 0.3, 0.1), "mud")
    m.box((-1.0, 0.0, 0.85), (0.14, 0.14, 1.7), "timber_light")  # scarecrow
    m.box((-1.0, 0.0, 1.35), (0.1, 1.3, 0.12), "timber_light")
    m.box((-1.0, 0.0, 1.85), (0.4, 0.4, 0.4), "cloth")
    m.box((-1.0, 0.0, 1.5), (0.3, 0.5, 0.7), "cloth_dark", taper=0.8)
    m.box((-4.8, 2.9, 0.7), (1.8, 1.8, 1.4), "thatch", taper=0.6)  # haystacks
    m.box((-4.8, 2.9, 1.5), (1.0, 1.0, 0.6), "thatch", taper=0.4)
    m.box((-4.6, -3.2, 0.5), (1.0, 1.0, 0.8), "thatch", taper=0.6)
    for x in (-5.5, -3.0, -0.5):  # fence along the -y edge
        m.box((x, -3.9, 0.6), (0.14, 0.14, 1.2), "timber")
    m.box((-3.0, -3.9, 0.7), (5.4, 0.1, 0.1), "timber")
    m.box((-3.0, -3.9, 1.0), (5.4, 0.1, 0.1), "timber")


@piece("door")
def door(m):
    """3.2 x 2.6 x 3.8: a stair door in the wall's inner face (BattleSim stair doors, CityLayouts.stair_spots). The origin
    is on the face at the door's middle, the front (the town) towards -X, the back 0.8 m into the battered wall: two
    piers, a lintel, a pointed arch over a dark opening, one timber leaf swung open into the town, a step."""
    for s in (-1, 1):
        m.box((-0.15, s * 1.25, 1.4), (1.3, 0.7, 3.4), "stone")
        m.box((-0.2, s * 1.25, 0.1), (1.45, 0.85, 0.6), "stone_dark")
        tri = [(s * 0.9, 2.6), (s * 0.9, 3.15), (0.0, 3.15)]  # the arch's shoulders, one winding on both sides
        m.prism_x(tri if s > 0 else tri[::-1], -0.75, 0.5, "stone")
    m.box((-0.15, 0, 3.4), (1.3, 3.2, 0.6), "stone")
    m.box((-0.2, 0, 3.75), (1.45, 3.4, 0.12), "stone_light")
    m.box((0.45, 0, 1.6), (0.3, 1.8, 3.2), "dark")
    door_leaf(m, (-1.4, 0.85, 1.3), (1.5, 0.1, 2.5), straps=False)
    m.box((-1.0, 0, 0.08), (0.9, 2.2, 0.16), "stone_dark")


# ================================================================ styles (phase 8 Part 5)
# The Dead: black barrow stone, bone, crypts. The Beasts: logs, totems, hide. The Cult: dark brick, braziers, iron.
# Everything a style adds stays inside the Humans' bounds of the piece (the sim never changes for a kit); main() checks it.
BASE_PALETTE = dict(PALETTE)
LIGHTEN = {"humans": 1.3, "dead": 1.75, "beasts": 1.25, "cult": 1.4, "crown": 1.25}
LIT = ("stone", "stone_dark", "stone_wet", "timber", "timber_light", "plaster", "thatch", "slate", "tile", "cloth")
PALETTES = {
    "humans": {},
    "dead": {
        "stone": "#2d2f34", "stone_dark": "#1a1b1e", "stone_light": "#4a4d54", "stone_wet": "#212327", "timber": "#231a13",
        "timber_light": "#3a2d21", "plaster": "#47433e", "thatch": "#34312b", "slate": "#1f2227", "tile": "#2a2a31",
        "rust": "#4a3224", "iron": "#2b2d31", "cloth": "#3d3b38", "cloth_dark": "#26252a", "bone": "#b3aa90",
    },
    "beasts": {
        "stone": "#5b4630", "stone_dark": "#33261a", "stone_light": "#7a6244", "stone_wet": "#2a2418", "timber": "#4a3320",
        "timber_light": "#6b4d2e", "plaster": "#7d6a4a", "thatch": "#6e5a3a", "slate": "#3d3226", "tile": "#5a4630",
        "rust": "#7a3a1e", "iron": "#3a3836", "cloth": "#6a5a3c", "cloth_dark": "#3e3426", "bone": "#b0a68a",
    },
    "cult": {
        "stone": "#4a2c27", "stone_dark": "#2f1c19", "stone_light": "#6a423a", "stone_wet": "#241513", "timber": "#2a1e17",
        "timber_light": "#46342a", "plaster": "#5a4538", "thatch": "#3a2f26", "slate": "#2a2326", "tile": "#3a2322",
        "rust": "#8a4418", "iron": "#26262b", "cloth": "#6a2a24", "cloth_dark": "#3a1c1a",
    },
    "crown": {  # limewash on ochre stone, red tile, brass
        "stone": "#8f8266", "stone_dark": "#5a4a35", "stone_light": "#a5966f", "stone_wet": "#453a2a", "timber": "#3a2618",
        "timber_light": "#6a4a2c", "plaster": "#9a8d70", "thatch": "#5c3b28", "slate": "#533325", "tile": "#5f3a27",
        "rust": "#7a4418", "iron": "#33343a", "cloth": "#6a5a38", "cloth_dark": "#3a3226",
    },
}
BASE = dict(PIECES)        # key -> the Humans' function
REPLACE, DECOR = {}, {}    # (style, key) -> a function(m): a whole new build, or detail added after the base one
STYLE = "humans"


def styled(style, key, replace=False):
    def deco(fn):
        (REPLACE if replace else DECOR)[(style, key)] = fn
        return fn
    return deco


def _ring(c, r, z, n, ex=1.0, ey=1.0):
    return [V((c[0] + r * ex * cos(2 * pi * i / n), c[1] + r * ey * sin(2 * pi * i / n), z)) for i in range(n)]


def post(m, c, r, h, col, n=6, tip=0.0, top=1.0):
    """An upright log or pole, its base at c, h high, a pointed end `tip` above that."""
    rings = [_ring(c, r, c[2], n), _ring(c, r * top, c[2] + h, n)]
    if tip:
        rings.append([V((c[0], c[1], c[2] + h + tip))])
    m.solid(rings, col)


def cone(m, c, r, h, col, n=5, rot=(0, 0, 0)):
    """A spike, base at c, pointing up (turned by rot degrees about c)."""
    m.solid([_ring(c, r, c[2], n), [V((c[0], c[1], c[2] + h))]], col, rot=rot, pivot=c)


def skull(m, c, s, col="bone"):
    """A man's skull `s` wide (skulls.py, thinned out) looking towards -x, dark in the depths."""
    me, k = skulls.mesh("man", 420), s * .75
    at = [m.bm.verts.new((c[0] + v.co.y * k, c[1] - v.co.x * k, c[2] + v.co.z * k)) for v in me.vertices]
    for f in me.polygons:
        m._face([at[i] for i in f.vertices], "dark" if skulls.deep("man", f.center) else col)


def brazier(m, c, s=1.0, flame="flame"):
    """An iron bowl on a pole with embers and a flame: 1.9 s high."""
    x, y, z = c
    m.box((x, y, z + 0.6 * s), (0.14 * s, 0.14 * s, 1.2 * s), "iron")
    m.box((x, y, z + 1.3 * s), (0.7 * s, 0.7 * s, 0.35 * s), "iron", taper=1.5)
    m.box((x, y, z + 1.5 * s), (0.58 * s, 0.58 * s, 0.1 * s), "ember")
    cone(m, (x, y, z + 1.55 * s), 0.25 * s, 0.35 * s, flame, n=4)


def totem(m, c, h, r=0.45):
    """A carved pole h high (horns included), the face towards -x, painted bands, arms and a pair of horns."""
    x, y, z = c
    body = h - 0.5
    n = max(int(body / 1.5), 2)
    seg = body / n
    m.box((x, y, z + body / 2), (1.5 * r, 1.5 * r, body - 0.4), "timber")  # the core: the blocks hung over each other
    for i in range(n):
        m.box((x, y, z + (i + 0.5) * seg), (2 * r, 2 * r, seg * 0.94), "timber_light" if i % 2 else "timber")
        m.box((x - r, y, z + (i + 0.5) * seg), (0.08, r * 1.3, seg * 0.38), "paint" if i % 2 else "bone")
    m.box((x, y, z + body * 0.55), (0.14, r * 5, 0.26), "timber_light")  # arms
    for s in (-1, 1):
        cone(m, (x, y + s * r * 0.6, z + body), 0.13, 0.5, "bone", n=4, rot=(s * 28, 0, 0))


def tusk_post(m, x, y, h):
    cone(m, (x, y, 0), 0.22, h, "bone")
    skull(m, (x - 0.25, y, h * 0.5), 0.42)


def totem_post(m, x, y, h):
    totem(m, (x, y, 0), h, 0.28)


def brazier_post(m, x, y, h):
    brazier(m, (x, y, 0), min(h / 1.9, 1.0))


def lamp_post(m, x, y, h):
    m.box((x, y, h * 0.45), (0.16, 0.16, h * 0.9), "timber")
    m.box((x, y, h * 0.9), (0.4, 0.4, 0.3), "brass", taper=0.7)
    m.pyramid((x, y, h * 0.9 + 0.15), (0.5, 0.5), 0.3, "iron")


def sun(m, x, y, z, r):
    """A brass sun on a wall that looks away from x = 0: a disc and eight rays."""
    s = 1 if x < 0 else -1
    disc = lambda q, d: [V((q, y + d * cos(2 * pi * i / 10), z + d * sin(2 * pi * i / 10))) for i in range(10)]
    m.solid([disc(x + s * 0.25, r * 0.55), disc(x - s * 0.12, r * 0.5)], "brass")  # from inside the wall, which leans back
    for i in range(8):
        a = i * pi / 4
        u, v = V((0, cos(a), sin(a))), V((0, -sin(a), cos(a)))
        c = V((x, y, z))
        base = [c + u * r * 0.62 + v * r * 0.14, c + u * r * 0.62 - v * r * 0.14, c + u * r]
        m.solid([[p + V((s * 0.25, 0, 0)) for p in base], [p + V((-s * 0.09, 0, 0)) for p in base]], "brass")


def stack(m, x, y, z, h, r=0.4):
    """A chimney of riveted iron with brass bands."""
    m.solid([_ring((x, y), r * 1.1, z, 8), _ring((x, y), r * 0.85, z + h, 8)], "iron")
    for q in (0.35, 0.96):
        w = r * (1.1 - 0.25 * q) + 0.05
        m.solid([_ring((x, y), w, z + h * q - 0.09, 8), _ring((x, y), w, z + h * q + 0.09, 8)], "brass")


POSTS = {"dead": tusk_post, "beasts": totem_post, "cult": brazier_post, "crown": lamp_post}
FOOT = ("house", "barracks", "market", "range", "stable", "smithy", "farm", "sanctum", "workshop")  # get corner posts
_human = {}


def human_bounds(key):
    """The Humans' piece's bounds, built once."""
    if key not in _human:
        k = Kit(key)
        BASE[key](k)
        _human[key] = k.bounds()
        k.bm.free()
    return _human[key]


def _building_posts(key):
    def f(m):
        lo, hi = human_bounds(key)
        hx, hy = (hi[0] - lo[0]) / 2 - 0.9, (hi[1] - lo[1]) / 2 - 0.9  # inside the Humans' bounds, room for the post's width
        cx, cy = (hi[0] + lo[0]) / 2, (hi[1] + lo[1]) / 2
        h = min(max(hi[2] * 0.5, 2.0), 3.5)
        for sx in (-1, 1):
            for sy in (-1, 1):
                POSTS[STYLE](m, cx + sx * hx, cy + sy * hy, h)
    return f


def _crest(m, col, z=5.22, h=0.75):
    """Spikes along the wall walk, between the merlons."""
    for x in (-2.8, 2.8):  # never on the walkway itself: the defenders stand there
        for y in (0, 2):
            cone(m, (x, y, z), 0.14, h, col, n=4)


# ---- the Dead
@styled("dead", "wall")
def dead_wall(m):
    _crest(m, "bone")
    for y in (-1.2, 1.2):
        skull(m, (-3.62, y, 3.2), 0.42)


@styled("dead", "gate")
@styled("dead", "gate_open")
def dead_gate(m):
    for sx in (-1, 1):
        for sy in (-1, 1):
            cone(m, (sx * 2.2, sy * 2.6, 6.46), 0.16, 0.5, "bone", n=4)
    skull(m, (-3.95, 0, 5.3), 0.45)


@styled("dead", "tower")
def dead_tower(m):
    for sx in (-1, 1):
        for sy in (-1, 1):
            cone(m, (sx * 2.4, sy * 2.4, 9.4), 0.13, 0.6, "bone", n=4)
    skull(m, (-2.7, 0, 5.4), 0.5)


@styled("dead", "keep")
def dead_keep(m):
    for sx in (-1, 0, 1):
        for sy in (-1, 1):
            cone(m, (sx * 3.4, sy * 3.4, 13.0), 0.2, 0.85, "bone", n=4)
    for y, x in ((-2.4, -7.3), (2.4, -7.3), (-2.9, -7.35), (2.9, -7.35)):  # the crypt door's heaps of skulls
        skull(m, (x, y, 1.58), 0.45)
    for s in (-1, 1):  # corpse-light pillars
        m.box((-7.4, s * 1.9, 2.0), (0.4, 0.4, 1.2), "stone_light")
        m.box((-7.4, s * 1.9, 2.75), (0.3, 0.3, 0.3), "glow")


# ---- the Cult
@styled("cult", "wall")
def cult_wall(m):
    _crest(m, "iron", h=0.7)
    brazier(m, (0, 0, 5.22), 0.4)


@styled("cult", "gate")
@styled("cult", "gate_open")
def cult_gate(m):
    for sx in (-1, 1):
        for sy in (-1, 1):
            cone(m, (sx * 2.2, sy * 2.6, 6.46), 0.16, 0.5, "iron", n=4)
    for s in (-1, 1):
        brazier(m, (-1.5, s * 1.6, 6.46), 0.28)


@styled("cult", "tower")
def cult_tower(m):
    for sx in (-1, 1):
        for sy in (-1, 1):
            cone(m, (sx * 2.4, sy * 2.4, 9.4), 0.13, 0.6, "iron", n=4)
    brazier(m, (0, 0, 9.4), 0.3)


@styled("cult", "keep")
def cult_keep(m):
    for sx in (-1, 1):
        for sy in (-1, 1):
            brazier(m, (sx * 3.4, sy * 3.4, 13.0), 0.45)
    for s in (-1, 1):
        brazier(m, (-7.45, s * 2.2, 1.4), 0.9)
        for x, z in ((-7.28, 4.4), (-6.88, 5.6)):  # iron spikes over the door, out of the door and of the wall above
            cone(m, (x, s * 1.0, z), 0.1, 0.5, "iron", n=4, rot=(0, -90, 0))


# ---- the Sun-Forged Crown: small brass suns, a chimney over every place where metal is worked
@styled("crown", "wall")
def crown_wall(m):
    for x in (-3.66, 3.66):  # the kit does not know which face is the outer one
        sun(m, x, 0, 3.4, 0.75)
    for x in (-2.8, 2.8):  # tiles on the merlons
        for y in (-1.0, 1.0):
            m.box((x, y, 6.02), (1.1, 1.3, 0.06), "tile")


@styled("crown", "gate")
@styled("crown", "gate_open")
def crown_gate(m):
    sun(m, -3.98, 0, 5.4, 0.8)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box((sx * 2.2, sy * 2.6, 6.6), (0.36, 0.36, 0.3), "brass", taper=0.6)


@styled("crown", "tower")
def crown_tower(m):
    sun(m, -2.62, 0, 5.6, 0.8)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box((sx * 2.4, sy * 2.4, 9.65), (0.3, 0.3, 0.5), "brass", taper=0.5)


@styled("crown", "keep")
def crown_keep(m):
    sun(m, -4.66, 0, 11.6, 1.35)
    for s in (-1, 1):
        stack(m, 2.6, s * 2.6, 12.9, 1.05, 0.55)
        m.box((-7.2, s * 2.3, 2.2), (0.5, 0.5, 1.7), "stone_light")  # lamps beside the door
        m.box((-7.2, s * 2.3, 3.2), (0.4, 0.4, 0.4), "brass", taper=0.7)


# ---- the Beasts: a log palisade, watch towers, hide tents, a great long hall
@styled("beasts", "wall", replace=True)
def beast_wall(m):
    m.prism_y([(-4.0, -0.5), (4.0, -0.5), (3.88, 1.2), (-3.88, 1.2)], -2, 2, "stone_dark")   # the earth bank
    m.prism_y([(-3.88, 1.2), (3.88, 1.2), (3.4, 5.2), (-3.4, 5.2)], -2, 2, "timber")           # the log core
    m.box((0, 0, 5.22), (5.2, 4.0, 0.08), "timber_light")                                         # the walk
    for s in (-1, 1):
        for i in range(8):
            y = -1.75 + i * 0.5
            post(m, (s * 3.5, y, 0.9), 0.24, 4.3, "stone" if i % 2 else "stone_light")           # the facing logs
            post(m, (s * 2.65, y, 5.2), 0.22, 0.45, "stone_light" if i % 2 else "stone", tip=0.35)  # the parapet, pointed
        m.box((s * 3.78, 0, 3.0), (0.1, 4.0, 0.15), "hide_dark")                                  # a lashing
        m.box((s * 3.78, 0, 4.4), (0.1, 4.0, 0.15), "hide_dark")


@styled("beasts", "gate")
@styled("beasts", "gate_open")
def beast_gate(m):
    for sx in (-1, 1):
        for i in range(6):
            post(m, (sx * 2.2, -2.5 + i, 6.42), 0.2, 0.3, "stone_light", tip=0.25)  # pointed logs on the deck
    for s in (-1, 1):  # horned skulls on the gate's front
        skull(m, (-3.95, s * 2.5, 5.0), 0.45)
        cone(m, (-3.95, s * 2.5 + s * 0.25, 5.2), 0.1, 0.5, "bone", n=4, rot=(s * 40, 0, 0))
    m.box((-4.0, 0, 5.3), (0.1, 3.2, 0.3), "paint")


@styled("beasts", "tower", replace=True)
def beast_tower(m):
    m.box((0, 0, 0.45), (6.0, 6.0, 1.9), "stone_dark", taper=0.97)
    m.box((0, 0, 5.0), (5.4, 5.4, 7.2), "timber", taper=0.95)
    m.box((0, 0, 9.0), (6.2, 6.2, 0.8), "timber_light")
    for i in range(8):
        u = -2.45 + i * 0.7
        col = "stone" if i % 2 else "stone_light"
        for s in (-1, 1):
            post(m, (s * 2.62, u, 1.4), 0.3, 7.2, col)
            post(m, (u, s * 2.62, 1.4), 0.3, 7.2, col)
    for i in range(11):
        u = -3.0 + i * 0.6
        for s in (-1, 1):
            post(m, (s * 3.0, u, 9.4), 0.2, 0.4, "stone_light", tip=0.2)
            if 0 < i < 10:  # the corners have their post already
                post(m, (u, s * 3.0, 9.4), 0.2, 0.4, "stone_light", tip=0.2)
    m.box((-2.96, 0, 3.4), (0.2, 3.0, 0.12), "iron")
    m.panel(-3.05, [(-0.7, 3.35), (0.7, 3.35), (0.7, 1.4), (0.0, 1.9), (-0.7, 1.4)], 0.06, "team")


@styled("beasts", "house", replace=True)
def beast_house(m):
    lo, hi = human_bounds("house")
    hx, hy, top = (hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2, hi[2]
    m.box((0, 0, lo[2] + 0.3), (hx * 2, hy * 2, 0.6), "stone_dark")                           # a trodden mound
    z0 = lo[2] + 0.6
    base_r, tip_r, height = hx - 0.15, 0.12, top - 1.3 - z0
    turn = lambda rx, ry, z: [V((rx * cos(2 * pi * (i + 0.5) / 8), ry * sin(2 * pi * (i + 0.5) / 8), z)) for i in range(8)]
    m.solid([turn(base_r, hy - 0.15, z0), turn(tip_r, 0.1, top - 1.3)], "hide")  # a flat side to the door at -x
    face_x = lambda z: -cos(pi / 8) * (base_r + (tip_r - base_r) * (z - z0) / height)
    lean = degrees(atan2(cos(pi / 8) * (base_r - tip_r), height))
    low, high = turn(base_r, hy - 0.15, z0), turn(tip_r, 0.1, top - 1.3)
    for face, (u0, u1, v0, v1) in ((1, (0.2, 0.7, 0.12, 0.45)), (3, (0.3, 0.85, 0.3, 0.55)), (5, (0.15, 0.65, 0.2, 0.5)), (7, (0.25, 0.75, 0.08, 0.34))):
        # patches of darker hide, sewn flat on a side of the tent (as blocks they stood out of it)
        l0, l1, h0, h1 = low[face - 1], low[face % 8], high[face - 1], high[face % 8]
        out = (l1 - l0).cross(h0 - l0).normalized()
        quad = [l0.lerp(l1, u).lerp(h0.lerp(h1, u), v) for u, v in ((u0, v0), (u1, v0 + 0.05), (u1 - 0.08, v1), (u0 + 0.05, v1 - 0.04))]
        m.solid([[q - out * 0.02 for q in quad], [q + out * 0.04 for q in quad]], "hide_dark")
    for a in (0.3, 1.9, 3.4, 5.0):  # crossed poles through the top: each leans out to its own side
        m.solid([[V((cos(a) * r + dx, sin(a) * r + dy, z)) for dx, dy in ((0.07, 0), (0, 0.07), (-0.07, 0), (0, -0.07))]
                for r, z in ((-0.12, top - 2.4), (0.55, top - 0.2))], "timber_light")
    cone(m, (0, 0, top - 1.4), 0.12, 1.4, "timber_light", n=4)
    m.box((face_x(z0 + 1.1) - 0.02, 0, z0 + 1.1), (0.12, 1.3, 2.2 / cos(rad(lean))), "dark", rot=(0, lean, 0))   # the flap, open
    skull(m, (face_x(z0 + 2.5) - 0.1, 0, z0 + 2.5), 0.4)


@styled("beasts", "keep", replace=True)
def beast_keep(m):
    m.box((0, 0, 0.45), (16.9, 16.9, 1.9), "stone_dark", taper=0.97)                         # the mound
    m.box((0, 0, 4.2), (14, 9.0, 4.6), "timber")                                                # the long hall
    for i in range(14):
        u = -6.5 + i
        for s in (-1, 1):
            post(m, (u, s * 4.65, 1.9), 0.3, 4.3, "stone" if i % 2 else "stone_light")
    gable(m, 7.0, 4.6, 6.5, 3.6, 0.6, "thatch", x_over=0.5)                                      # a steep hide roof
    m.box((-7.05, 0, 3.0), (0.2, 2.6, 3.4), "dark")                                             # the doorway
    m.box((-7.2, 0, 4.9), (0.2, 3.4, 0.4), "paint")
    for sx in (-1, 1):                                                                           # the four great totems
        for sy in (-1, 1):
            totem(m, (sx * 7.2, sy * 7.2, 0.5), 13.5, 0.55)
    for s in (-1, 1):                                                                            # crossed horns over the door
        cone(m, (-7.4, s * 0.8, 6.6), 0.18, 2.4, "bone", n=5, rot=(s * -20, 0, 0))
    for i in range(15):                                                                          # the stockade round the mound's edge
        u = -7.0 + i
        for s in (-1, 1):
            if abs(u) < 5.9:
                post(m, (u, s * 7.6, 1.4), 0.2, 0.9, "stone_light", tip=0.3)
                post(m, (s * 7.6, u, 1.4), 0.2, 0.9, "stone_light", tip=0.3)
    for y in (-1.3, 1.3):  # brackets that hold the banner pole to the wall
        m.box((-7.0, y, 8.6), (0.7, 0.1, 0.1), "iron")
    m.box((-7.3, 0, 8.6), (0.12, 3.0, 0.12), "iron")
    m.panel(-7.3, [(-1.0, 8.55), (1.0, 8.55), (1.0, 5.4), (0.0, 6.2), (-1.0, 5.4)], 0.08, "team")


for _style in POSTS:  # the other buildings: a post at each corner of the footprint, in the faction's style
    for _key in FOOT:
        if (_style, _key) not in REPLACE:
            DECOR[(_style, _key)] = _building_posts(_key)


def graveyard(m):
    """12 x 8 x 3.6, the Dead's only (OWN): a barrow with a black doorway and bone spikes at the back (+x), three rows of
    graves, some leaning, and a broken fence of posts round them."""
    m.box((0, 0, 0.0), (12.0, 8.0, 0.16), "mud")
    m.prism_x([(-3.5, 0.0), (3.5, 0.0), (0.0, 2.9)], 0.9, 5.9, "thatch")
    for x in (1.6, 3.4, 5.2):
        cone(m, (x, 0, 2.6), 0.2, 1.0, "bone", n=4)
    m.box((0.8, 0, 1.0), (0.7, 2.6, 2.0), "stone_light")  # the doorway
    m.box((0.45, 0, 0.85), (0.1, 1.4, 1.5), "dark")
    skull(m, (0.5, 0, 2.25), 0.6)
    for i, x in enumerate((-5.0, -3.3, -1.6)):
        for j, y in enumerate((-2.9, -1.0, 1.0, 2.9)):
            lean = ((i * 3 + j * 5) % 5 - 2) * 5
            m.box((x + 0.6, y, 0.15), (1.0, 0.8, 0.22), "thatch")  # the mound
            m.box((x, y, 0.55), (0.22, 0.8, 1.0), "stone_light", rot=(0, lean, 0), pivot=(x, y, 0))
            m.box((x, y, 1.15), (0.22, 0.8, 0.25), "stone_light", taper=0.5, rot=(0, lean, 0), pivot=(x, y, 0))
    for x in (-5.8, -4.0, -2.2, -0.4):  # the fence, a rail missing
        for s in (-1, 1):
            m.box((x, s * 3.85, 0.6), (0.16, 0.16, 1.2), "timber_light")
    m.box((-4.0, -3.85, 0.9), (3.6, 0.1, 0.12), "timber")
    m.box((-2.2, 3.85, 0.9), (3.6, 0.1, 0.12), "timber")


def coal_mine(m):
    """12 x 8 x 7, the Crown's only (OWN): a hill of spoil at the back (+x) with a timbered mouth, rails out of it with a tub of coal, the
    winding tower over the shaft with its wheel, heaps of coal and an engine house with a chimney."""
    m.box((0, 0, 0.0), (12.0, 8.0, 0.16), "mud")
    m.solid([[V((x, y, 0.05)) for x, y in ((1.2, -3.8), (5.9, -3.8), (5.9, 1.4), (1.2, 1.4))], [V((x, y, 3.0)) for x, y in ((2.6, -2.4), (5.0, -2.6), (5.0, 0.4), (2.6, 0.2))]], "stone_wet")
    m.box((1.5, -1.2, 1.1), (1.0, 2.6, 2.2), "stone_dark")
    m.box((0.96, -1.2, 0.95), (0.1, 1.6, 1.7), "dark")  # the mouth
    for y in (-2.1, -0.3):
        m.box((0.88, y, 1.0), (0.24, 0.24, 1.9), "timber_light")
    m.box((0.88, -1.2, 2.0), (0.28, 2.3, 0.26), "timber_light")
    for y in (-1.6, -0.8):  # rails on sleepers
        m.box((-2.0, y, 0.2), (5.8, 0.1, 0.1), "iron")
    for i in range(7):
        m.box((-4.6 + i * 0.9, -1.2, 0.12), (0.2, 1.3, 0.1), "timber")
    for x in (-2.1, -1.1):  # a tub on them
        for y in (-1.6, -0.8):
            m.box((x, y, 0.38), (0.4, 0.12, 0.4), "iron")
    m.box((-1.6, -1.2, 0.85), (1.7, 1.0, 0.7), "timber_light", taper=1.15)
    m.box((-1.6, -1.2, 1.25), (1.5, 0.9, 0.35), "coal", taper=0.5)
    for x, y in ((-4.4, 1.2), (-4.4, 3.2), (-2.4, 1.2), (-2.4, 3.2)):  # the winding tower: four legs, a deck, a wheel
        m.solid([[V((x + a, y + b, 0)) for a, b in ((-.14, -.14), (.14, -.14), (.14, .14), (-.14, .14))],
                 [V((-3.4 + (x + 3.4) * .45 + a, 2.2 + (y - 2.2) * .45 + b, 5.3)) for a, b in ((-.12, -.12), (.12, -.12), (.12, .12), (-.12, .12))]], "timber")
    m.box((-3.4, 2.2, 5.35), (1.5, 1.5, 0.2), "timber_light")
    m.box((-3.4, 2.2, 2.6), (1.7, 1.7, 0.16), "timber_light")
    for s in (-1, 1):
        m.box((-3.4, 2.2 + s * 0.35, 5.85), (0.2, 0.14, 0.9), "timber")
    wheel = lambda y, r: [V((-3.4 + r * cos(2 * pi * i / 12), y, 6.2 + r * sin(2 * pi * i / 12))) for i in range(12)]
    m.solid([wheel(2.1, 0.75), wheel(2.3, 0.75)], "brass")
    m.box((-3.4, 2.2, 0.3), (1.5, 1.5, 0.5), "stone_dark")  # the shaft's collar
    m.box((-3.4, 2.2, 0.57), (1.0, 1.0, 0.06), "dark")
    m.box((-3.4, 2.2, 3.0), (0.06, 0.06, 5.2), "iron")  # the rope
    m.box((1.6, 2.7, 1.2), (3.0, 2.2, 2.4), "plaster")  # the engine house
    m.prism_x([(1.4, 2.4), (4.0, 2.4), (2.7, 3.5)], -0.1, 3.3, "tile")
    m.box((0.06, 2.7, 0.95), (0.1, 0.9, 1.7), "timber")
    stack(m, 2.4, 2.7, 2.9, 3.0, 0.36)
    for x, y, r in ((-5.0, -3.0, 0.9), (-3.4, -3.2, 0.7), (4.6, 3.0, 0.9)):  # coal in heaps
        m.solid([_ring((x, y), r, 0.05, 7), _ring((x, y), r * 0.5, r * 0.75, 7), [V((x, y, r * 0.95))]], "coal")


OWN = {"dead": {"graveyard": graveyard}, "crown": {"coal_mine": coal_mine}}  # pieces only one style has


def styled_fn(key, style):
    base = REPLACE.get((style, key), BASE[key])
    extra = DECOR.get((style, key))
    if not extra:
        return base

    def f(m):
        base(m)
        extra(m)
    return f


def set_style(style):
    """Colours and shapes of `style` from now on, also for the module-level piece functions the picture script calls."""
    global STYLE
    STYLE = style
    PALETTE.clear()
    PALETTE.update(BASE_PALETTE)
    PALETTE.update(PALETTES[style])
    for key in LIT: # the colours above were picked before the battle light (phase 10 Part 4); from above they read as black
        h = PALETTE[key].lstrip("#")
        PALETTE[key] = "#" + "".join("%02x" % min(255, round(int(h[i:i + 2], 16) * LIGHTEN[style])) for i in (0, 2, 4))
    for key, fn in BASE.items():
        globals()[fn.__name__] = styled_fn(key, style)
    PIECES.clear()
    PIECES.update({key: styled_fn(key, style) for key in BASE})
    PIECES.update(OWN.get(style, {}))


# ================================================================ export
def export(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    path = os.path.join(OUT_DIR, ob["key"] + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True)
    return path


def render(objs):
    """One three-quarter preview per piece (Cycles), build/preview/city_<piece>.png."""
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    use_gpu(sc)
    sc.render.resolution_x, sc.render.resolution_y = 1000, 700
    bpy.ops.mesh.primitive_plane_add(size=200)
    bpy.ops.object.light_add(type="SUN", location=(4, -6, 10), rotation=(rad(50), 0, rad(35)))
    bpy.context.active_object.data.energy = 4.0
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.35, 0.40, 1)
    for key, ob in objs.items():
        for o in objs.values():
            o.hide_render = o is not ob
        d = max(ob.dimensions) * 1.9 + 4
        c = V((0, 0, ob.dimensions.z * 0.4))
        bpy.ops.object.camera_add(location=c + V((-0.7, -0.6, 0.45)).normalized() * d)
        cam = bpy.context.active_object
        cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.camera = cam
        sc.render.filepath = os.path.join(PREVIEW_DIR, "city_%s%s.png" % (STYLE + "_" if STYLE != "humans" else "", key))
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(cam)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--render", action="store_true")
    ap.add_argument("--style", default="humans", choices=list(PALETTES))
    args = ap.parse_args(argv)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    set_style(args.style)
    global OUT_DIR
    if args.style != "humans":
        OUT_DIR = os.path.join(OUT_DIR, args.style)
    os.makedirs(OUT_DIR, exist_ok=True)
    objs = {}
    for key, fn in PIECES.items():
        if args.only and key not in args.only.split(","):
            continue
        m = Kit(key)
        fn(m)
        objs[key] = ob = m.finish()
        export(ob)
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        d = ob.dimensions
        print("PIECE %-12s tris=%4d size=%.1f x %.1f x %.1f m" % (key, tris, d.x, d.y, d.z))
        if key in BASE and args.style != "humans":  # the sim never changes for a kit: the Humans' size, within 5 %
            lo, hi = human_bounds(key)
            for ax, want in zip("xyz", (hi[i] - lo[i] for i in range(3))):
                got = d["xyz".index(ax)]
                if abs(got - want) > want * 0.04:
                    print("WARN %s %s: %.2f against the Humans' %.2f" % (key, ax, got, want))
    if args.render:
        render(objs)


if __name__ == "__main__":
    main()
