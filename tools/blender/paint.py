"""Painted materials, shapes and the renderer that the picture scripts share (menu.py, town.py).

Call `start(haze)` first: it empties Blender and makes the materials. `haze` is (near, far, most, colour), or None for none.
"""
import bpy
import os
import random
import sys
from math import atan2, cos, degrees, pi, radians as rad, sin, tan

from bpy_extras.object_utils import world_to_camera_view
from mathutils import Euler, Matrix, Vector as V

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cycles_gpu import use_gpu  # noqa: E402

HAZE = None
NIGHT = None  # set before town_kit is imported: its haze in place of the town's (menu.py)
R = random.Random(4)


# ---- materials: noise colour and bump, fading into the night with the distance ----

def mat(name, col, rough=.8, metal=0, scale=6, stretch=(1, 1, 1), var=.45, bump=.3, emit=None, stones=None, blotch=None, rows=None):
    """`blotch` (colour, scale): a second colour in patches. `rows` (length, height): shingles or bricks in the plane of x and y."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.clear()
    out, mix = n.new("ShaderNodeOutputMaterial"), n.new("ShaderNodeMixShader")
    fog = n.new("ShaderNodeEmission")
    fog.name = "haze"
    fog.inputs[0].default_value = (*(HAZE[3] if HAZE else (0, 0, 0)), 1)
    l.new(fog.outputs[0], mix.inputs[2])
    l.new(mix.outputs[0], out.inputs[0])
    mix.inputs[0].default_value = 0
    if HAZE:
        far, cam = n.new("ShaderNodeMapRange"), n.new("ShaderNodeCameraData")
        far.inputs[1].default_value, far.inputs[2].default_value, far.inputs[4].default_value = HAZE[:3]
        l.new(cam.outputs["View Distance"], far.inputs[0])
        l.new(far.outputs[0], mix.inputs[0])
    tc, mp, nz, cr = (n.new("ShaderNode" + k) for k in ("TexCoord", "Mapping", "TexNoise", "ValToRGB"))
    mp.inputs["Scale"].default_value = stretch
    l.new(tc.outputs["Object"], mp.inputs[0])
    nz.inputs["Scale"].default_value, nz.inputs["Detail"].default_value, nz.inputs["Roughness"].default_value = scale, 9, .65
    l.new(mp.outputs[0], nz.inputs["Vector"])
    ramp = cr.color_ramp.elements
    ramp[0].position, ramp[1].position = .32, .7
    ramp[0].color, ramp[1].color = (*(V(col) * (1 - var)), 1), (*(V(col) * (1 + var)), 1)
    l.new(nz.outputs[0], cr.inputs[0])
    if emit:
        e = n.new("ShaderNodeEmission")
        e.name = "light"
        e.inputs[1].default_value = emit
        l.new(cr.outputs[0], e.inputs[0])
        l.new(e.outputs[0], mix.inputs[1])
        return m
    b = n.new("ShaderNodeBsdfPrincipled")
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    l.new(b.outputs[0], mix.inputs[1])
    colour, height = cr.outputs[0], nz.outputs[0]
    if blotch:
        bn, br, bm = (n.new("ShaderNode" + k) for k in ("TexNoise", "ValToRGB", "Mix"))
        bn.inputs["Scale"].default_value, bn.inputs["Detail"].default_value = blotch[1], 6
        l.new(tc.outputs["Object"], bn.inputs["Vector"])
        l.new(bn.outputs[0], br.inputs[0])
        br.color_ramp.elements[0].position, br.color_ramp.elements[1].position = .45, .6
        bm.data_type, bm.blend_type = "RGBA", "MIX"
        l.new(br.outputs[0], bm.inputs[0])
        l.new(colour, bm.inputs[6])
        bm.inputs[7].default_value = (*blotch[0], 1)
        colour = bm.outputs[2]
    if rows:
        bk, mu, ad = (n.new("ShaderNode" + k) for k in ("TexBrick", "Mix", "Math"))
        bk.inputs["Scale"].default_value, bk.inputs["Brick Width"].default_value, bk.inputs["Row Height"].default_value = 1, *rows
        bk.inputs["Mortar Size"].default_value, bk.inputs["Mortar Smooth"].default_value = rows[1] * .12, .6
        bk.inputs["Color1"].default_value, bk.inputs["Color2"].default_value, bk.inputs["Mortar"].default_value = (1, 1, 1, 1), (.62, .62, .62, 1), (.18, .18, .18, 1)
        l.new(mp.outputs[0], bk.inputs["Vector"])
        mu.data_type, mu.blend_type = "RGBA", "MULTIPLY"
        mu.inputs[0].default_value = 1
        l.new(colour, mu.inputs[6])
        l.new(bk.outputs[0], mu.inputs[7])
        ad.operation = "MULTIPLY_ADD"
        ad.inputs[1].default_value = 1.4
        l.new(bk.outputs[0], ad.inputs[0])
        l.new(nz.outputs[0], ad.inputs[2])
        colour, height = mu.outputs[2], ad.outputs[0]
    if stones:  # cracks between irregular stones
        vo, st, mu, ad = (n.new("ShaderNode" + k) for k in ("TexVoronoi", "MapRange", "Mix", "Math"))
        vo.feature = "DISTANCE_TO_EDGE"
        vo.inputs["Scale"].default_value = stones
        l.new(mp.outputs[0], vo.inputs["Vector"])
        st.inputs[2].default_value = .09
        l.new(vo.outputs[0], st.inputs[0])
        mu.data_type, mu.blend_type = "RGBA", "MULTIPLY"
        mu.inputs[0].default_value = .85
        l.new(colour, mu.inputs[6])
        l.new(st.outputs[0], mu.inputs[7])
        ad.operation = "MULTIPLY_ADD"
        ad.inputs[1].default_value = 1.6
        l.new(st.outputs[0], ad.inputs[0])
        l.new(nz.outputs[0], ad.inputs[2])
        colour, height = mu.outputs[2], ad.outputs[0]
    l.new(colour, b.inputs["Base Color"])
    bp = n.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value, bp.inputs["Distance"].default_value = bump, .05
    l.new(height, bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def start(haze=None):
    """An empty scene with the materials made anew."""
    global S, HAZE, WOOD, BOARD, PLASTER, STONE, COBBLE, ROOF, IRON, STEEL, GOLD, RED, BLUE, PAPER, LEATHER, GLASS, FLAME, DARK
    HAZE = haze
    bpy.ops.wm.read_factory_settings(use_empty=True)
    S = bpy.context.scene
    WOOD = mat("wood", (.085, .05, .03), .75, scale=5, stretch=(9, 9, 1.2), bump=.6)
    BOARD = mat("board", (.13, .075, .04), .65, scale=4, stretch=(1.2, 9, 9), bump=.6)
    PLASTER = mat("plaster", (.26, .22, .17), .95, scale=3, var=.5, bump=.5)
    STONE = mat("stone", (.16, .15, .145), .9, scale=7, bump=.8, stones=1.5)
    COBBLE = mat("cobble", (.12, .11, .105), .42, scale=8, bump=1.0, stones=3.2)
    ROOF = mat("roof", (.07, .065, .07), .8, scale=6, bump=.9, stones=4)
    IRON = mat("iron", (.06, .06, .065), .42, 1, scale=14, bump=.35)
    STEEL = mat("steel", (.5, .52, .55), .28, 1, scale=10, var=.25, bump=.12)
    GOLD = mat("gold", (.75, .46, .13), .3, 1, scale=12, var=.3, bump=.15)
    RED = mat("red", (.20, .018, .014), .85, scale=5, var=.5, bump=.35)
    BLUE = mat("blue", (.03, .055, .15), .6, scale=6, var=.4, bump=.2)
    PAPER = mat("paper", (.62, .5, .33), .9, scale=5, var=.25, bump=.2)
    LEATHER = mat("leather", (.12, .05, .025), .6, scale=16, bump=.4)
    GLASS = mat("lit glass", (1, .36, .07), scale=2, var=.7, emit=1.5)
    FLAME = mat("flame", (1, .45, .1), var=.1, emit=22)
    DARK = mat("dark", (.01, .01, .013), .3)
    return S


# ---- shapes ----

MADE = []  # every shape and lamp in the order it was made


def link(o, m):
    if m:
        o.data.materials.append(m)
    S.collection.objects.link(o)
    MADE.append(o)
    return o


def box(c, s, m, rot=(0, 0, 0), bev=.012):
    me = bpy.data.meshes.new("box")
    x, y, z = (k / 2 for k in s)
    me.from_pydata([(a * x, b * y, d * z) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)], [],
                   [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
    o = bpy.data.objects.new("box", me)
    o.location, o.rotation_euler = c, rot
    if bev:
        b = o.modifiers.new("bevel", "BEVEL")
        b.width, b.segments = min(bev, min(s) * .3), 2
    return link(o, m)


def cyl(a, b, r, m, r2=None, n=14):
    """A round post from `a` to `b`; `r2` its radius at `b`."""
    a, b = V(a), V(b)
    r2 = r if r2 is None else r2
    rim = lambda q, z: [(q * cos(2 * pi * i / n), q * sin(2 * pi * i / n), z) for i in range(n)]
    h = (b - a).length / 2
    me = bpy.data.meshes.new("cyl")
    me.from_pydata(rim(r, -h) + rim(max(r2, .001), h), [], [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n))[::-1], tuple(range(n, 2 * n))])
    for p in me.polygons:
        p.use_smooth = len(p.vertices) == 4 and n > 6
    o = bpy.data.objects.new("cyl", me)
    o.location, o.rotation_mode = (a + b) / 2, "QUATERNION"
    o.rotation_quaternion = (b - a).to_track_quat("Z", "Y")
    return link(o, m)


def ring(c, r, t, m, rot=(pi / 2, 0, 0), sc=(1, 1, 1), n=20, k=8):
    v = [((r + t * cos(b)) * cos(a), (r + t * cos(b)) * sin(a), t * sin(b)) for a in (2 * pi * i / n for i in range(n)) for b in (2 * pi * j / k for j in range(k))]
    o = mesh(v, [(i * k + j, (i + 1) % n * k + j, (i + 1) % n * k + (j + 1) % k, i * k + (j + 1) % k) for i in range(n) for j in range(k)], m)
    o.location, o.rotation_euler, o.scale = c, rot, sc
    return o


def ball(c, r, m, n=16, k=10):
    v = [(r * cos(2 * pi * i / n) * sin(pi * j / k), r * sin(2 * pi * i / n) * sin(pi * j / k), r * cos(pi * j / k)) for j in range(k + 1) for i in range(n)]
    o = mesh(v, [(j * n + i, j * n + n + i, j * n + n + (i + 1) % n, j * n + (i + 1) % n) for j in range(k) for i in range(n)], m)
    o.location = c
    return o


def plate(pts, c, th, m, bev=.015):
    """A flat piece facing the camera: outline `pts` as (x, z)."""
    cu = bpy.data.curves.new("plate", "CURVE")
    cu.dimensions, cu.fill_mode, cu.extrude, cu.bevel_depth, cu.bevel_resolution = "2D", "BOTH", th / 2, bev, 2
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, (x, z) in enumerate(pts):
        sp.points[i].co = (x, z, 0, 1)
    sp.use_cyclic_u = True
    o = bpy.data.objects.new("plate", cu)
    o.location, o.rotation_euler = c, (pi / 2, 0, 0)
    return link(o, m)


def tube(pts, r, m, closed=True):
    cu = bpy.data.curves.new("tube", "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution = "3D", r, 3
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (*p, 1)
    sp.use_cyclic_u = closed
    return link(bpy.data.objects.new("tube", cu), m)


def mesh(verts, faces, m, thick=0, smooth=True):
    me = bpy.data.meshes.new("mesh")
    me.from_pydata(verts, [], faces)
    o = bpy.data.objects.new("mesh", me)
    for p in me.polygons:
        p.use_smooth = smooth
    if thick:
        s = o.modifiers.new("solid", "SOLIDIFY")
        s.thickness, s.offset = thick, 0
    return link(o, m)


def lamp(c, e, col=(1, .55, .22), r=.12):
    d = bpy.data.lights.new("lamp", "POINT")
    d.energy, d.color, d.shadow_soft_size = e, col, r
    o = bpy.data.objects.new("lamp", d)
    o.location = c
    return link(o, None)


def rivet(p, r=.03, m=None):
    cyl(p, p + V((0, -r * 1.2, 0)), r, m or GOLD, r * .5, 12)


def plank(w, h, rough=.012, n=22):
    """Outline of a worn board, its short ends broken."""
    j = lambda: R.uniform(-rough, rough)
    top = [(-w / 2 + w * i / n, h / 2 + j()) for i in range(n + 1)]
    return top + [(w / 2 + rough * 2.4, h * .18), (w / 2 - rough * 2, -h * .15)] + [(-x, -z + j() * .5) for x, z in top] \
        + [(-w / 2 - rough * 2.4, -h * .2), (-w / 2 + rough * 2, h * .15)]


# ---- light and rendering ----

def world(col, strength):
    w = bpy.data.worlds.new("world")
    S.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*col, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = strength


def render(path, samples=64):
    if S.render.engine != "CYCLES":
        S.render.engine = "CYCLES"
        use_gpu(S)
    S.cycles.samples = samples
    S.cycles.use_denoising = True
    S.cycles.max_bounces, S.cycles.sample_clamp_indirect = 4, 3
    S.render.image_settings.color_mode = "RGBA" if S.render.film_transparent else "RGB"
    S.render.filepath = path
    bpy.ops.render.render(write_still=True)
