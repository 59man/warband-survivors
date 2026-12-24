"""One run over many assets: faces in one plane, inside-out parts, loose parts and a sheet of four views (front, side, back,
above) of each, for the check of note 60. --at enlarges one spot. Troops are built from units.py (shooters twice: bow drawn and hand weapon), other
models are read from their .glb. Look at the sheets; not every hit is a fault.

  blender -b -P tools/blender/asset_check.py -- [--only key1,key2] [--glb a.glb,b.glb] [--out build/shots/assets] [--no-shots]

ZFACE: triangle pairs of one facing, in one plane (2 mm) and overlapping, of two colours (one colour does not flicker),
where a camera can see them;
the figure after the colours is the overlapping area in cm2 (roughly), the point is where (Blender axes, the model faces -Y).
"""
import argparse
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector as V
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)
import check_parts  # noqa: E402
import units  # noqa: E402

VIEWS = [("front", (0, -1, .08)), ("side", (1, 0, .08)), ("back", (0, 1, .08)), ("above", (0, -.45, 1))]


def samples(a, b, c, n=6):
    for i in range(n):
        for j in range(n - i):
            u, v = (i + .33) / n, (j + .33) / n
            yield a + (b - a) * u + (c - a) * v


def inside(q, a, b, c, n):
    return all((v - u).cross(q - u).dot(n) > 1e-7 for u, v in ((a, b), (b, c), (c, a)))


def seen(bvh, p, n):
    """Can a camera above the ground see the point p of a face turned n? (A ray from it gets away.)"""
    q = p + n * .004
    side = n.orthogonal().normalized()
    for k in range(9):
        d = n if k == 0 else (n + (Matrix.Rotation(k * .785, 3, n) @ side) * 1.2).normalized()
        if d.z > -.3 and bvh.ray_cast(q, d)[0] is None:
            return True
    return False


def zfaces(me, colour, eps=.002):
    """{(colour, colour): [area in m2, a point]} over pairs of faces."""
    me.calc_loop_triangles()
    co = [v.co.copy() for v in me.vertices]
    tris = [(tuple(t.vertices), t.normal.copy(), colour(t.polygon_index), t.polygon_index) for t in me.loop_triangles]
    bvh = BVHTree.FromPolygons(co, [t[0] for t in tris])
    out = {}
    for i, (vi, n, col, poly) in enumerate(tris):
        a, b, c = (co[k] for k in vi)
        area = (b - a).cross(c - a).length / 2
        pts = list(samples(a, b, c))
        for p in pts:
            if not seen(bvh, p, n):
                continue
            for _, _, j, _ in bvh.find_nearest_range(p, eps):
                vj, n2, col2, poly2 = tris[j]
                if j <= i or poly2 == poly or col2 == col or n.dot(n2) < .999:
                    continue
                a2, b2, c2 = (co[k] for k in vj)
                d = n2.dot(p - a2)
                if abs(d) < eps and inside(p - n2 * d, a2, b2, c2, n2):
                    e = out.setdefault(tuple(sorted((col, col2))), [0.0, p])
                    e[0] += area / len(pts)
    return out


def inside_out(bm):
    bad = 0
    seen = set()
    for f in bm.faces:
        if f in seen:
            continue
        st, comp = [f], []
        seen.add(f)
        while st:
            g = st.pop()
            comp.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        st.append(h)
        if any(len(e.link_faces) != 2 for g in comp for e in g.edges):
            continue
        o = comp[0].verts[0].co
        vol = 0.0
        for g in comp:
            vs = [v.co - o for v in g.verts]
            for k in range(1, len(vs) - 1):
                vol += vs[0].dot(vs[k].cross(vs[k + 1]))
        bad += vol < -1e-9
    return bad


def report(label, ob, colour):
    z = zfaces(ob.data, colour)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.transform(ob.matrix_world)
    inv = inside_out(bm)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    parts, loose, buried = check_parts.loose_parts(bm)
    bm.free()
    worst = sorted(((v[0] * 1e4, k, v[1]) for k, v in z.items() if v[0] > 4e-4), reverse=True)
    print("CHECK %-22s tris=%d zface=%d inside_out=%d floating=%d buried=%d %s" % (
        label, sum(len(p.vertices) - 2 for p in ob.data.polygons), len(worst), inv, len(loose), buried, " | ".join(loose[:5])))
    for cm2, k, p in worst[:6]:
        print("ZFACE %-22s %s/%s %.0f at (%.2f %.2f %.2f)" % (label, k[0], k[1], cm2, *p))


def studio():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    sh = scene.display.shading
    sh.light, sh.color_type, sh.show_cavity, sh.show_object_outline = "STUDIO", "MATERIAL", True, False
    sh.show_shadows, sh.shadow_intensity = True, .3
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("w")
    scene.world.color = (.32, .34, .38)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    scene.collection.objects.link(cam)
    scene.camera = cam
    return scene, cam


def views(path, ob, px, at=None):
    scene, cam = bpy.context.scene, bpy.context.scene.camera
    for o in scene.collection.objects:
        if o.type == "MESH":
            o.hide_render = o is not ob
    co = [ob.matrix_world @ v.co for v in ob.data.vertices]
    lo, hi = (V(map(f, zip(*co))) for f in (min, max))
    c, size = (V(at[:3]), at[3]) if at else ((lo + hi) / 2, max(hi - lo) * 1.05)
    cam.data.ortho_scale = size
    scene.render.resolution_x = scene.render.resolution_y = px
    for name, d in VIEWS:
        d = V(d).normalized()
        cam.location = c + d * 60
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = "%s_%s.png" % (path, name)
        bpy.ops.render.render(write_still=True)


def only_gear(ob, drop):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    tag = bm.verts.layers.float["flame"]
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v[tag] == drop], context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--glb", default="")
    ap.add_argument("--out", default="build/shots/assets")
    ap.add_argument("--px", type=int, default=480)
    ap.add_argument("--variant", type=int, default=0)
    ap.add_argument("--no-shots", action="store_true")
    ap.add_argument("--at", default="", help="x,y,z,size: an enlarged look at this spot instead of the whole model")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    out = os.path.abspath(a.out)
    at = [float(x) for x in a.at.split(",")] if a.at else None
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    units._mats.clear()
    studio()
    keys = [k for k in a.only.split(",") if k] or ([] if a.glb else list(units.UNITS))
    for key in keys:
        units.VARIANT = a.variant
        states = [("", None)]
        for label, drop in states:
            m = units.Model(key, units.UNITS[key][0], units.UNITS[key][1])
            units.UNITS[key][2](m)
            if a.variant and not m.varied:
                m.bm.free()
                continue
            ob = m.finish()
            tag = [d.value for d in ob.data.attributes["flame"].data]
            obs = [("", ob)]
            if units.NEAR in tag:  # two weapon states: look at each by itself
                other = ob.copy()
                other.data = ob.data.copy()
                bpy.context.scene.collection.objects.link(other)
                only_gear(ob, units.NEAR)
                only_gear(other, units.FAR)
                obs = [("_far", ob), ("_near", other)]
            for suffix, o in obs:
                name = key + ("_v%d" % a.variant if a.variant else "") + suffix
                mats = o.data.materials
                polys = o.data.polygons
                report(name, o, lambda i: mats[polys[i].material_index].name)
                if not a.no_shots:
                    views(os.path.join(out, name), o, a.px, at)
    for path in [p for p in a.glb.split(",") if p]:
        for o in [o for o in bpy.data.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))
        obs = [o for o in bpy.context.scene.collection.all_objects if o.type == "MESH"]
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        if len(obs) > 1:
            bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active
        name = os.path.splitext(path.split("models/")[-1])[0].replace("/", "_")
        ca = ob.data.color_attributes
        if ca:
            data, polys = ca[0].data, ob.data.polygons
            point = ca[0].domain == "POINT"
            colour = lambda i: "#%02x%02x%02x" % tuple(int(255 * max(0, x) ** (1 / 2.2)) // 8 * 8 for x in data[
                polys[i].vertices[0] if point else polys[i].loop_start].color[:3])
            bpy.context.scene.display.shading.color_type = "VERTEX"
        else:
            colour = lambda i: str(ob.data.polygons[i].material_index)
            bpy.context.scene.display.shading.color_type = "MATERIAL"
        report(name, ob, colour)
        if not a.no_shots:
            views(os.path.join(out, name), ob, a.px, at)


main()
