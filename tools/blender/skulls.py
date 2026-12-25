"""The skulls of a man and of a horned beast, each sculpted once from a distance field and shared by every place that shows one
(town_kit.skull, town_beasts.beast_skull, city.skull). Both look to -y; about 1 is the radius of the old ball, so callers keep their sizes.
Look at them: blender -b --factory-startup -P tools/blender/skulls.py -- <out.png>"""
import sys

import bpy
import numpy as np
import openvdb

STEP = .022  # of the field; a tooth is .07 wide


def _seg(P, a, b, ra, rb=None):
    """A bar from a to b, round, `ra` thick at a and `rb` at b."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    t = np.clip(((P - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(P - a - t[..., None] * d, axis=-1) - (ra + (ra if rb is None else rb) * t - ra * t)


def _egg(P, c, r, tilt=0.0):
    """An ellipsoid; `tilt` turns it about x, degrees."""
    q = P - np.array(c, float)
    if tilt:
        s, k = np.sin(np.radians(tilt)), np.cos(np.radians(tilt))
        q = np.stack([q[..., 0], q[..., 1] * k + q[..., 2] * s, -q[..., 1] * s + q[..., 2] * k], -1)
    r = np.array(r, float)
    n = np.linalg.norm(q / r, axis=-1)
    return n * (n - 1) / np.maximum(np.linalg.norm(q / (r * r), axis=-1), 1e-6)


def _add(a, b, k=.08):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def _cut(a, b, k=.04):
    return -_add(-a, b, k)


def _chain(P, pts, r):
    return np.minimum.reduce([_seg(P, a, b, r) for a, b in zip(pts, pts[1:])])


def _row(P, n, cy, rx, ry, z0, z1, r, gone=()):
    """Teeth on half an ellipse round (0, cy), without those of `gone`."""
    d = np.full(P.shape[:-1], 9.0)
    for i in range(n):
        if i not in gone:
            t = np.radians(-84 + 168 * i / (n - 1))
            x, y = rx * np.sin(t), cy - ry * np.cos(t)
            big = 1 + .25 * abs(i - (n - 1) / 2) / n
            d = np.minimum(d, _seg(P, (x, y, z0), (x, y + .01, z1), r * big, r * .8 * big))
    return d


def _man(P):
    A = np.concatenate([np.abs(P[..., :1]), P[..., 1:]], -1)  # both sides alike
    d = _egg(P, (0, .10, .27), (.65, .82, .62))
    d = _add(d, _egg(P, (0, -.40, .24), (.50, .38, .44)), .15)
    d = _cut(d, _egg(A, (.86, -.22, .04), (.26, .30, .36)), .12)  # temples
    d = _add(d, _egg(A, (.30, -.46, -.06), (.25, .27, .27)), .06)  # the bone round the eye
    d = _add(d, _egg(P, (0, -.50, -.40), (.36, .36, .44)), .12)  # upper jaw
    d = _add(d, _seg(A, (0, -.79, .10), (.46, -.66, .15), .095, .08), .07)  # brow
    d = _add(d, _seg(A, (.48, -.62, .14), (.50, -.58, -.22), .06, .08), .05)  # outer rim of the socket
    d = _add(d, _seg(A, (.50, -.60, -.24), (.24, -.70, -.40), .10, .08), .07)  # cheekbone
    d = _add(d, _chain(A, [(.52, -.56, -.22), (.67, -.22, -.18), (.64, .10, -.14)], .055), .05)  # its arch to the ear
    d = _add(d, _seg(P, (0, -.80, .04), (0, -.93, -.17), .06, .045), .06)  # nose bone
    d = _cut(d, _egg(A, (.40, -.52, -.60), (.13, .30, .18)), .08)  # hollow under the cheek
    d = _cut(d, _egg(A, (.27, -.80, -.08), (.195, .40, .185), -8), .035)  # sockets
    d = _cut(d, np.minimum(_egg(P, (0, -.92, -.31), (.075, .34, .15)), _egg(A, (.055, -.90, -.41), (.065, .32, .085))), .02)  # nose hole
    d = _add(d, _row(P, 14, -.47, .27, .37, -.64, -.82, .036, (4,)), .012)
    jaw = _chain(A, [(0, -.80, -1.10), (.20, -.73, -1.09), (.42, -.38, -1.0), (.53, -.04, -.86)], .095)
    jaw = _add(jaw, _egg(A, (.57, -.02, -.56), (.065, .19, .42), 8), .08)  # its broad branch up to the ear
    jaw = _add(jaw, _egg(P, (0, -.85, -1.12), (.17, .10, .09)), .08)  # chin
    arc = [(.27 * np.sin(t), -.45 - .34 * np.cos(t), -1.0) for t in np.radians(np.linspace(-84, 84, 9))]
    jaw = _add(jaw, _chain(P, arc, .06), .06)
    jaw = _add(jaw, _row(P, 13, -.45, .26, .345, -.97, -.875, .033, (3, 9)), .012)
    d = np.minimum(d, jaw)
    crack = [(.16, -.88, .22), (.23, -.80, .40), (.17, -.70, .56), (.29, -.52, .72), (.25, -.30, .86)]
    d = _cut(d, _chain(P, crack, .016), .01)
    return d


def _beast(P):
    A = np.concatenate([np.abs(P[..., :1]), P[..., 1:]], -1)
    n0, n1 = (0, -.45, -.02), (0, -1.52, -1.0)  # along the nose
    d = _egg(P, (0, -.12, .06), (.50, .42, .44))
    d = _add(d, _egg(P, (0, -.38, .16), (.56, .46, .36), 25), .15)  # broad forehead
    d = _add(d, _seg(A, (.30, -.02, .42), (.66, .02, .46), .16, .13), .10)  # where the horns grow
    d = _add(d, _seg(P, n0, n1, .42, .19), .12)
    d = _add(d, _seg(A, (.12, -.70, -.36), (.17, -1.42, -1.06), .22, .13), .08)  # jaw with the cheek teeth
    d = _add(d, _seg(A, (.40, -.44, .16), (.56, -.70, .10), .10, .08), .07)  # rim over the socket
    d = _add(d, _egg(A, (.40, -.62, -.04), (.22, .27, .24)), .07)
    d = _add(d, _chain(A, [(.44, -.88, -.26), (.54, -.62, -.28), (.50, -.12, -.14)], .08), .08)  # cheekbone
    d = _cut(d, _egg(A, (.64, -.68, -.05), (.25, .175, .16)), .03)  # sockets, to the sides
    d = _cut(d, _egg(A, (.40, -1.02, -.52), (.13, .30, .10), 42), .07)  # hollow beside the nose
    d = _cut(d, _egg(P, (0, -1.50, -.86), (.115, .33, .10), 43), .03)  # open nose
    d = _cut(d, _egg(P, (0, -1.68, -1.10), (.05, .20, .16)), .03)  # the two prongs of the snout
    d = _add(d, _seg(P, (0, -1.10, -.44), (0, -1.36, -.68), .075, .03), .04)  # nose bone over it
    for i in range(6):  # cheek teeth
        t = i / 5
        d = _add(d, _seg(A, (.23 - .05 * t, -.72 - .42 * t, -.58 - .42 * t), (.23 - .05 * t, -.66 - .42 * t, -.70 - .42 * t), .055, .045), .012)
    crack = [(-.05, -.80, .02), (.04, -.66, .16), (-.03, -.50, .34), (.06, -.34, .47)]
    d = _cut(d, _chain(P, crack, .016), .01)
    return d


KINDS = {"man": (_man, (-.85, -1.1, -1.35), (.85, 1.1, 1.05), .93, .10), "beast": (_beast, (-.98, -1.85, -1.4), (.95, .7, .8), 1.0, 0)}


DEEP = {"man": ((.27, -.58, -.08), (.17, .20, .16)), "beast": ((.52, -.67, -.05), (.12, .15, .14))}  # the ground of the sockets


def deep(kind, p):
    """Is this point of the skull at the bottom of an eye socket (or of the man's nose)? Such faces get a dark material."""
    k, up = KINDS[kind][3:]
    x, y, z = abs(p[0]) / k, p[1] / k, (p[2] - up) / k
    (cx, cy, cz), (rx, ry, rz) = DEEP[kind]
    if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + ((z - cz) / rz) ** 2 < 1:
        return True
    return kind == "man" and x < .10 and -.72 < y < -.55 and -.5 < z < -.2


def mesh(kind, faces=None):
    """The skull as mesh data, made once; `faces` thins it out to about so many (for the game's models)."""
    name = f"skull {kind} {faces or ''}".strip()
    if name in bpy.data.meshes:
        return bpy.data.meshes[name]
    f, lo, hi, k, up = KINDS[kind]
    ax = [np.arange(a, b, STEP) for a, b in zip(lo, hi)]
    P = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    g = openvdb.FloatGrid(9.0)
    g.copyFromArray(f(P).astype(np.float32))
    pts, tri, quad = g.convertToPolygons(isovalue=0.0, adaptivity=0.0)
    pts = (pts * STEP + np.array(lo)) * k + np.array((0, 0, up))
    me = bpy.data.meshes.new(name)
    me.from_pydata(pts.tolist(), [], [q[::-1] for q in quad.tolist()] + [t[::-1] for t in tri.tolist()])
    me.update()
    if faces:
        o = bpy.data.objects.new("thin", me)
        bpy.context.scene.collection.objects.link(o)
        m = o.modifiers.new("thin", "DECIMATE")
        m.ratio = faces / (2 * len(quad) + len(tri))
        thin = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(me)
        thin.name = name
        return thin
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return me


def _look(out):
    """A sheet: both skulls from the front, three quarters and the side, full above and thinned out below."""
    s = bpy.context.scene
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    m = bpy.data.materials.new("bone")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (.42, .38, .27, 1)
    b.inputs["Roughness"].default_value = .85
    for row, thin in enumerate((None, 420)):
        for i, (kind, turn) in enumerate((k, t) for k in KINDS for t in (0, 40, 90)):
            me = mesh(kind, thin)
            print("SKULL", kind, thin, len(me.polygons))
            if not me.materials:
                me.materials.append(m)
            o = bpy.data.objects.new("s", me)
            o.location = (i * 2.5 + (i > 2) * .4, 0, -row * 2.7)
            o.rotation_euler.z = np.radians(turn)
            s.collection.objects.link(o)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 3.5, (np.radians(50), 0, np.radians(-35))
    s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type, cam.data.ortho_scale = "ORTHO", 16.6
    cam.location, cam.rotation_euler = (6.9, -20, .6), (np.radians(84), 0, 0)
    s.collection.objects.link(cam)
    s.camera = cam
    s.world = bpy.data.worlds.new("w")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (.10, .11, .13, 1)
    s.render.engine, s.cycles.samples, s.cycles.use_denoising = "CYCLES", 48, True
    s.render.resolution_x, s.render.resolution_y = 1560, 620
    s.render.filepath = out
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    _look(sys.argv[sys.argv.index("--") + 1])
