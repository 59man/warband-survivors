"""The pictures of the end of a campaign (owner note 31): for each faction a victory and a defeat.

blender -b -P tools/blender/endings.py -- <humans|dead|beasts|cult|crown> [--look victory|defeat] [--percent 100] [--samples 64]
    assets/ui/endings/<kind>/<look>.webp   the faction's place of the main menu (menu_scenes.py), whole or ruined, 2560 x 1440
    assets/ui/endings/<kind>/<look>.json   what the game lays over it (ui/ending_screen.gd): fires, smoke, colours, where the banner
                                           stands, where the soldiers stand (game metres) and the camera that drew the place
    assets/ui/endings/<kind>/pole.webp, trim.webp, cloth.webp (victory), cloth_torn.webp (defeat)
                                           the standard in layers; the cloth is pale, the game gives it the faction's colour
blender -b -P tools/blender/endings.py -- <kind> [--look victory|defeat] --check    (scene_check.py, soldiers and banner included)
"""
import json
import os
import sys
from math import cos, pi, radians as rad, sin

import bmesh
import bpy
from mathutils import Vector as V, noise

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import menu  # noqa: E402  (reads the arguments, makes the faction's materials)
import scene_check  # noqa: E402

kit, scenes, S, SIZE = menu.kit, menu.scenes, menu.S, menu.SIZE
from paint import *  # noqa: E402,F403

KIND = menu.WHAT
LOOK = kit.A.look or "victory"
DEFEAT = LOOK == "defeat"
OUT = os.path.abspath(kit.A.out) if kit.A.out else os.path.join(menu.UI, "endings", KIND)
CAM = {"height": 3.0, "back": 8.0, "lens": 27}  # level, so that the soldiers' feet stay above the words at the bottom
FOOT = V((0, 6.0, 0))  # where the standard stands
# Where the victory's soldiers stand, the hero first: (x, y, big). The game puts its riders and giants on the big places.
# The hero stands left of the standard, so the banner on his back does not cover its sign.
SPOTS = [(-1.6, 3.3, False), (0, 3.8, False), (1.1, 3.6, False), (-2.3, 3.9, False), (2.15, 3.3, False), (-.75, 5.2, False),
         (.75, 5.2, False), (-.8, 7.2, False), (.8, 7.2, False), (-1.6, 7.0, False), (1.6, 7.0, False), (-1.95, 4.8, True), (1.95, 4.8, True)]


# ---- the standard ----

def standard(st, torn):
    """A post with the faction's finial, a crossbar, a long cloth with its sign. Returns (post, cloth, trim) objects."""
    def made(fn):
        old = len(MADE)
        fn()
        return MADE[old:]

    x, y = FOOT.x, FOOT.y

    def post():
        cyl((x, y, -.3), (x, y, 6.1), .11, st["pole"], .08, 12)
        for z in (.4, 2.9):
            cyl((x, y, z), (x, y, z + .1), .14, st["strap"], n=12)

    def trim():
        z = 5.65
        cyl((x - 1.5, y - .12, z), (x + 1.5, y - .12, z), .07, st["pole"])
        cyl((x, y - .14, z - .1), (x, y - .14, z + .1), .14, st["strap"], n=12)  # the lashing that holds the bar to the post
        for s in (-1, 1):
            ball((x + s * 1.53, y - .12, z), .11, st["strap"])
        for i in range(7):
            ring((x - 1.2 + i * .4, y - .12, z - .01), .1, .018, IRON, (0, pi / 2, 0))
        if st["finial"]:
            st["finial"](V((x, y, 6.08)))
        else:  # the Lantern Holds: a gilt spear head over a ball
            ball((x, y, 6.16), .13, GOLD)
            cyl((x, y, 6.2), (x, y, 6.75), .09, GOLD, .004, 4)
        st["emblem"](V((x, y - .135, 4.35)), 1.75)

    def cloth():
        n, m = 96, 80
        w, top, low = 2.55, 5.57, 2.55
        pale = mat("standard cloth", (.55, .53, .5), .92, scale=3, var=.22, bump=.5)

        def at(i, k):
            u, t = i / n - .5, k / m
            foot = low + .42 * max(0, .5 - abs(u) * 2.6) * 2 + .05 * sin(i * 1.9)  # two tails with a notch between
            z = top + (foot - top) * t
            return V((x + u * w * (1 - .06 * t), y - .14 + min(1, abs(u) * 3.5) * (.07 * sin(u * 17) * t + .03 * sin(u * 41 + t * 7) * t), z))

        def holed(u, t):
            ragged = .16 * noise.noise(V((u * 17, t * 21, 1.3)))
            return noise.noise(V((u * 3.3, t * 3.9, 3.1))) + ragged > .5 - .45 * t * t or t > .82 + .25 * noise.noise(V((u * 9, 0, 9)))

        faces, burnt = [], []
        for i in range(n):
            for k in range(m):
                u, t = i / n - .5, k / m
                if torn and holed(u, t):
                    continue  # holes, more of them low down, and a ragged foot
                a = i * (m + 1) + k
                if torn:
                    burnt.append(any(holed(u + du / n, t + dt / m) for du in (-4, 0, 4) for dt in (-4, 0, 4)))
                faces.append((a, a + m + 1, a + m + 2, a + 1))
        o = mesh([at(i, k) for i in range(n + 1) for k in range(m + 1)], faces, pale, .02)
        if torn:
            o.data.materials.append(mat("standard scorch", (.07, .045, .03), .95, scale=6, var=.6, bump=.5))
            for f, scorched in zip(o.data.polygons, burnt):
                f.material_index = int(scorched)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        if torn:  # only what still hangs from the top edge
            keep, todo = set(), [v for v in bm.verts if v.co.z > top - .12]
            while todo:
                v = todo.pop()
                if v not in keep:
                    keep.add(v)
                    todo += [e.other_vert(v) for e in v.link_edges]
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in keep], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()

    return made(post), made(cloth), made(trim)


# ---- the ruin ----

DOORS = []  # the places before the doors: nothing comes down in front of one


def height_at(x, y, base):
    """Where a broken building of about `base` ends, at (x, y): one field for all its parts, so what was joined stays so."""
    low = 2.4 if any((V((x, y)) - d.to_2d()).length < 1.8 for d in DOORS) else .25
    return max(low, base + base * .75 * noise.noise(V((x * .42, y * .42, 1.7))) + .22 * noise.noise(V((x * .95, y * .95, 5.2))))


def wreck(o, base, deps):
    """Cuts `o` down to the ruin line. Returns the new object, or None when nothing of it is left."""
    e = o.evaluated_get(deps)
    me = bpy.data.meshes.new_from_object(e)
    me.transform(o.matrix_world)
    lo = V([min(v.co[i] for v in me.vertices) for i in range(3)])
    hi = V([max(v.co[i] for v in me.vertices) for i in range(3)])
    mid = (lo + hi) / 2
    name = o.name
    bpy.data.objects.remove(o)
    if lo.z > height_at(mid.x, mid.y, base) + .25 or mid.z > height_at(mid.x, mid.y, base) + .9:  # a roof does not fold down: it is gone
        return None
    if hi.z > height_at(mid.x, mid.y, base) - .6:
        bm = bmesh.new()
        bm.from_mesh(me)
        for _ in range(5):  # long faces in pieces, so that the break is jagged
            long = [f for f in bm.edges if f.calc_length() > .8]
            if not long:
                break
            bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
        for v in bm.verts:
            v.co.z = min(v.co.z, height_at(v.co.x, v.co.y, base))
        bm.to_mesh(me)
        bm.free()
    new = bpy.data.objects.new(name, me)
    S.collection.objects.link(new)
    return new


def bounds(o):
    pts = [o.matrix_world @ V(c) for c in o.bound_box]
    return V([min(p[i] for p in pts) for i in range(3)]), V([max(p[i] for p in pts) for i in range(3)])


def held(objs):
    """Drops what the break left in the air (the scene check's own rule for it)."""
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    todo = [(o, scene_check.Part(o, deps)) for o in objs]
    keep = [t for t in todo if t[1].lo.z <= .3]
    todo = [t for t in todo if t[1].lo.z > .3]
    while keep and todo:
        new = [t for t in todo if any(t[1].touches(q, scene_check.GAP) for _, q in keep)]
        if not new:
            break
        todo, keep = [t for t in todo if t not in new], keep + new
    for o, _ in todo:
        bpy.data.objects.remove(o)
    return [o for o, _ in keep]


def ruin(groups):
    """Every building broken off, the walls scorched, rubble and fallen beams along the way, fires in what is left."""
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    grouped = {o.name for _, objs in groups for o in objs}
    loose = [o for o in MADE if o.type != "LIGHT" and o.name not in grouped]  # window bars, cloths: too large a thing is land or sky
    loose = [o for o in loose if max(o.dimensions) < 12 and (o.matrix_world.translation.y < 30 or o.type == "CURVE")]
    named = []
    for name, objs in groups + [("loose", loose)]:
        meshes = [o for o in objs if o.type in ("MESH", "CURVE")]
        if not meshes:
            continue
        top = max(bounds(o)[1].z for o in meshes)
        base = 2.6 if name == "loose" else 7.0 if name.endswith("far") else max(1.3, top * .34)  # the far ends of the lanes stay houses
        left = held([w for w in (wreck(o, base, deps) for o in meshes) if w])
        named.append((name, [o.name for o in left]))
    bpy.context.view_layer.update()
    every = [o for o in bpy.data.objects if o.type in ("MESH", "CURVE") and max(o.dimensions) < 40]  # all but land and sky
    there = {o.name for o in held(every)}  # a cloth or a spike whose tower is gone goes with it
    alive = set(bpy.data.objects.keys())
    broken = [(n, [bpy.data.objects[k] for k in names if k in alive and k in there]) for n, names in named]
    for o in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        if o.location.y < 25 and o.location.z > 4.5 and o.data.type == "POINT":
            o.data.energy *= .15
    for m in bpy.data.materials:  # scorched
        if m.node_tree and "light" not in m.node_tree.nodes and not m.name.startswith("standard"):
            for n in m.node_tree.nodes:
                if n.type == "VALTORGB":
                    for el in n.color_ramp.elements:
                        el.color = (el.color[0] * .42, el.color[1] * .38, el.color[2] * .37, 1)
    for m in (kit.WINDOW, GLASS, FLAME):
        m.node_tree.nodes["light"].inputs[1].default_value = .0
    bpy.context.view_layer.update()
    for key in ("torch", "smoke", "fire", "flag"):  # what moved on a part that is gone
        kit.MARKS[key][:] = []  # nothing of the town's own burns or flies: only what the sack left
    return broken


def rubble(groups, doors):
    """Fallen stones and charred beams where they stand in nobody's wall and before no door."""
    R.seed(23)
    taken = [bounds(o) for n, objs in groups for o in objs if o.type == "MESH"]
    stone = mat("fallen stone", (.04, .034, .032), .95, scale=4, var=.5, bump=1.0)
    char = mat("charred wood", (.018, .012, .01), .9, scale=6, var=.6, bump=.8)
    old = len(MADE)

    def free(x, y, r):
        if (V((x, y)) - FOOT.to_2d()).length < 1.2 + r:
            return False
        if any((V((x, y)) - d.to_2d()).length < 2.3 + r for d in doors):
            return False
        return not any(lo.x - r < x < hi.x + r and lo.y - r < y < hi.y + r and lo.z < 1.2 for lo, hi in taken if hi.x - lo.x < 8 and hi.y - lo.y < 8)

    soot = mat("soot", (.008, .006, .005), 1.0, scale=3, var=.8, bump=.6)
    for i in range(60):  # burnt patches on the ground, under everything
        x, y, r = R.uniform(-3.4, 3.4), R.uniform(-2, 22), R.uniform(.25, .85)
        rim = [r * (1 + .45 * noise.noise(V((i, k * 1.7, .5)))) for k in range(14)]
        mesh([(x + rim[k] * cos(k * pi / 7), y + rim[k] * sin(k * pi / 7), .004 + i * .00005) for k in range(14)], [tuple(range(14))], soot)
    patches = len(MADE) - old
    heaps = 0
    for _ in range(500):
        x, y = R.uniform(-4.2, 4.2), R.uniform(-1.5, 20)
        if heaps >= 34 or (abs(x) < 1.3 and R.random() < .8) or not free(x, y, .7):
            continue
        heaps += 1
        for i in range(R.randint(4, 9)):
            s = R.uniform(.12, .42)
            box((x + R.uniform(-.4, .4), y + R.uniform(-.4, .4), s * .3), (s, s * R.uniform(.7, 1.5), s * .7), stone,
                (R.uniform(-.4, .4), R.uniform(-.4, .4), R.uniform(0, 3)), .03)
        box((x, y, .08), (.9, .9, .2), stone, (0, 0, R.uniform(0, 3)), .08)
        if heaps % 3 == 0:
            a = R.uniform(0, pi)
            d = V((cos(a), sin(a), 0)) * R.uniform(.5, .65)
            cyl(V((x, y, .12)) - d, V((x, y, .5)) + d, .09, char, .08, 7)
    return ("rubble", MADE[old + patches:])


def fires(groups):
    """Flames on the broken walls and in some rubble; the game draws them, here are their coals and their light."""
    R.seed(5)
    bpy.context.view_layer.update()
    tops = []
    for name, objs in groups:
        for o in objs:
            if o.type != "MESH" or not o.data.vertices:
                continue
            v = max(o.data.vertices, key=lambda v: v.co.z)
            p = o.matrix_world @ v.co
            if .3 < p.z < 8 and -1 < p.y < 28 and abs(p.x) < 7:
                tops.append(p)
    R.shuffle(tops)
    chosen = []
    for p in tops:
        if len(chosen) < 11 and all((p - q).length > 2.6 for q in chosen):
            chosen.append(p)
    light = menu.N["light"]
    for i, p in enumerate(chosen):
        size = R.uniform(.6, 1.3)
        ball(p, .06, kit.COALS, 8, 6)
        kit.MARKS["fire"].append((p.copy(), size))
        lamp(p + V((0, -.5, .5)), 110 * size, light, .2)
        if i % 2 == 0:
            kit.MARKS["smoke"].append((p + V((0, 0, size)), 1.1))
    for p in (V((-4, 24, 3)), V((4.5, 30, 4))):
        kit.MARKS["smoke"].append((p, 2.0))


# ---- the run ----

def proxies():
    """The soldiers the game will stand here, as posts, for the scene check."""
    old = len(MADE)
    for x, y, big in SPOTS:
        cyl((x, y, 0), (x, y, 3.0 if big else 1.8), .6 if big else .3, IRON)
    return ("soldiers", MADE[old:])


def camera():
    cam = bpy.data.cameras.new("cam")
    cam.lens = CAM["lens"]
    co = bpy.data.objects.new("cam", cam)
    co.location, co.rotation_euler = (0, -CAM["back"], CAM["height"]), (rad(90), 0, 0)
    S.collection.objects.link(co)
    S.camera = co
    S.render.resolution_x, S.render.resolution_y = SIZE


def only_seen(objs, holdout=()):
    """The next render shows `objs` alone, cut where `holdout` stands before them."""
    for o in bpy.data.objects:
        if o.type in ("CAMERA", "LIGHT"):
            continue
        o.hide_render = o not in objs and o not in holdout
        o.is_holdout = o in holdout


def crop(objs):
    """Sets the render border round `objs`; returns it in pixels."""
    bpy.context.view_layer.update()
    pts = [menu.pixel(o.matrix_world @ V(c)) for o in objs for c in o.bound_box]
    x0, y0 = max(0, int(min(p[0] for p in pts)) - 4), max(0, int(min(p[1] for p in pts)) - 4)
    x1, y1 = min(SIZE[0], int(max(p[0] for p in pts)) + 4), min(SIZE[1], int(max(p[1] for p in pts)) + 4)
    S.render.border_min_x, S.render.border_max_x = x0 / SIZE[0], x1 / SIZE[0]
    S.render.border_min_y, S.render.border_max_y = 1 - y1 / SIZE[1], 1 - y0 / SIZE[1]
    return [x0, y0, x1 - x0, y1 - y0]


def banner_layers(post, cloth, trim):
    """The standard by itself in a plain warm light (the game colours the cloth, so nothing of the scene may tint it)."""
    for o in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o)
    for loc, e, col, rot in (("key", 3.6, (1, .86, .68), (rad(52), rad(28), 0)), ("fill", 1.1, (.6, .72, 1), (rad(70), rad(-50), 0))):
        d = bpy.data.lights.new(loc, "SUN")
        d.energy, d.color, d.angle = e, col, .1
        o = bpy.data.objects.new(loc, d)
        o.rotation_euler = rot
        S.collection.objects.link(o)
    for m in bpy.data.materials:  # no night haze on a thing that moves over the picture
        n = m.node_tree.nodes if m.node_tree else []
        mixes = [k for k in n if k.type == "MIX_SHADER"]
        for k in mixes:
            for link in list(m.node_tree.links):
                if link.to_socket == k.inputs[0]:
                    m.node_tree.links.remove(link)
            k.inputs[0].default_value = 0
    world((.2, .2, .22), .9)
    S.view_settings.view_transform, S.view_settings.look, S.view_settings.exposure = "Standard", "None", 0
    S.render.film_transparent = S.render.use_border = S.render.use_crop_to_border = True
    layers = {"cloth_torn": (cloth, [])} if DEFEAT else {"pole": (post, cloth), "trim": (trim, cloth), "cloth": (cloth, [])}
    out = {}
    for name, (objs, holdout) in layers.items():
        only_seen(objs, holdout)
        out[name] = crop(objs)
        render(os.path.join(OUT, name + ".webp"), menu.SAMPLES)
    return out


def main():
    camera()
    bpy.context.view_layer.update()
    n = dict(menu.N)
    if DEFEAT:  # the sky lit by what burns under it: the flames' own colour, low down
        glow = n["light"]
        n["sky"] = (tuple(.95 * c ** 1.6 for c in glow), tuple(.33 * c ** 1.6 for c in glow), (.05, .028, .028), (.014, .012, .018))
    else:  # dawn over the won place, in the faction's own fire colour
        glow = n["light"]
        n["sky"] = (tuple(min(1.0, 1.15 * c ** .7) for c in glow), tuple(.55 * c for c in glow), tuple(.12 + .2 * c for c in glow), (.05, .08, .17))
        n["moon"] = (2.6, tuple(.55 + .45 * c for c in glow))
        n["air"] = (tuple(a * 1.6 for a in n["air"][0]), n["air"][1] * 1.3)
    groups = []
    scenes.build(KIND, n, groups)
    doors = [p for p, _ in kit.MARKS["front"]]
    DOORS.extend(doors)
    if DEFEAT:
        groups = ruin(groups)
        groups.append(rubble(groups, doors))
        fires(groups)
    menu.ST = menu.look()
    post, cloth, trim = standard(menu.ST, DEFEAT)
    if kit.A.check:
        check(groups + [("standard", post + cloth + trim)] + ([] if DEFEAT else [proxies()]))
        return
    banner = set(post + cloth + trim)
    for o in banner:
        if o.type != "LIGHT":
            o.hide_render = True
    moon = bpy.data.lights.new("moon", "SUN")
    (moon.energy, moon.color), moon.angle = n["moon"], .03
    mo = bpy.data.objects.new("moon", moon)
    mo.rotation_euler = (rad(38), rad(-24), 0)
    S.collection.objects.link(mo)
    world(*n["air"])
    lamp((0, -1, 4.5), 260 if DEFEAT else 420, n["light"], 1.2)  # the fire light on the foreground, where the soldiers stand
    S.view_settings.view_transform, S.view_settings.look, S.view_settings.exposure = "AgX", "AgX - Medium High Contrast", -.2 if DEFEAT else .2
    S.render.resolution_percentage = int(menu.arg("--percent", 100))
    S.render.image_settings.file_format, S.render.image_settings.quality = "WEBP", 92
    os.makedirs(OUT, exist_ok=True)
    bpy.context.view_layer.update()

    places = {"size": SIZE, "camera": CAM, "flame": n["flame"], "light": n["light"], "embers": n["embers"], "ash": n["ash"],
              "fires": [], "smoke": [], "foot": [round(v) for v in menu.pixel(FOOT)], "soldiers": [[x, -y, big] for x, y, big in SPOTS]}
    for key in ("fire", "torch", "smoke"):
        for p, m in kit.MARKS[key]:
            if not menu.seen(V(p) + V((0, 0, m * .6)), m, set()):
                continue
            a, b = menu.pixel(p), menu.pixel(V(p) + V((m, 0, 0)))
            if 0 < a[0] < SIZE[0] and 0 < a[1] < SIZE[1]:
                places["smoke" if key == "smoke" else "fires"].append([round(a[0]), round(a[1]), round(b[0] - a[0])])
    if kit.A.view >= 0:  # --view: the whole scene with its standard and posts for soldiers, from above and from the side
        for o in banner:
            o.hide_render = False
        if not DEFEAT:
            proxies()
        for i, (at, look) in enumerate((((0, 7.9, 46), (0, 8, 0)), ((30, -6, 13), (0, 9, 1)))):
            S.camera.location, S.camera.data.lens = at, 32
            S.camera.rotation_euler = (V(look) - V(at)).to_track_quat("-Z", "Y").to_euler()
            S.view_settings.exposure = 1.2
            render(os.path.join(OUT, "%s_view%d.webp" % (LOOK, i)), menu.SAMPLES)
        return
    render(os.path.join(OUT, LOOK + ".webp"), menu.SAMPLES)
    for o in banner:
        o.hide_render = False
    places["layers"] = banner_layers(post, cloth, trim)
    with open(os.path.join(OUT, LOOK + ".json"), "w") as f:
        json.dump(places, f, indent="\t")
        f.write("\n")


def check(groups):
    doors = [(a, b, w) for (a, w), (b, _) in zip(kit.MARKS["door"], kit.MARKS["front"])]
    corner = [p for p, _ in kit.MARKS["yard"]]
    road = [V((0, y)) for y in range(-8, scenes.END[KIND] + 1)]
    scene_check.check("ending_%s_%s" % (KIND, LOOK), groups, doors, [(road, 2 * (3.9 if KIND == "humans" else scenes.WIDE))] + scenes.LANES, [],
                      [corner[i:i + 4] for i in range(0, len(corner), 4)], lambda x, y: 0.0, lambda p: p.y > -6, [("crag", "keep")])


main()
