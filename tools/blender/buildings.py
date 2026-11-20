"""Renders one picture per town building and level for the town screen: sepia Freestyle ink lines over a light wash,
transparent background, so the drawing sits on the parchment. Writes assets/ui/buildings/<key>_<level>.png, 512 x 512,
for every key in CampaignData.BUILDINGS and every level 0 (empty plot: stakes and rope) to its last.

Run:  blender -b -P tools/blender/buildings.py -- [--only keep,wall] [--samples N] [--size 512]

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
    if level == 2:  # a second wing, a taller banner, more racks
        ob = [part(slab(36, 24), -2, 2), part(city.barracks, 6, 0, sx=1.0), part(city.barracks, 6 - 4.0, -9.5, rz=0, s=1.0),
              part(fence(12, 14), -9, 0), part(rack, -6, 5.5), part(rack, -6, -5.5), part(dummy, -11, -3),
              part(dummy, -11, 3), part(dummy, -8, 0)]
        tall = lambda m: (m.box((0, 0, 4.0), (0.3, 0.3, 8.0), "timber_light"),
                          m.panel(0, [(-0.15, 7.8), (-2.6, 7.8), (-2.6, 3.8), (-1.4, 4.7), (-0.15, 3.8)], 0.08, "team"))
        ob.append(part(tall, -1, 6.5))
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


BUILDINGS = {"keep": (keep, 3), "barracks": (barracks, 2), "market": (market, 2), "wall": (wall, 2), "towers": (towers, 2),
             "range": (range_, 1), "stable": (stable, 2), "farm": (farm, 3), "smithy": (smithy, 2)}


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
    ap.add_argument("--samples", type=int, default=16)
    ap.add_argument("--size", type=int, default=512)
    args = ap.parse_args(argv)
    os.makedirs(OUT, exist_ok=True)
    cam = setup(args.size, args.samples)
    cam.rotation_euler = V((0.55, 0.45, -0.70)).to_track_quat("-Z", "Y").to_euler()  # from the front-left, above
    bpy.context.view_layer.update()
    fwd = cam.matrix_world.to_3x3() @ V((0, 0, -1))
    sc = bpy.context.scene
    for key, (fn, last) in BUILDINGS.items():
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
            sc.render.filepath = os.path.join(OUT, "%s_%d.png" % (key, lv))
            bpy.ops.render.render(write_still=True)
            print("BUILDING %s_%d %s" % (key, lv, os.path.getsize(sc.render.filepath)))
            clear()
            if lv == 0:
                cam.data.ortho_scale = max(hi[0] - lo[0], hi[1] - lo[1]) * 1.12
                cam.location = right * cx + up * cy - fwd * 200


main()
