"""Pictures of the main menu and the oak buttons (owner note 13, plan docs/plans/menu-and-buttons.md).

blender -b -P tools/blender/menu.py -- street [--percent 100] [--samples 64] [--only new,quick]
    assets/ui/menu/street.png   the street without signs and flames, 2560 x 1440
    assets/ui/menu/<sign>.png   one transparent picture for each sign with the thing under it (no lettering: the game writes it)
    assets/ui/menu/places.json  where they go, in pixels of the full picture (read by game/main_menu.gd)
blender -b -P tools/blender/menu.py -- oak [--samples 64]
    assets/ui/oak_<state>.png and oak_tall_<state>.png, 2.5 pixels for one unit (ui/oak_plate.gd)
"""
import json
import os
import random
import sys
from math import atan2, cos, pi, radians as rad, sin

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Euler, Vector as V

ARGS = sys.argv[sys.argv.index("--") + 1:]
WHAT = ARGS[0]


def arg(name, default):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
UI = os.path.join(ROOT, "assets", "ui")
SIZE = (2560, 1440)
FOG = (.035, .026, .032)
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
R = random.Random(4)


# ---- materials: noise colour and bump, fading into the night with the distance ----

def mat(name, col, rough=.8, metal=0, scale=6, stretch=(1, 1, 1), var=.45, bump=.3, emit=None, stones=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.clear()
    out, mix = n.new("ShaderNodeOutputMaterial"), n.new("ShaderNodeMixShader")
    fog = n.new("ShaderNodeEmission")
    fog.inputs[0].default_value = (*FOG, 1)
    l.new(fog.outputs[0], mix.inputs[2])
    l.new(mix.outputs[0], out.inputs[0])
    mix.inputs[0].default_value = 0
    if WHAT == "street":
        far, cam = n.new("ShaderNodeMapRange"), n.new("ShaderNodeCameraData")
        far.inputs[1].default_value, far.inputs[2].default_value, far.inputs[4].default_value = 9, 62, .8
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
        e.inputs[1].default_value = emit
        l.new(cr.outputs[0], e.inputs[0])
        l.new(e.outputs[0], mix.inputs[1])
        return m
    b = n.new("ShaderNodeBsdfPrincipled")
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    l.new(b.outputs[0], mix.inputs[1])
    colour, height = cr.outputs[0], nz.outputs[0]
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


# ---- shapes ----

def link(o, m):
    o.data.materials.append(m)
    S.collection.objects.link(o)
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
    a, b = V(a), V(b)
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=(b - a).length, location=(a + b) / 2)
    o = bpy.context.object
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = (b - a).to_track_quat("Z", "Y")
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = len(p.vertices) == 4
    return o


def ring(c, r, t, m, rot=(pi / 2, 0, 0), sc=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(location=c, major_radius=r, minor_radius=t, rotation=rot, major_segments=20, minor_segments=8)
    o = bpy.context.object
    o.scale = sc
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return o


def ball(c, r, m):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=c, segments=16, ring_count=10)
    bpy.context.object.data.materials.append(m)
    bpy.ops.object.shade_smooth()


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
    S.collection.objects.link(o)
    return o


def rivet(p, r=.03, m=None):
    cyl(p, p + V((0, -r * 1.2, 0)), r, m or GOLD, r * .5, 12)


def plank(w, h, rough=.012, n=22):
    """Outline of a worn board, its short ends broken."""
    j = lambda: R.uniform(-rough, rough)
    top = [(-w / 2 + w * i / n, h / 2 + j()) for i in range(n + 1)]
    return top + [(w / 2 + rough * 2.4, h * .18), (w / 2 - rough * 2, -h * .15)] + [(-x, -z + j() * .5) for x, z in top] \
        + [(-w / 2 - rough * 2.4, -h * .2), (-w / 2 + rough * 2, h * .15)]


# ---- the oak buttons ----

def oak():
    """Straight from the front. One unit of the interface is .01 here, the picture has 2.5 pixels for it."""
    tones = {"normal": (.125, .062, .027), "hover": (.24, .125, .05), "pressed": (.06, .031, .016), "disabled": (.062, .055, .049)}
    S.render.film_transparent = True
    S.view_settings.view_transform = "Standard"
    S.view_settings.exposure = -.1
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("cam", cam)
    co.location, co.rotation_euler = (0, -20, 0), (pi / 2, 0, 0)
    S.collection.objects.link(co)
    S.camera = co
    for loc, e, col, size, rot in (((-3, -6, 6), 620, (1, .82, .62), 3, (rad(45), 0, rad(-28))), ((5, -7, 1), 120, (.75, .85, 1), 5, (rad(80), 0, rad(38)))):
        d = bpy.data.lights.new("area", "AREA")
        d.energy, d.color, d.size = e, col, size
        o = bpy.data.objects.new("area", d)
        o.location, o.rotation_euler = loc, rot
        S.collection.objects.link(o)
    world((.2, .19, .18), .7)
    base = set(bpy.data.objects)
    for tall in (0, 1):
        w, h = 2.4, 1.5 if tall else .56
        S.render.resolution_x, S.render.resolution_y = int(w * 250), int(h * 250)
        cam.ortho_scale = w
        for state, tone in tones.items():
            for o in set(bpy.data.objects) - base:
                bpy.data.objects.remove(o)
            R.seed(7)  # the same board in every state
            wood = mat("oak", tone, .6, scale=7, stretch=(.9, 7, 11), var=.5, bump=.55)
            strap = GOLD if state == "hover" else IRON
            rows = 3 if tall else 1
            ph = (h - .04) / rows
            for i in range(rows):
                z = (i - (rows - 1) / 2) * ph
                plate(plank(w - .07, ph - (.03 if tall else .02), .008), V((R.uniform(-.006, .006), 0, z)), .08, wood, .016)
            box((0, .05, 0), (w - .2, .02, h - .08), DARK)
            for s in (-1, 1):
                x = s * (w / 2 - .125)
                box((x, -.055, 0), (.085, .04, h - .025), strap, bev=.01)
                for q in ((-1, 1) if not tall else (-1, -.36, .36, 1)):
                    rivet(V((x, -.075, q * (h / 2 - .1))), .02, STEEL if state == "disabled" else GOLD)
            render(os.path.join(UI, "oak_%s%s.png" % ("tall_" if tall else "", state)))


# ---- the street ----

def at(u, v, d):
    """The point `d` metres down the street that shows at (u, v) of the picture (0..1 from the top left)."""
    w = 36 / S.camera.data.lens
    p = S.camera.rotation_euler.to_matrix() @ V(((u - .5) * w, (.5 - v) * w * 9 / 16, -1))
    return S.camera.location + p * (d / p.y)


def pixel(p):
    q = world_to_camera_view(S, S.camera, V(p))
    return q.x * SIZE[0], (1 - q.y) * SIZE[1]


GATE = 27


def country():
    """Open land outside the gate: a road over a rise, bare trees, nobody. Returns its objects."""
    old = set(bpy.data.objects)
    rise = lambda x, y: 3.1 * (max(0, y - GATE - 2) / 13.5) ** 1.35 + .12 * sin(x * .9 + y * .5) * min(1, max(0, y - GATE - 3) / 4) + .05 * abs(x) * max(0, y - GATE - 4) / 12
    bend = lambda y: 1.15 * sin(max(0, y - GATE - 3.5) * .42) * min(1, max(0, y - GATE - 3.5) / 5)  # straight out of the gate first
    half = lambda y: 2.9 - .08 * (y - GATE)  # fills the gateway where it leaves it
    grass = mat("grass", (.05, .05, .024), .95, scale=3, var=.6, bump=1)
    earth = mat("road", (.24, .17, .11), .9, scale=4, stretch=(3, .7, 1), var=.45, bump=.8)
    ys = [GATE + .84 + i * .28 for i in range(54)]  # starts under the paving, so no gap shows
    xs = [-14 + i * .5 for i in range(57)]
    n = len(xs)
    quads = lambda rows, cols: [(i * cols + j, i * cols + j + 1, (i + 1) * cols + j + 1, (i + 1) * cols + j) for i in range(rows - 1) for j in range(cols - 1)]
    mesh([(x, y, rise(x, y) + .01) for y in ys for x in xs], quads(len(ys), n), grass)
    side = [-1, -.62, -.3, 0, .3, .62, 1]
    lift = lambda q: {0: 0, .3: .05, .62: 0, 1: -.03}[abs(q)]  # two ruts, soft edges
    road = [(bend(y) + q * half(y), y, rise(bend(y) + q * half(y), y) + .06 * min(1, y - GATE - 1.2) + lift(q)) for y in ys for q in side]
    mesh(road, quads(len(ys), len(side)), earth)

    def tree(x, y, h):
        def branch(a, d, l, r, deep):
            b = a + d * l
            cyl(a, b, r, WOOD, r * .62, 7)
            for _ in range(2 if deep < 2 else 3) if deep else ():
                turn = V((R.uniform(-1, 1), R.uniform(-.4, .4), R.uniform(-.1, .75)))
                branch(b, (d + turn * .75).normalized(), l * R.uniform(.58, .78), r * .6, deep - 1)
        branch(V((x, y, rise(x, y) - .1)), V((R.uniform(-.12, .12), 0, 1)).normalized(), h * .36, h * .035, 4)

    for x, y, h in ((-2.5, GATE + 7.6, 3.0), (2.75, GATE + 11, 2.6), (-3.2, GATE + 13, 2.2), (1.9, GATE + 14, 2.0)):
        tree(x, y, h)
    for i in range(9):  # a broken fence along the road
        y = GATE + 3.6 + i * 1.05
        x = bend(y) + half(y) + .2
        if i != 4:
            cyl((x, y, rise(x, y) - .1), (x + R.uniform(-.06, .06), y, rise(x, y) + .55), .035, WOOD, n=6)
    return set(bpy.data.objects) - old


def gate():
    for s in (-1, 1):
        cyl((s * 4.6, GATE, 0), (s * 4.6, GATE, 9.5), 2.1, STONE, n=24)
        cyl((s * 4.6, GATE, 9.5), (s * 4.6, GATE, 10.3), 2.48, STONE, n=24)
        for i in range(10):
            a = i * pi / 5
            box((s * 4.6 + cos(a) * 2.35, GATE + sin(a) * 2.35, 10.65), (.6, .6, .8), STONE, (0, 0, a))
        for z in (5.6, 7.4):
            box((s * 4.2, GATE - 2.06, z), (.14, .2, .8), DARK, bev=0)  # arrow slits
        box((s * 13, GATE + .3, 3.6), (14, 2.2, 7.2), STONE)
        plate([(-.75, 0), (.75, 0), (.75, -3.6), (.35, -3.1), (0, -4), (-.35, -3.2), (-.75, -3.7)], (s * 4.75, GATE - 2.3, 9.2), .03, RED)
        cyl((s * 4.75 - .9, GATE - 2.3, 9.22), (s * 4.75 + .9, GATE - 2.3, 9.22), .05, WOOD)
        lamp((s * 2.7, GATE - 2.6, 4.6), 160)
    for x in range(-20, 21, 2):
        if abs(x) > 6:
            box((x, GATE - .6, 7.7), (1, .6, 1), STONE)
    box((0, GATE + .4, 7.1), (6, 2.2, 3), STONE)
    for x in (-2, -.7, .7, 2):
        box((x, GATE - .6, 9), (.75, .6, .8), STONE)
    for k in range(12):  # the portcullis, drawn up: only its points hang into the gateway
        x = k * .42 - 2.3
        box((x, GATE + .2, 5.4), (.09, .09, 1.3), IRON, bev=0)
        cyl((x, GATE + .2, 4.76), (x, GATE + .2, 4.4), .08, IRON, .01, 6)
    box((0, GATE + .2, 5.05), (4.8, .1, .09), IRON, bev=0)
    land = country()
    sky = mat("sky", (1, .25, .05), emit=1.2)
    n, l = sky.node_tree.nodes, sky.node_tree.links
    em = next(k for k in n if k.type == "EMISSION" and k.inputs[1].default_value > 1.1)
    tx, sx, no, mm, mr, rp = (n.new("ShaderNode" + k) for k in ("TexCoord", "SeparateXYZ", "TexNoise", "Math", "MapRange", "ValToRGB"))
    no.inputs["Scale"].default_value, no.inputs["Detail"].default_value = .12, 8
    mm.operation = "MULTIPLY_ADD"
    mm.inputs[1].default_value = 9
    mr.inputs[1].default_value, mr.inputs[2].default_value = -9, 22
    for a, b in ((tx.outputs["Object"], sx.inputs[0]), (tx.outputs["Object"], no.inputs["Vector"]), (no.outputs[0], mm.inputs[0]), (sx.outputs[2], mm.inputs[2]),
                 (mm.outputs[0], mr.inputs[0]), (mr.outputs[0], rp.inputs[0]), (rp.outputs[0], em.inputs[0])):
        l.new(a, b)
    e = rp.color_ramp.elements
    e[0].color, e[1].color = (.95, .2, .03, 1), (.012, .018, .04, 1)
    e.new(.35).color = (.4, .06, .018, 1)
    e.new(.62).color = (.07, .03, .035, 1)
    box((0, GATE + 16, 16), (110, .2, 46), sky, bev=0)
    glow = [lamp((0, GATE + 5, 3), 5200, (1, .36, .1), 1.5), lamp((9, GATE + 6, 10), 3000, (1, .36, .1), 2)]
    d = bpy.data.lights.new("dusk", "SUN")  # low from behind the hills, on the open country only
    d.energy, d.color, d.angle = 5, (1, .42, .16), .1
    dusk = bpy.data.objects.new("dusk", d)
    dusk.rotation_euler = (rad(-68), 0, rad(18))
    S.collection.objects.link(dusk)
    for state, lights in (("EXCLUDE", glow), ("INCLUDE", [dusk, lamp((0, GATE + 5, 3), 2600, (1, .4, .14), 1.5)])):
        group = bpy.data.collections.new(state)  # the state is kept in the collection, so each needs its own
        for o in land:
            group.objects.link(o)
        for c in group.collection_objects:
            c.light_linking.link_state = state
        for o in lights:
            o.light_linking.receiver_collection = group


def window(x, f, y, z, lit):
    box((x + f * .02, y, z), (.08, .72, .95), GLASS if lit else DARK, bev=0)
    for q in (-.38, .38):
        box((x + f * .09, y + q, z), (.09, .08, 1.06), WOOD)
    for q in (-.51, 0, .51):
        box((x + f * .09, y, z + q), (.09, .84, .07), WOOD)
    for i in range(-3, 4):  # leaded panes
        for s in (-1, 1):
            box((x + f * .07, y, z + i * .235), (.02, 1.02, .018), IRON, (s * rad(45), 0, 0), bev=0) if abs(i) < 2 else None
    if lit:
        lamp((x + f * .7, y, z), 13)


# Every house is the same: two floors, the upper one jutting out, five bays between posts.
WALL, LOW, HIGH, JUT, LONG, BAYS, FIRST = 3.9, 3.0, 3.0, .5, 5.8, 5, -8.5
BAY = (LONG - .2) / BAYS


def house(side, y0):
    x, yc, f = side * WALL, y0 + LONG / 2, -side
    ux, top = x + f * JUT, LOW + HIGH
    box((x + side * 2.5, yc, LOW / 2), (5, LONG, LOW), PLASTER, bev=0)
    box((ux + side * 2.5, yc, LOW + HIGH / 2), (5, LONG, HIGH), PLASTER, bev=0)
    for bx, z0, h in ((x, 0, LOW), (ux, LOW, HIGH)):
        for i in range(BAYS + 1):
            box((bx + f * .05, y0 + .1 + BAY * i, z0 + h / 2), (.2, .2, h), WOOD)
        for z in (z0 + .1, z0 + h - .1, z0 + h * .28):
            box((bx + f * .07, yc, z), (.22, LONG, .2), WOOD)
        for i, k in enumerate(("up", "window", "door" if z0 == 0 else "plain", "window", "down")):
            y = y0 + .1 + BAY * (i + .5)
            if k == "window":
                window(bx, f, y, z0 + h * .58, R.random() < .6)
            elif k == "door":
                box((bx + f * .08, y, 1.05), (.22, .9, 2.1), DARK)
                for q in range(5):
                    box((bx + f * .16, y - .34 + q * .17, 1.03), (.12, .16, 2.02), BOARD)
                for z in (.5, 1.6):
                    box((bx + f * .23, y, z), (.03, .84, .08), IRON)
                box((bx + f * .12, y, 2.16), (.26, 1.06, .16), WOOD)
            elif k != "plain":
                box((bx + f * .05, y, z0 + h * .62), (.14, .15, h * .72), WOOD, ((1 if k == "up" else -1) * .48, 0, 0))
    for i in range(9):
        box((x + f * JUT * .5, y0 + .3 + i * .65, LOW - .08), (JUT + .5, .18, .2), WOOD)
    box((ux + side * 1.5, yc, top + 1.5), (4.8, LONG + .1, .18), ROOF, (0, -side * rad(48), 0))
    gx = ux + side * 2.6
    plate([(-2.6, 0), (2.6, 0), (0, 3.1)], (gx, y0 - .02, top), .2, PLASTER)
    for a, b in (((-2.6, 0), (0, 3.1)), ((2.6, 0), (0, 3.1)), ((-2.6, 0), (2.6, 0)), ((0, 0), (0, 3.1))):
        cyl((gx + a[0], y0 - .12, top + a[1]), (gx + b[0], y0 - .12, top + b[1]), .12, WOOD, n=4)


def post_near(y):
    """The nearest post of the houses along the street."""
    return min((FIRST + LONG * k + .1 + BAY * i for k in range(5) for i in range(BAYS + 1)), key=lambda p: abs(p - y))


def barrel(x, y, h=.95, r=.34):
    cyl((x, y, 0), (x, y, h / 2), r * .86, WOOD, r, 20)
    cyl((x, y, h / 2), (x, y, h), r, WOOD, r * .86, 20)
    for z in (.1, .32, .68, .9):
        ring((x, y, z * h), r * (.89 + .11 * (1 - abs(z - .5) * 2)), .016, IRON, (0, 0, 0))


def crate(x, y, s, a):
    c = V((x, y, s / 2))
    turn = Euler((0, 0, a)).to_matrix()
    box(c, (s * .94, s * .94, s * .94), WOOD, (0, 0, a))
    t = s * .13
    for i in (-1, 1):
        for k in (-1, 1):
            e = s / 2 - t / 2
            box(c + turn @ V((i * e, k * e, 0)), (t, t, s), BOARD, (0, 0, a))
            box(c + turn @ V((0, i * e, k * e)), (s, t, t), BOARD, (0, 0, a))
            box(c + turn @ V((i * e, 0, k * e)), (t, s, t), BOARD, (0, 0, a))
        box(c + turn @ V((0, i * (s / 2 - .03), 0)), (s * 1.2, .05, t), BOARD, (0, rad(42), a))
        box(c + turn @ V((i * (s / 2 - .03), 0, 0)), (.05, s * 1.2, t), BOARD, (rad(42), 0, a))


def clutter():
    for x, y in ((-3, 1.2), (-3.1, 2), (-2.75, 1.65), (3.1, 3.2), (2.95, 4), (-3.0, -1.9)):
        barrel(x, y)
    for x, y, s, a in ((3, .4, .8, .2), (3, 1.4, .62, .6), (2.95, .4, .5, .5), (-3, 5.6, .8, .1), (-3, 4.6, .6, .5)):
        crate(x, y, s, a)
    for s in (-1, 1):  # the barricade, drawn aside to both walls
        for i in range(2):
            x = s * (2.55 + i * .75)
            for q in (-1, 1):
                cyl((x - q * .4, 16.2 - .3 * i, 0), (x + q * .4, 16.4 - .3 * i, 1.6), .07, WOOD, .02)
        cyl((s * 2.1, 16.4, .8), (s * 3.8, 15.8, .8), .09, WOOD)
    fires = []
    for x, y in ((-2.35, 8.5), (2.35, 8)):  # braziers; the game draws the flames
        cyl((x, y, .75), (x, y, 1.1), .2, IRON, .34, 18)
        for i in range(14):
            ball((x + R.uniform(-.24, .24), y + R.uniform(-.24, .24), 1.08), .07, DARK if i % 3 else FLAME)
        for a in (0, 2.1, 4.2):
            cyl((x + cos(a) * .35, y + sin(a) * .35, 0), (x + cos(a) * .18, y + sin(a) * .18, .85), .025, IRON)
        lamp((x, y, 1.7), 190, (1, .45, .14), .2)
        fires.append(((x, y, 1.08), .62))
    for s in (-1, 1):  # torches at the gate
        cyl((s * 2.65, GATE - 1.9, 3.7), (s * 2.65, GATE - 2.2, 4.4), .06, WOOD)
        fires.append(((s * 2.65, GATE - 2.2, 4.35), .5))
    return fires


# ---- the signs ----

def chain(a, b, r=.035):
    a, b = V(a), V(b)
    n = max(2, round((b - a).length / (r * 3.1)))
    for i in range(n):
        ring(a.lerp(b, (i + .5) / n), r, r * .3, IRON, (pi / 2, 0, 0) if i % 2 else (pi / 2, 0, pi / 2), (1, 1.6, 1))


def bracket(p, side, reach):
    """An iron arm bolted to a house's post, reaching over the sign, with a curled brace under it."""
    x = side * ((WALL - JUT if p.z > LOW else WALL) - .16)
    drop = min(.9, p.z - LOW - .3) if p.z > LOW else .8
    cyl((x, p.y, p.z), (p.x - side * reach, p.y, p.z), .035, IRON)
    ball((p.x - side * reach, p.y, p.z), .055, IRON)
    k = [(x, p.y, p.z - drop)] + [(x - side * abs(x - p.x) * .55 * sin(a * pi / 12), p.y, p.z - drop * cos(a * pi / 12)) for a in range(1, 7)]
    tube(k, .025, IRON, False)
    box((x, p.y, p.z - drop / 2), (.05, .17, drop + .22), IRON)
    for z in (p.z + .06, p.z - drop - .06):
        ball((x - side * .03, p.y - .05, z), .03, STEEL)


def board(p, w, h):
    plate(plank(w, h, .012, 16), p, .07, BOARD)
    for s in (-1, 1):
        box(p + V((s * (w / 2 - .12), -.05, 0)), (.07, .03, h * 1.04), IRON)
        for q in (-1, 1):
            rivet(p + V((s * (w / 2 - .12), -.065, q * h * .32)), .02)


def sword(a, b, w=.07):
    """Pommel at `a`, point at `b`; a blade with a ridge that tapers to the point."""
    a, b = V(a), V(b)
    d, L = (b - a).normalized(), (b - a).length
    side, g = d.cross(V((0, 1, 0))), a + d * L * .22
    cyl(a, g, w * .36, LEATHER)
    for i in range(6):
        ring(a.lerp(g, (i + 1) / 7), w * .37, w * .06, GOLD, (0, atan2(d.x, d.z), 0))
    tube([g - side * L * .13 - d * .015, g - side * L * .06 + d * .01, g + side * L * .06 + d * .01, g + side * L * .13 - d * .015], w * .3, GOLD, False)
    ball(a, w * .7, GOLD)
    for s in (-1, 1):
        ball(g + s * side * L * .13 - d * .015, w * .4, GOLD)
    rings = [(0, 1), (.72, .74), (.9, .52), (1, .02)]
    q, ridge = b - g, V((0, -w * .3, 0))
    v = [p for t, k in rings for p in (g + q * t - side * w * k, g + q * t + ridge * k, g + q * t + side * w * k, g + q * t - ridge * k)]
    mesh(v, [(i * 4 + j, i * 4 + (j + 1) % 4, i * 4 + 4 + (j + 1) % 4, i * 4 + 4 + j) for i in range(3) for j in range(4)], STEEL, smooth=False)


def heater(c, s, left, right):
    """A knight's shield, bent round its upright axis."""
    wide = lambda t: .5 if t < .42 else .5 * max(0, 1 - ((t - .42) / .58) ** 1.9) ** .62
    rows, cols = 26, 10
    bend = lambda x: .42 * x * x
    pt = lambda x, t, y=0: c + V((x * s, bend(x) * s + y, (.56 - t * 1.3 + (.05 * cos(x * pi) if t == 0 else 0)) * s))
    for q, m in ((-1, left), (1, right)):
        v = [pt(q * wide(i / rows) * j / cols, i / rows) for i in range(rows + 1) for j in range(cols + 1)]
        mesh(v, [(i * (cols + 1) + j, i * (cols + 1) + j + 1, (i + 1) * (cols + 1) + j + 1, (i + 1) * (cols + 1) + j) for i in range(rows) for j in range(cols)], m, .05)
    edge = [pt(-.5 + i / 12, 0) for i in range(13)] + [pt(wide(i / rows), i / rows) for i in range(1, rows)] + [pt(0, 1)] + [pt(-wide(i / rows), i / rows) for i in range(rows - 1, 0, -1)]
    tube(edge, .035 * s, GOLD)
    for i in range(0, len(edge), 5):
        rivet(edge[i] + V((0, -.03, 0)), .02, STEEL)
    # a burning tower, gold
    g = [(-.16, -.34), (.16, -.34), (.13, .08), (.19, .1), (.19, .24), (.1, .24), (.1, .17), (.045, .17), (.045, .24), (-.045, .24), (-.045, .17), (-.1, .17), (-.1, .24), (-.19, .24), (-.19, .1), (-.13, .08)]
    plate([(x * s, z * s) for x, z in g], c + V((0, -.05, -.02 * s)), .03, GOLD, .008)
    plate([(-.05 * s, -.34 * s), (.05 * s, -.34 * s), (.05 * s, -.18 * s), (0, -.12 * s), (-.05 * s, -.18 * s)], c + V((0, -.075, -.02 * s)), .02, DARK, .002)
    for x, h in ((-.09, .17), (0, .24), (.09, .15)):
        plate([(x * s - .035 * s, .27 * s), (x * s + .035 * s, .27 * s), (x * s + .01 * s, (.27 + h) * s)], c + V((0, -.05, -.02 * s)), .02, GOLD, .006)


def o_new(p, s):
    c = p + V((0, 0, -.6 * s))
    for q in (-1, 1):
        sword(c + V((q * .74 * s, .16, .46 * s)), c + V((-q * .6 * s, .16, -.8 * s)), .075)
    heater(c, s * .88, BLUE, RED)


def o_quick(p, s):
    c = p + V((0, 0, -.55 * s))
    cyl(c + V((0, .03, 0)), c + V((0, -.05, 0)), .5 * s, RED, .47 * s, 40)
    for i in range(-3, 4):
        box(c + V((i * .13 * s, -.052, 0)), (.008, .006, .92 * s * (1 - (i / 4.2) ** 2) ** .5), DARK, bev=0)
    ring(c + V((0, -.03, 0)), .49 * s, .04, IRON)
    cyl(c + V((0, -.05, 0)), c + V((0, -.16, 0)), .15 * s, STEEL, .05 * s, 24)
    ring(c + V((0, -.06, 0)), .16 * s, .015, GOLD)
    for i in range(12):
        rivet(c + V((cos(i * pi / 6) * .43 * s, -.05, sin(i * pi / 6) * .43 * s)), .022)
    for q in (-1, 1):
        sword(c + V((q * .56 * s, -.17 - .05 * q, -.6 * s)), c + V((-q * .55 * s, -.17 - .05 * q, .64 * s)), .062)


def o_continue(p, s):
    c = p + V((0, 0, -.42 * s))
    cyl(c + V((0, 0, .24 * s)), c + V((0, 0, .42 * s)), .21 * s, IRON, .03, 6)
    cyl(c + V((0, 0, -.3 * s)), c + V((0, 0, -.24 * s)), .21 * s, IRON, .21 * s, 6)
    cyl(c + V((0, 0, -.24 * s)), c + V((0, 0, -.08 * s)), .06 * s, PAPER)
    cyl(c + V((0, 0, -.08 * s)), c + V((0, 0, .1 * s)), .045 * s, FLAME, .004)
    for i in range(6):
        a = i * pi / 3
        cyl(c + V((cos(a) * .18 * s, sin(a) * .18 * s, -.26 * s)), c + V((cos(a) * .18 * s, sin(a) * .18 * s, .26 * s)), .014, IRON)
    for z in (-.08, .1):
        tube([c + V((cos(i * pi / 3) * .18 * s, sin(i * pi / 3) * .18 * s, z * s)) for i in range(6)], .008, IRON)
    lamp(c + V((0, -.32, 0)), 30)


def o_load(p, s):
    """An open book, the pages arched."""
    c = p + V((0, 0, -.4 * s))
    for q in (-1, 1):
        box(c + V((q * .29 * s, .03, 0)), (.58 * s, .035, .68 * s), LEATHER, (0, 0, q * .1))
        prof = [(x / 12, .045 + .085 * sin(min(1, x / 12 * 1.25) * pi * .62) * (1 - .45 * x / 12)) for x in range(13)]
        v = [c + V((q * x * .53 * s, .03 - y - x * .03, z * .3 * s)) for x, y in prof for z in (-1, 1)]
        mesh(v, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(12)], PAPER, .02)
        for k in range(8):
            z = (.21 - k * .06) * s
            a, b = (.13, .9 if k % 4 != 3 else .6)
            tube([c + V((q * x * .53 * s, .03 - y - x * .03 - .014, z)) for x, y in prof if a <= x <= b], .005 * s, LEATHER, False)
        for z in (-1, 1):
            box(c + V((q * .55 * s, .0, z * .31 * s)), (.08 * s, .05, .08 * s), GOLD, (0, 0, q * .1))
    box(c + V((.02 * s, -.05, -.16 * s)), (.045 * s, .01, .52 * s), RED)


def o_options(p, s):
    """A smith's hammer and tongs, crossed."""
    c = p + V((0, 0, -.44 * s))
    a, b = c + V((.3 * s, -.06, -.42 * s)), c + V((-.26 * s, -.06, .3 * s))
    cyl(a, b, .032 * s, WOOD, .026 * s)
    turn = (0, atan2((b - a).x, (b - a).z), 0)
    box(b, (.46 * s, .15, .17 * s), STEEL, turn, .02)
    box(b, (.12 * s, .17, .2 * s), IRON, turn, .01)
    for k in (-1, 1):
        o = V((.035 * k * s, 0, .03 * k * s))
        tube([c + V((-.34 * s, .05, -.4 * s)) + o * 1.6, c + V((.08 * s, .05, .06 * s)) + o, c + V((.18 * s, .05, .16 * s)) - o * .6, c + V((.3 * s, .05, .2 * s)) - o * 2.4,
              c + V((.32 * s, .05, .36 * s)) - o * .5], .024 * s, IRON, False)
    rivet(c + V((.13 * s, .02, .11 * s)), .035 * s, STEEL)


SIGNS = {  # picture place (u, v), metres away, wall side, board width and height, the thing and its size
    "new": (.175, .285, 5.4, -1, 1.42, .3, o_new, 1.0),
    "quick": (.83, .27, 5.4, 1, 1.42, .3, o_quick, .92),
    "continue": (.345, .47, 7.2, -1, 1.2, .3, o_continue, 1.0),
    "load": (.655, .47, 7.2, 1, 1.0, .3, o_load, 1.0),
    "options": (.858, .75, 4.6, 1, .9, .235, o_options, .64),
}


def signs():
    """Hang the signs. Returns for each: its objects, the board's rectangle and the point it swings round, in pixels."""
    out = {}
    for key, (u, v, d, side, w, h, thing, s) in SIGNS.items():
        near = post_near(S.camera.location.y + d) - S.camera.location.y
        w, h, s = (k * near / d for k in (w, h, s))  # as large in the picture as at `d`
        p = at(u, v, near)
        top = p + V((0, 0, .42 * s + .12))
        bracket(top, side, w * .5)
        lamp(p + V((0, -1.5, .3)), 27, (1, .66, .36), .35)
        old = set(bpy.data.objects)
        for q in (-1, 1):
            chain(top + V((q * w * .36, 0, 0)), p + V((q * w * .36, 0, h / 2)))
            chain(p + V((q * w * .2, 0, -h / 2)), p + V((q * w * .2, 0, -h / 2 - .16)))
        board(p, w, h)
        thing(p + V((0, 0, -h / 2 - .1)), s)
        out[key] = (set(bpy.data.objects) - old, rect(p, w - .3, h), pixel(top))
    # the signpost out of town
    p = at(.162, .885, 4.4)
    old = set(bpy.data.objects)
    cyl((p.x + .1, p.y + .1, -.2), (p.x + .1, p.y + .1, p.z + .32), .06, WOOD)
    cyl((p.x + .1, p.y + .1, p.z + .32), (p.x + .1, p.y + .1, p.z + .42), .075, IRON, .01, 8)
    plate([(-.58, 0), (-.4, .21), (-.38, .14), (.5, .15), (.47, .03), (.52, -.13), (-.38, -.14), (-.4, -.21)], p, .07, BOARD)
    for q in (-1, 1):
        rivet(p + V((.1 + q * .32, -.05, 0)), .022)
    lamp(p + V((0, -1.5, .7)), 36, (1, .66, .36), .35)
    out["quit"] = (set(bpy.data.objects) - old, rect(p + V((.03, 0, 0)), .6, .26), pixel(p + V((.1, .1, -1.2))))
    return out


def rect(p, w, h):
    a, b = pixel(p + V((-w / 2, -.04, h / 2))), pixel(p + V((w / 2, -.04, -h / 2)))
    return [round(a[0]), round(a[1]), round(b[0] - a[0]), round(b[1] - a[1])]


def banner():
    """The torn cloth with the title across the street."""
    c = at(.5, .165, 6.6)
    w, h, n = 3.3, .95, 60
    folds = lambda x: .035 * sin(x * 9) + .02 * sin(x * 21 + 1)
    low = lambda x: -h / 2 + .05 * sin(x * 6) - .11 * max(0, sin(x * 17 + 2)) ** 3 + .05 * sin(x * 40)
    v = []
    for i in range(n + 1):
        x = -w / 2 + w * i / n
        for k in range(9):
            t = k / 8
            v.append(c + V((x, folds(x) * (.3 + t), (h / 2 - .05 * sin(pi * i / n)) * (1 - t) + low(x) * t)))
    mesh(v, [(i * 9 + k, i * 9 + k + 1, i * 9 + k + 10, i * 9 + k + 9) for i in range(n) for k in range(8)], RED, .012)
    cyl((-4.2, c.y, c.z + h / 2 + .03), (4.2, c.y, c.z + h / 2 + .03), .04, WOOD)
    for i in range(9):
        ring((c.x - w / 2 + .1 + i * (w - .2) / 8, c.y, c.z + h / 2 + .01), .06, .012, IRON, (0, pi / 2, 0))
    lamp(c + V((0, -1.5, .7)), 40, (1, .66, .36), .35)
    return rect(c + V((0, 0, .03)), w - .3, .62)


def world(col, strength):
    w = bpy.data.worlds.new("world")
    S.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*col, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = strength


def render(path):
    S.render.engine = "CYCLES"
    S.cycles.samples = int(arg("--samples", 64))
    S.cycles.use_denoising = True
    S.cycles.max_bounces, S.cycles.sample_clamp_indirect = 4, 3
    S.render.image_settings.color_mode = "RGBA" if S.render.film_transparent else "RGB"
    S.render.filepath = path
    bpy.ops.render.render(write_still=True)


def street():
    cam = bpy.data.cameras.new("cam")
    cam.lens = 27
    co = bpy.data.objects.new("cam", cam)
    co.location, co.rotation_euler = (0, -8, 2.35), (rad(94.5), 0, 0)
    S.collection.objects.link(co)
    S.camera = co
    S.render.resolution_x, S.render.resolution_y = SIZE
    bpy.context.view_layer.update()
    box((0, 14, -.1), (60, 60, .2), COBBLE, bev=0)
    gate()
    for k in range(5):
        for side in (-1, 1):
            house(side, FIRST + LONG * k)
    fires = clutter()
    title = banner()
    hung = signs()
    moon = bpy.data.lights.new("moon", "SUN")
    moon.energy, moon.color, moon.angle = 1.6, (.5, .66, 1), .03
    mo = bpy.data.objects.new("moon", moon)
    mo.rotation_euler = (rad(38), rad(-24), 0)
    S.collection.objects.link(mo)
    world((.028, .04, .075), 1.4)
    S.view_settings.view_transform, S.view_settings.look, S.view_settings.exposure = "AgX", "AgX - Medium High Contrast", -.3
    S.render.resolution_percentage = int(arg("--percent", 100))
    bpy.context.view_layer.update()

    out = os.path.join(UI, "menu")
    os.makedirs(out, exist_ok=True)
    places = {"size": SIZE, "title": title, "signs": {}, "fires": []}
    for p, m in fires:  # the foot of the flame and its width
        a, b = pixel(p), pixel(V(p) + V((m, 0, 0)))
        places["fires"].append([round(a[0]), round(a[1]), round(b[0] - a[0])])
    dg = bpy.context.evaluated_depsgraph_get()
    for key, (objs, words, pivot) in hung.items():
        pts = [pixel(o.matrix_world @ v.co) for o in objs if o.type != "LIGHT" for v in o.evaluated_get(dg).to_mesh().vertices]
        x0, y0 = max(0, int(min(p[0] for p in pts)) - 6), max(0, int(min(p[1] for p in pts)) - 6)
        x1, y1 = min(SIZE[0], int(max(p[0] for p in pts)) + 6), min(SIZE[1], int(max(p[1] for p in pts)) + 6)
        places["signs"][key] = {"rect": [x0, y0, x1 - x0, y1 - y0], "words": words, "pivot": [round(pivot[0]), round(pivot[1])]}
    with open(os.path.join(out, "places.json"), "w") as f:
        json.dump(places, f, indent="\t")
        f.write("\n")

    only = arg("--only", "street," + ",".join(hung)).split(",")
    every = [o for o in bpy.data.objects if o.type != "CAMERA"]
    if "street" in only:
        for objs, _, _ in hung.values():
            for o in objs:
                o.hide_render = True
        render(os.path.join(out, "street.png"))
    S.render.film_transparent = S.render.use_border = S.render.use_crop_to_border = True
    for key, (objs, _, _) in hung.items():
        if key not in only:
            continue
        for o in every:
            mine = o in objs
            o.visible_camera = mine and o.type != "LIGHT"
            o.hide_render = any(o in other for k, (other, _, _) in hung.items() if k != key)
        x, y, w, h = places["signs"][key]["rect"]
        S.render.border_min_x, S.render.border_max_x = x / SIZE[0], (x + w) / SIZE[0]
        S.render.border_min_y, S.render.border_max_y = 1 - (y + h) / SIZE[1], 1 - y / SIZE[1]
        render(os.path.join(out, key + ".png"))


{"street": street, "oak": oak}[WHAT]()
