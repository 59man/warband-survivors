"""The painted towns of the town screen (owner note 12): one wide picture for each faction, cut into layers.

blender -b -P tools/blender/town.py -- <humans|dead|cult|beasts|crown> [--only base,keep,smithy] [--percent 100] [--samples 64]
    assets/ui/town/<kind>/<layer>.webp       the layer by daylight, transparent round it, its shadow on the ground included
    assets/ui/town/<kind>/<layer>_lamp.webp  the light of its own fires and windows, on black: the game adds it
    assets/ui/town/<kind>/places.json        where everything goes, in pixels of the 2560 x 1440 picture (ui/town_picture.gd)
blender -b -P tools/blender/town.py -- <kind> --view 3 [--hour day|night] [--work keep] --out build/shots/town.png [--percent 50] [--samples 16]
    a look at the whole town with every building at that level

blender -b -P tools/blender/town.py -- <kind> --check   (scene_check.py: buildings in each other, doors, roads, floating parts)

blender -b -P tools/blender/town.py -- <kind> --look barracks,market [--view 3] --out build/shots/look [--percent 25] [--samples 8]
    each building enlarged from the front, the side, the back and above: build/shots/look_<key>_<front|side|back|above>.png; "town" is all of it

Layers: "base" (the land, with an empty sky: the game draws it), "houses_1", "houses_2" (a town's and a city's houses), and for each
building <key>_0 (its plot), <key>_1 ... <key>_<last>, and <key>_work (the scaffold round it).
Local coordinates of a building: its front looks to -y, the camera's side. One unit is a metre.
"""
import importlib
import json
import os
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from town_kit import *  # noqa: E402,F403
import town_kit as kit  # noqa: E402

town = importlib.import_module("town_" + kit.KIND)
S = kit.S
MARGIN = 34  # pixels round a layer for its shadow and the light it throws


def made(fn, *args):
    """The objects and marks that fn makes."""
    old, n = len(MADE), {k: len(v) for k, v in MARKS.items()}
    fn(*args)
    marks = {k: v[n[k]:] for k, v in MARKS.items()}
    return set(MADE[old:]), marks


def px(p):
    q = world_to_camera_view(S, S.camera, V(p))
    return q.x * SIZE[0], (1 - q.y) * SIZE[1]


def per_metre(p):
    return SIZE[0] * S.camera.data.lens / 36 / -(S.camera.matrix_world.inverted() @ V(p)).z


def hull(pts):
    pts = sorted(set((round(x), round(y)) for x, y in pts))
    def half(ps):
        out = []
        for p in ps:
            while len(out) > 1 and (out[-1][0] - out[-2][0]) * (p[1] - out[-2][1]) - (out[-1][1] - out[-2][1]) * (p[0] - out[-2][0]) <= 0:
                out.pop()
            out.append(p)
        return out[:-1]
    return [list(p) for p in half(pts) + half(pts[::-1])]


def corners(objs, shadow=False, behind=-999):
    """The pixels of every corner further than `behind`; `shadow`: where the sun throws it on the ground."""
    pts = [o.matrix_basis @ v.co for o in objs if o.type == "MESH" for v in o.data.vertices]
    pts = [p for p in pts if p.y > behind]
    if shadow:
        d = bpy.data.objects["sun"].rotation_euler.to_matrix() @ V((0, 0, -1))
        top, pts = pts, [p - d * (max(0, p.z - land(p.x, p.y)) / d.z) for p in pts]
        for _ in range(3):  # the ground may be lower where the shadow falls: it gets longer
            pts = [p - d * (max(0, p.z - land(q.x, q.y)) / d.z) for p, q in zip(top, pts)]
    return [px(p) for p in pts]


def light(day, lamps):
    """Daylight and lamplight are drawn apart; the game adds them up for the hour."""
    for o in bpy.data.objects:
        if o.type == "LIGHT":
            o.hide_render = not (day if o.data.type == "SUN" else lamps)
    S.world.node_tree.nodes["Background"].inputs[1].default_value = .62 if day else 0
    for m in bpy.data.materials:
        for n in m.node_tree.nodes if m.use_nodes else ():
            if n.name == "haze":
                n.inputs[1].default_value = 1 if day else 0
            elif n.name == "light":
                coals = m.name.startswith("coals")  # they glow by day as well
                n.inputs[1].default_value = (2.2 if m.name.startswith("window") else 9) if lamps else .45 if coals else 0


def camera():
    cam = bpy.data.cameras.new("cam")
    cam.lens, cam.clip_end = town.CAMERA[2], 2000
    co = bpy.data.objects.new("cam", cam)
    co.location, co.rotation_euler = town.CAMERA[0], (rad(90 - town.CAMERA[1]), 0, 0)
    S.collection.objects.link(co)
    S.camera = co
    S.render.resolution_x, S.render.resolution_y = SIZE
    S.render.resolution_percentage = A.percent
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy, sun.color, sun.angle = town.SUN
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (rad(48), 0, rad(-42))
    S.collection.objects.link(so)
    world(town.SKY, .62)
    S.view_settings.view_transform, S.view_settings.look, S.view_settings.exposure = "AgX", "AgX - Medium High Contrast", town.EXPOSURE
    S.render.use_persistent_data = True
    S.render.film_transparent = True
    bpy.context.view_layer.update()


def check(layers):
    """Every building at its last level; a house is a building of its own."""
    import scene_check
    of = {o: key for key, objs, _, _ in layers.values() for o in objs}
    groups = [("%s %d" % (of.get(objs[0], "land"), i), objs) for i, objs in enumerate(kit.PLACES) if objs and objs[0] not in GROUND]
    doors = [(a, b, w) for (a, w), (b, _) in zip(MARKS["door"], MARKS["front"])]
    corner = [p for p, _ in MARKS["yard"]]
    yards = [corner[i:i + 4] for i in range(0, len(corner), 4)]
    seen = lambda p: p.y < 300 and 0 < px((p.x, p.y, land(p.x, p.y)))[0] < SIZE[0] and px((p.x, p.y, land(p.x, p.y)))[1] < SIZE[1]
    def floor(x, y):
        """The land, and the paving of a square that lies on it."""
        return max([land(x, y)] + [land(*c) + .2 for c, a, b in town.SQUARES if abs(x - c[0]) < a and abs(y - c[1]) < b])
    scene_check.check(kit.KIND, groups, doors, kit.ROADS, town.SQUARES, yards, floor, seen, town.JOINED)


def look(layers):
    """Every building of --look alone in the picture's middle, from four sides."""
    S.render.film_transparent = False
    light(True, False)
    S.render.image_settings.file_format = "PNG"
    S.render.resolution_x, S.render.resolution_y = 2400, 1800
    cam = S.camera
    for key in A.look.split(","):
        objs = [o for k, os_, _, _ in layers.values() for o in os_ if (k == key or key == "town") and o.type == "MESH"]
        pts = [o.matrix_world @ V(c) for o in objs for c in o.bound_box]
        lo, hi = V([min(p[i] for p in pts) for i in range(3)]), V([max(p[i] for p in pts) for i in range(3)])
        mid, r = (lo + hi) / 2, (hi - lo).length / 2
        cam.data.lens = 50
        for name, az, el in (("front", 0, 14), ("side", 75, 22), ("back", 180, 26), ("above", 0, 80)):
            d = V((sin(rad(az)) * cos(rad(el)), -cos(rad(az)) * cos(rad(el)), sin(rad(el))))
            cam.location = mid + d * r * 2.9
            cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
            for k, os_, _, _ in layers.values():  # the neighbours only from the front
                for o in os_:
                    if o.type != "LIGHT":
                        o.hide_render = name != "front" and key not in ("town", k)
            render(os.path.abspath("%s_%s_%s.png" % (A.out, key, name)), A.samples)


def main():
    A.view = 9 if A.view < 0 and (A.check or A.look) else A.view
    camera()
    base, base_marks = made(town.land_and_roads)
    layers = {}  # name -> (key, objects, marks, place)
    for n, fn in enumerate(town.HOUSES):
        layers["houses_%d" % (n + 1)] = ("houses_%d" % (n + 1), *made(fn), None)
    want = set(A.only.split(",")) if A.only else None
    for key, (x, y, turn, size, last, fn) in town.BUILDINGS.items():
        levels = range(last + 1) if A.view < 0 else [min(A.view, last)]
        for lv in levels:
            def one(lv=lv):
                with Spot(x, y, turn, z=None if size else 0):
                    fn(lv) if lv else (plot(size[0], size[1]) if size else None)
            if lv or size:
                layers["%s_%d" % (key, lv)] = (key, *made(one), (x, y))
        if size and (A.view < 0 or key == A.work):
            def poles():
                with Spot(x, y, turn):
                    scaffold(*size)
            layers[key + "_work"] = (key, *made(poles), (x, y))
    bpy.context.view_layer.update()
    print("TOWN %s objects=%d layers=%d" % (kit.KIND, len(bpy.data.objects), len(layers)))
    if A.check:
        check(layers)
        return
    if A.look:
        look(layers)
        return
    if A.view >= 0:
        S.render.film_transparent = False
        light(A.hour == "day", A.hour != "day")
        S.render.image_settings.file_format = "PNG"
        render(os.path.abspath(A.out), A.samples)
        return

    os.makedirs(OUT, exist_ok=True)
    marks = lambda ms: {k: [[round(c, 1) for c in px(p)] + [round(s * per_metre(p), 1)] for p, s in v] for k, v in ms.items() if v and k not in ("door", "front", "yard")}
    order = sorted(town.BUILDINGS, key=lambda k: -(town.BUILDINGS[k][1] if town.BUILDINGS[k][3] else 999))
    places = {"size": SIZE, "order": order, "folk": town.FOLK, "layers": {"base": {"rect": [0, 0, *SIZE], **marks(base_marks)}}, "hit": {}, "walks": []}
    for name, (key, objs, ms, _) in layers.items():
        outline = corners(objs)
        pts = outline + corners(objs, True)
        x0, y0 = max(0, int(min(p[0] for p in pts)) - MARGIN), max(0, int(min(p[1] for p in pts)) - MARGIN)
        x1, y1 = min(SIZE[0], int(max(p[0] for p in pts)) + MARGIN), min(SIZE[1], int(max(p[1] for p in pts)) + MARGIN)
        places["layers"][name] = {"rect": [x0, y0, x1 - x0, y1 - y0], **marks(ms)}
        if not name.startswith("houses") and not name.endswith("_work"):
            places["hit"][name] = hull(corners(objs, behind=town.WALL_Y - 6) if key == "wall" else outline)  # the side walls would put the whole town inside it
    for walk in town.WALKS:
        line = curve(walk["at"], 4)
        places["walks"].append({"after": walk["after"], "at": [[*(round(c, 1) for c in px((p.x, p.y, land(p.x, p.y)))), round(per_metre((p.x, p.y, 0)), 2)] for p in line]})
    with open(os.path.join(OUT, "places.json"), "w") as f:
        json.dump(places, f, separators=(",", ":"))
        f.write("\n")

    S.render.image_settings.file_format, S.render.image_settings.quality = "WEBP", 90
    S.render.use_border = S.render.use_crop_to_border = True
    everything = [o for o in bpy.data.objects if o.type in ("MESH", "CURVE")]
    spots = [o for o in bpy.data.objects if o.type == "LIGHT" and o.data.type != "SUN"]
    for name in ["base"] + list(layers):
        if want and name not in want and name.rsplit("_", 1)[0] not in want:
            continue
        mine = base if name == "base" else layers[name][1]
        before = layers["houses_1"][1] if name == "houses_2" else set()  # a city has these too, and some stand in front
        x, y, w, h = places["layers"][name]["rect"]
        S.render.border_min_x, S.render.border_max_x = x / SIZE[0], (x + w) / SIZE[0]
        S.render.border_min_y, S.render.border_max_y = 1 - (y + h) / SIZE[1], 1 - y / SIZE[1]
        for day in (True, False):
            light(day, not day)
            S.render.film_transparent = day
            for o in everything:
                o.hide_render = not (o in mine or o in base or o in before)
                o.is_shadow_catcher = day and name != "base" and o in GROUND
                o.visible_shadow = name == "base" or o in mine or o in GROUND or not day  # the land's own shadows are on the land
                o.is_holdout = day and name != "base" and (o in base and o not in GROUND or o in before)
            for o in spots:
                o.hide_render = day or o not in mine
            render(os.path.join(OUT, name + ("" if day else "_lamp") + ".webp"), A.samples if day else max(16, A.samples // 2))
        print("LAYER", name, w, h, flush=True)


main()
