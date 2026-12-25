"""Builds every unit model of Warband Survivors from primitives, exports one .glb each and renders previews.

Run:  blender -b -P tools/blender/units.py -- [--only key1,key2] [--samples N] [--no-render] [--single-surface] [--variants N]

--single-surface writes only <key>_ss.glb (one material, colours baked to a vertex colour with dirt and wear, alpha
0.45 to 1 on the "team" faces (lower where mud stains the cloth), 0 elsewhere) beside the normal files and skips the
normal export and the previews. The wear is only in _ss.glb, so the Cycles previews show clean colours.

--variants N writes the variants 1 to N-1 of every human-sized troop as <key>_v<i>_ss.glb (variant 0 is the plain
<key>_ss.glb and is not rebuilt): the shared builders head, kettle, cap, hood, sword and polearm look at VARIANT and
change a detail (beard, headband, nasal bar, crest, hat brim, feather, blade, spear head). A troop none of them changed
has no variants, nor does the Captain. UnitRenderer draws a unit with variant id % count.

Conventions: metres, Z up, the model faces -Y (-Y in Blender is +Z in Godot), origin on the ground between the feet.
One joined mesh per model, named after the display name. The material called "team" is recoloured per side in game
(default deep blue for the player, dark blood red for enemies).

Part tags (phase 10 Part 2): every vertex carries a part id (BODY, LEG_L ... WHEEL below) and the joint it swings round;
the shader turns a part round its joint per animation clip. Helpers set the part (legs per leg, arm per side, a weapon or
shield takes the arm whose hand holds it, horse legs and neck, engine arms and wheels); builder code that places things by
hand wraps them in `with m.part(ARM_R, shoulder_point):`. The export writes UV0 = (part, 0) and UV1 = (pivot height,
pivot depth), the pivot in Godot axes (Y up, depth along +Z = the way the model faces). A weapon or shield built by hand
(not through an @held helper) in an arm's hand is wrapped in `with m.carry(hand_point):` (the arm whose hand is there).
What a clip can move or hide by itself is built in `with m.loose(STRING):` (the middle of a bowstring) or `with m.loose(LOAD):` (the arrow,
bolt, javelin or stone that leaves at the shot): its part id is 16 x the kind + the part that carries it. What swings about the
fist (`with m.swing(hand):`, a sling, a javelin) keeps its own direction whatever the arm does. An arm built with
`elbow=True` has the elbow for its grip. A weapon in both hands, a spear and a flail are built in `with wield(m, hold, ...)`: weapon
and arms are kinds of their own on the BODY part, and the arms follow the weapon. The grip and the depth of a centaur's trunk go to UV2 and UV3 (x, height; depth, 2 + trunk
depth, -1 for its horse half, 10 + the shoulder's x for an arm with an elbow), written only for the models that have them.
Flames (`with m.flame(base_z):`, used by cult_flame and the candles) also write UV0.y = 1 + the flame's base height in
metres (0 = not a flame): the shader flickers and lights them whatever part they belong to (they keep their arm).

Adding a troop type: write a short function with the @unit decorator at the bottom and call the shared parts
(legs, torso, arm, head, kettle, shield_heater, polearm, bow, horse ...). Add its key to the game's data table.
"""
import argparse
import math
import os
import sys
import functools
from contextlib import contextmanager
from math import cos, pi, radians as rad, sin, sqrt

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector as V

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cycles_gpu import use_gpu  # noqa: E402

try:
    ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
except NameError:
    ROOT = os.getcwd()
OUT_DIR = os.path.join(ROOT, "assets", "models")
PREVIEW_DIR = os.path.join(ROOT, "build", "preview")

# ---------------------------------------------------------------- materials
# name: (sRGB hex, roughness, metallic). Muted and dirty on purpose; "team" and "team_red" are the two side colours.
PALETTE = {
    "team": ("#27365a", 0.9, 0.0),
    "team_red": ("#62191a", 0.9, 0.0),
    "steel": ("#7d8084", 0.5, 0.6),       # dirty plate; the export varies it per face so plates look dented
    "mail": ("#5b5d5e", 0.7, 0.5),        # ring mail: darker and duller than plate
    "rust": ("#7b4524", 0.85, 0.2),
    "leather": ("#5f4129", 0.85, 0.0),
    "cloth_dark": ("#4b443a", 1.0, 0.0),
    "cloth": ("#6e6550", 1.0, 0.0),       # undyed wool
    "padded": ("#8b7e63", 1.0, 0.0),      # quilted linen jack of the poorer troops
    "skin": ("#94705a", 0.9, 0.0),
    "wood": ("#6a4a2d", 1.0, 0.0),
    "bone": ("#cfc6a8", 0.9, 0.0),
    "mud": ("#3d3022", 1.0, 0.0),
    "flesh_dead": ("#7d8a6c", 0.9, 0.0),  # grey-green rotting skin
    "rot": ("#4e563f", 0.95, 0.0),        # darker rotten patches
    "hide": ("#6e4f38", 0.9, 0.0),
    "glow": ("#a8e63a", 0.5, 0.0),
    "brass": ("#a87f35", 0.42, 0.55),     # fittings and the sun of the Crown (note 72); does not glow
    "lamp": ("#e9b04c", 0.5, 0.0),        # warm lantern light of the Humans
    "hair": ("#33291f", 1.0, 0.0),        # dark beard
    "grey": ("#8c8a84", 1.0, 0.0),        # grey beard and feather
}
VARIANT = 0  # which look of a troop is built (0 = the plain model); see the module docstring
_mats = {}
# part ids (the shader's clip table uses the same numbers)
BODY, LEG_L, LEG_R, ARM_L, ARM_R = 0, 1, 2, 3, 4
MOUNT_FL, MOUNT_FR, MOUNT_BL, MOUNT_BR, MOUNT_NECK = 5, 6, 7, 8, 9
ENGINE_ARM, WHEEL = 10, 11


def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mat(name):
    if name in _mats:
        return _mats[name]
    hexc, rough, metal = PALETTE[name]
    rgb = lin(hexc)
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1.0)
    m.use_nodes = True
    for n in m.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            n.inputs["Base Color"].default_value = (*rgb, 1.0)
            n.inputs["Roughness"].default_value = rough
            n.inputs["Metallic"].default_value = metal
            if name in ("glow", "lamp"):
                n.inputs["Emission Color"].default_value = (*rgb, 1.0)
                n.inputs["Emission Strength"].default_value = 3.0
    _mats[name] = m
    return m


# ---------------------------------------------------------------- geometry helpers
def X(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """Location, Euler rotation (radians) and scale as one 4x4 matrix."""
    return Matrix.Translation(loc) @ Euler(rot, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((*scale, 1))


def ring(cx, cy, z, rx, ry, n, a0=0.0):
    return [V((cx + rx * cos(a0 + 2 * pi * j / n), cy + ry * sin(a0 + 2 * pi * j / n), z)) for j in range(n)]


def ring_xz(y, zc, rx, rz, n=6, k=1.0):
    return [V((k * rx * cos(2 * pi * j / n), y, zc + k * rz * sin(2 * pi * j / n))) for j in range(n)]


def crescent(cx, cy, z, rx, ry, thick, a0, a1, n=5):
    """A thin curved band (outer arc + inner arc), for cloaks that hang only on one side of the body."""
    out = [V((cx + rx * cos(a0 + (a1 - a0) * j / (n - 1)), cy + ry * sin(a0 + (a1 - a0) * j / (n - 1)), z)) for j in range(n)]
    inn = [V((cx + (rx - thick) * cos(a1 + (a0 - a1) * j / (n - 1)), cy + (ry - thick) * sin(a1 + (a0 - a1) * j / (n - 1)), z)) for j in range(n)]
    return out + inn


def ik(sh, hand, l1, l2, hint):
    """Two-bone chain from sh towards hand; returns (middle joint bent towards hint, reachable end point)."""
    sh, hand, hint = V(sh), V(hand), V(hint)
    d = hand - sh
    dist = max(min(d.length, l1 + l2 - 1e-3), 1e-3)
    dn = d.normalized()
    hand = sh + dn * dist
    a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = sqrt(max(l1 * l1 - a * a, 0.0))
    p = hint - dn * hint.dot(dn)
    p = p.normalized() if p.length > 1e-6 else V((0, 0, 1))
    return sh + dn * a + p * h, hand


STRING, LOAD, FORE, UPPER, POLE, FORE_LEFT, UPPER_LEFT, BALL, SPARE = 1, 2, 3, 4, 5, 6, 7, 8, 9  # Model.loose
FAR, NEAR = -1.0, -2.0  # Model.gear: values of the flame layer (a flame's are over 1), exported as UV.y .25 and .4


def _outward(bm):
    """Turns round any closed part that recalc_face_normals left inside out (thin notched plates: pennons, banners)."""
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
        o = comp[0].verts[0].co.copy()
        vol = 0.0
        for g in comp:
            vs = [v.co - o for v in g.verts]
            for k in range(1, len(vs) - 1):
                vol += vs[0].dot(vs[k].cross(vs[k + 1]))
        if vol < -1e-9 and all(len(e.link_faces) == 2 for g in comp for e in g.edges):
            bmesh.ops.reverse_faces(bm, faces=comp)


class Model:
    """One model under construction: all parts are written into a single bmesh, material index per face."""

    def __init__(self, key, name, side):
        self.key, self.name, self.side = key, name, side
        self.bm = bmesh.new()
        self.slots = []
        self.off = V((0, 0, 0))
        self.scale = 1.0
        self.varied = False  # a shared builder changed something because VARIANT is not 0
        self.part_id = BODY  # tag for the vertices made now, and the joint (a point, offset included) it swings round
        self.pivot = V((0, 0, 0))
        self.hands = []  # (hand point with offset, part id, pivot) of every arm built: a weapon takes the nearest one
        self.flame_base = None  # a flame being built: its base height (offset included)
        self.gear_tag = 0.0  # see gear()
        self.pl = (self.bm.verts.layers.int.new("part"), self.bm.verts.layers.float.new("piv_y"), self.bm.verts.layers.float.new("piv_z"),
                   self.bm.verts.layers.float.new("flame"))
        self.kind = 0  # see loose()
        self.grip = None  # see swing()
        self.trunk = 0.0  # depth of the axis the upper body turns about (y; a centaur's is in front of the horse)
        self.shoulder = 0.0  # x of the shoulder of an arm with an elbow
        self.gl = tuple(self.bm.verts.layers.float.new("grip_" + c) for c in "xyzts")

    @contextmanager
    def at(self, offset, trunk=False):
        """trunk: what is built inside is an upper body of its own that turns about the vertical through offset (a centaur)."""
        old = self.off, self.trunk
        self.off = self.off + V(offset)
        if trunk:
            self.trunk = self.off.y
        try:
            yield
        finally:
            self.off, self.trunk = old

    @contextmanager
    def loose(self, kind):
        """What is built inside goes with the part that carries it, but a clip can move it (STRING) or move and hide it (LOAD).
        FORE and UPPER are the two halves of an arm with an elbow (see arm)."""
        old, self.kind = self.kind, kind
        try:
            yield
        finally:
            self.kind = old

    @contextmanager
    def swing(self, grip):
        """What is built inside hangs in the fist at `grip` and turns about it by the clip's `weapon`, not with the arm."""
        old, self.grip = self.grip, None if grip is None else V(grip) + self.off
        try:
            yield
        finally:
            self.grip = old

    def cord(self, a, b, r, mat_):
        """A cord from a, on the part being built, to b, which a clip pulls (STRING)."""
        self.limb(a, b, r, r, mat_, n=3)
        self.bm.verts.ensure_lookup_table()
        for v in self.bm.verts[-3:]:
            v[self.pl[0]] = self.part_id + 16 * STRING

    @contextmanager
    def part(self, pid, pivot):
        """Everything built inside belongs to part pid and swings round pivot (a point in this model's coordinates)."""
        old = self.part_id, self.pivot
        self.part_id, self.pivot = pid, V(pivot) + self.off
        try:
            yield
        finally:
            self.part_id, self.pivot = old

    @contextmanager
    def hold(self, grip, reach=.2):
        """A weapon or shield built inside takes the part of the arm whose hand is nearest to grip (within reach);
        held by no hand (a sidearm on the belt, a banner) it stays BODY. Inside an explicit part it does nothing."""
        best = None
        if self.part_id == BODY:
            g = V(grip) + self.off
            for hp, pid, piv in self.hands:
                d = (hp - g).length
                if d <= reach and (best is None or d < best[0]):
                    best = (d, pid, piv)
        if best is None:
            yield
            return
        old = self.part_id, self.pivot
        self.part_id, self.pivot = best[1], best[2]
        try:
            yield
        finally:
            self.part_id, self.pivot = old

    @contextmanager
    def carry(self, hand):
        """What is built inside moves with the arm whose hand is nearest to `hand` (a weapon, banner or staff built by
        hand, at any distance from the fist: the whole pole follows). Inside an explicit part it does nothing."""
        best = None
        if self.part_id == BODY:
            g = V(hand) + self.off
            for hp, pid, piv in self.hands:
                if best is None or (hp - g).length < best[0]:
                    best = ((hp - g).length, pid, piv)
        old = self.part_id, self.pivot
        if best is not None:
            self.part_id, self.pivot = best[1], best[2]
        try:
            yield
        finally:
            self.part_id, self.pivot = old

    @contextmanager
    def flame(self, base_z):
        """Vertices made inside are a flame standing at height base_z: the shader flickers and lights them."""
        old = self.flame_base
        self.flame_base = base_z + self.off.z
        try:
            yield
        finally:
            self.flame_base = old

    @contextmanager
    def gear(self, kind):
        """What is built inside is drawn only while the man shoots ("far": the bow and the arms that draw it) or only while
        he fights hand to hand ("near": the same arms on guard with a short weapon). The shader shows one of the two."""
        old = self.gear_tag
        self.gear_tag = {"far": FAR, "near": NEAR}[kind]
        try:
            yield
        finally:
            self.gear_tag = old

    def _vert(self, p):
        v = self.bm.verts.new(p + self.off)
        v[self.pl[0]], v[self.pl[1]], v[self.pl[2]] = self.part_id + 16 * self.kind, self.pivot.y, self.pivot.z
        v[self.gl[0]], v[self.gl[1]], v[self.gl[2]] = self.grip or (0, 0, 0)
        v[self.gl[3]], v[self.gl[4]] = self.trunk, self.shoulder
        v[self.pl[3]] = self.gear_tag if self.flame_base is None else 1.0 + self.flame_base
        return v

    def _mi(self, name):
        if name == "team" and self.side == "enemy":
            name = "team_red"
        if name not in self.slots:
            self.slots.append(name)
        return self.slots.index(name)

    def _face(self, verts, name):
        try:
            self.bm.faces.new(verts).material_index = self._mi(name)
        except ValueError:
            pass  # degenerate or duplicate face

    def loft(self, rings, mats):
        """Closed solid through rings (first to last, each a list of points; a one-point ring is an apex)."""
        vr = [[self._vert(p) for p in r] for r in rings]
        n = len(rings) - 1
        mats = list(mats) if isinstance(mats, (list, tuple)) else [mats] * n
        for i in range(n):
            a, b = vr[i], vr[i + 1]
            if len(a) == len(b):
                k = len(a)
                for j in range(k):
                    self._face((a[j], a[(j + 1) % k], b[(j + 1) % k], b[j]), mats[i])
            elif len(b) == 1:
                k = len(a)
                for j in range(k):
                    self._face((a[j], a[(j + 1) % k], b[0]), mats[i])
            else:
                k = len(b)
                for j in range(k):
                    self._face((a[0], b[(j + 1) % k], b[j]), mats[i])
        if len(vr[0]) > 2:
            self._face(vr[0][::-1], mats[0])
        if len(vr[-1]) > 2:
            self._face(vr[-1], mats[-1])

    def lathe(self, profile, n, mats, M=None, start=0.0):
        """Solid of revolution about local Z. profile = [(radius, z), ...]; radius 0 makes an apex.
        With n == 4 the radius is the half side of a square, so lathe(n=4) is a tapered box."""
        M = M if M is not None else Matrix.Identity(4)
        k = 1.0
        if n == 4:
            start, k = start + pi / 4, sqrt(2)
        rings = []
        for r, z in profile:
            if r <= 1e-6:
                rings.append([M @ V((0, 0, z))])
            else:
                rings.append([M @ V((k * r * cos(start + 2 * pi * j / n), k * r * sin(start + 2 * pi * j / n), z)) for j in range(n)])
        self.loft(rings, mats)

    def box(self, c, size, mat_, rot=(0, 0, 0), taper=1.0):
        self.lathe([(.5, -.5), (.5 * taper, .5)], 4, mat_, X(c, rot, size))

    def limb(self, a, b, r0, r1, mat_, n=4, wide=(1, 1)):
        """Tapered prism from point a to point b (arms, legs, shafts, blades). r1 = 0 gives a point."""
        a, b = V(a), V(b)
        d = b - a
        z = d.normalized()
        ref = V((0, -1, 0)) if abs(z.y) < .95 else V((1, 0, 0))
        x = z.cross(ref).normalized()
        y = z.cross(x)
        R = Matrix((x, y, z)).transposed().to_4x4()
        M = Matrix.Translation(a) @ R @ Matrix.Diagonal((wide[0], wide[1], 1, 1))
        self.lathe([(r0, 0), (r1, d.length)], n, mat_, M)

    def blob(self, c, r, mat_, n=6, rot=(0, 0, 0), flat=.5):
        """Low-poly ellipsoid (4n triangles). r is a radius or (rx, ry, rz)."""
        r = r if isinstance(r, (tuple, list)) else (r, r, r)
        self.lathe([(0, -1), (.9, -flat), (.9, flat), (0, 1)], n, mat_, X(c, rot, r))

    def plate(self, pts, t, mats, M=None):
        """Flat extruded polygon in the local XZ plane (u, v), thickness t along Y. mats = name or (front, edge, back)."""
        M = M if M is not None else Matrix.Identity(4)
        fm, em, bm_ = mats if isinstance(mats, (tuple, list)) else (mats,) * 3
        f = [self._vert(M @ V((u, -t / 2, v))) for u, v in pts]
        g = [self._vert(M @ V((u, t / 2, v))) for u, v in pts]
        k = len(pts)
        self._face(f, fm)
        self._face(g[::-1], bm_)
        for i in range(k):
            self._face((f[i], f[(i + 1) % k], g[(i + 1) % k], g[i]), em)

    def finish(self):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        _outward(bm)
        if self.scale != 1.0:
            bmesh.ops.scale(bm, vec=(self.scale,) * 3, verts=bm.verts[:], space=Matrix.Identity(4))
        zmin = min(v.co.z for v in bm.verts)
        bmesh.ops.translate(bm, vec=(0, 0, -zmin), verts=bm.verts[:])
        for v in bm.verts:  # the pivots follow the same scale and lift
            v[self.pl[1]] *= self.scale
            v[self.pl[2]] = v[self.pl[2]] * self.scale - zmin
            for i, (k, lift) in enumerate(zip(self.gl, (0, 0, zmin, 0, 0))):
                if v[self.gl[2]] or i > 2:
                    v[k] = v[k] * self.scale - lift
            if v[self.pl[3]] > 0:
                v[self.pl[3]] = (v[self.pl[3]] - 1.0) * self.scale - zmin + 1.0
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        me.shade_flat()
        for s in self.slots:
            me.materials.append(mat(s))
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


# ---------------------------------------------------------------- shared sub-builders: the human body
L, R = 1, -1


def held(fn):
    """A weapon or shield helper (its first argument after m is the grip or centre): what it builds takes the part of the
    arm holding it, see Model.hold."""
    @functools.wraps(fn)
    def wrapped(m, grip, *a, **k):
        with m.hold(grip):
            return fn(m, grip, *a, **k)
    return wrapped


RZ = Matrix.Rotation(pi / 2, 4, "Z")  # turns a plate so its u axis runs along Y


def legs(m, trousers=("cloth_dark", "cloth_dark"), boots=("leather", "leather"), shin=None, stance=.16,
         fy=(-.12, .10), r=.075, boot_h=.30, bone=.46, still=False):
    """Both legs in a battle stance. Per-leg materials are (left, right) pairs so the two legs can differ.
    bone: length of thigh and shin, shorter = straighter knees (under a long robe)."""
    for i, sx in enumerate((L, R)):
        hip = V((sx * .10, 0, .92))
        ank = V((sx * stance, fy[i], .11))
        knee, _ = ik(hip, ank, bone, bone, (0, -1, 0))
        top = ank + V((0, 0, boot_h))
        with m.part(BODY if still else LEG_L if sx == L else LEG_R, hip):
            m.limb(hip, knee, r * 1.15, r * .85, trousers[i])
            m.limb(knee, top, r * .85, r * .72, (shin or trousers)[i])
            m.limb(top, ank, r * .95, r * .88, boots[i])
            m.limb(top - V((0, 0, .035)), top + V((0, 0, .02)), r * 1.12, r * 1.12, boots[i])  # boot cuff
            m.blob(knee + V((0, -r * .55, 0)), (r * .72, r * .45, r * .85), (shin or boots)[i], n=4)  # knee patch or cop
            m.lathe([(.5, 0), (.5, .08), (.45, .13)], 4, ["mud", boots[i]], X((sx * stance, ank.y - .07, 0), (0, 0, -sx * .18), (.12, .30, 1)))


def torso(m, mats, bulk=1.0, d=.125):
    """Pelvis, waist, chest, shoulders: three segments, so mats is a list of three materials."""
    w = .20 * bulk
    zs = [(.90, .85 * w, .90 * d), (1.06, .80 * w, .82 * d), (1.30, 1.0 * w, d), (1.47, 1.07 * w, .92 * d)]
    m.loft([ring(0, 0, z, rx, ry, 6) for z, rx, ry in zs], mats)


def padded_torso(m, mat_="padded", seam="cloth_dark", bulk=1.0, d=.125):
    """Quilted jack: the torso in three padded bands with dark stitched seams between them."""
    w = .20 * bulk
    zs = [(.90, .87, .92), (1.06, .82, .86), (1.09, .80, .82), (1.27, .99, .98), (1.30, 1.0, 1.0), (1.47, 1.08, .94)]
    m.loft([ring(0, 0, z, rx * w, ry * d, 6) for z, rx, ry in zs], [mat_, seam, mat_, seam, mat_])


@held
def hatchet(m, hand, lean=.15):
    """Short wood-axe held upright in the fist, the rusty head pointing forward (-Y)."""
    g = V(hand)
    top = g + V((0, -lean * .5, .48))
    m.limb(g - V((0, -lean * .12, .12)), top, .019, .016, "wood", n=4)
    m.plate([(.0, .05), (-.07, .04), (-.15, .10), (-.17, -.01), (-.13, -.09), (-.06, -.03), (.0, -.03)], .025, "rust",
            X(top - V((0, 0, .06))) @ RZ)


@held
def war_axe(m, hand, s=1.0, lean=.10, iron="char"):
    """A bearded war axe held upright in the fist: a long haft with a butt cap, a wedge-shaped iron head round it, the ground
    edge towards the foe (-Y) and a short spike behind. s is the size, 1 for a man's one-handed axe."""
    g = V(hand)
    d = V((0, -lean, 1)).normalized()
    top = g + d * .60 * s
    m.limb(g - d * .20 * s, top, .020 * s, .017 * s, "wood", n=6)
    m.limb(g - d * .22 * s, g - d * .18 * s, .026 * s, .024 * s, "rust", n=6)  # butt cap
    m.limb(g - d * .06, g + d * .06, .024 * s, .024 * s, "leather", n=6)  # the grip
    M = X(top - d * .11 * s, (math.atan(lean), 0, 0)) @ RZ
    k = lambda pts: [(u * s, v * s) for u, v in pts]
    m.plate(k([(.045, .06), (-.045, .06), (-.045, -.06), (.045, -.06)]), .062 * s, iron, M)  # the socket round the haft
    m.plate(k([(-.03, .05), (-.15, .11), (-.15, -.17), (-.10, -.12), (-.03, -.05)]), .034 * s, iron, M)  # the cheek, drawn down into a beard
    m.plate(k([(-.14, .115), (-.20, .15), (-.235, .06), (-.24, -.06), (-.205, -.21), (-.14, -.18)]), .016 * s, "steel", M)  # the bright edge
    m.limb(M @ V((.03 * s, 0, 0)), M @ V((.15 * s, 0, .01 * s)), .026 * s, 0, iron, n=4)  # the spike behind


@held
def cult_shield(m, c, w=.27, h=.44, yaw=0.0):
    """A tall iron-bound plank shield, scorched along the foot, a burning sun of the Cult nailed on the band's cloth."""
    M = X(c, (0, 0, yaw))
    m.plate([(-w, h * .8), (0, h), (w, h * .8), (w, -h * .55), (0, -h), (-w, -h * .55)], .045, ("team", "wood", "char"), M)
    for sx in (L, R):
        m.plate([(sx * (w + .004), h * .8), (sx * (w - .045), h * .8), (sx * (w - .045), -h * .55), (sx * (w + .004), -h * .55)][::sx], .06, "char", M)
    m.plate([(-w, .035), (w, .035), (w, -.035), (-w, -.035)], .058, "char", M)
    m.plate([(-w * .96, -h * .56), (0, -h * .98), (w * .96, -h * .56), (w * .5, -h * .42), (.02, -h * .60), (-w * .45, -h * .38)][::1], .052, "char", M)
    m.blob(M @ V((0, -.045, 0)), .085, "ember", n=8, flat=.35)
    for a in range(8):
        t = a * pi / 4 + pi / 8
        m.limb(M @ V((.09 * cos(t), -.04, .09 * sin(t))), M @ V((.17 * cos(t), -.034, .17 * sin(t))), .020, 0, "ember", n=3)


def belt(m, mat_="leather", z=.99, w=.34, d=.23):
    m.belt = (w, d, z)  # side_arm hangs from it
    m.box((0, 0, z), (w, d, .07), mat_)
    f = d / 2 + .016  # its face: never in the plane of a tabard's front (.1525), there the two flicker
    f = .160 if abs(f - .1525) < .006 else f
    m.box((.02, -f + .01, z), (.065, .02, .075), "steel")  # buckle
    m.box((-w * .36, -d / 2 - .02, z - .045), (.085, .055, .10), mat_, taper=.8)  # pouch


def skirt(m, mat_, zt, zb, rx, ry, cy=0.0, n=8, flare=1.25, band=.14, mud="mud",
          jit=(0, .09, .03, .12, .05, .10, .02, .07)):
    """Hanging cloth with a ragged hem of unequal drops and a mud band at the bottom."""
    bot = [p + V((0, 0, jit[i % len(jit)])) for i, p in enumerate(ring(0, cy, zb, rx * flare, ry * flare, n))]
    mid = ring(0, cy, zb + band, rx * flare * .96, ry * flare * .96, n)
    top = ring(0, cy, zt, rx, ry, n)
    m.loft([bot, mid, top], [mud or mat_, mat_])


def flying_cloak(m, path, widths, mat_="team", sag=.08, thick=.03, jit=(0, .10, .02, .13, .05)):
    """One sheet of cloth blown back from the shoulders: path = (y, z) from the collar to the hem, widths = half its width there. It
    curves round the back, its folds deepen towards a ragged hem."""
    rings = []
    for i, ((y, z), w) in enumerate(zip(path, widths)):
        a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        t = V((0, b[0] - a[0], b[1] - a[1])).normalized()
        out = V((0, -t.z, t.y))
        f = i / (len(path) - 1)
        mid = [V((w * u, y, z)) - out * (sag * u * u) + out * (.035 * f * (-1) ** k) + t * (jit[k] if f == 1 else 0) for k, u in enumerate((1, .5, 0, -.5, -1))]
        rings.append(mid + [p - out * thick for p in reversed(mid)])
    m.loft(rings[::-1], mat_)


def tabard(m, mat_, zt=1.47, zb=.52, w=.155, y=.14, flip=1.0):
    """Front and back panels hanging over the torso, hems cut in strips of different lengths."""
    for s, jit in ((-1, (0, .10, .03, .13, .06, .09, .02)), (1, (.07, .0, .12, .04, .10, .01, .08))):
        xs = [-w, -w * .66, -w * .33, 0, w * .33, w * .66, w]
        pts = [(-w, zt), (w, zt)] + [(x, zb + jit[i] * flip) for i, x in reversed(list(enumerate(xs)))]
        m.plate(pts, .025, mat_, X((0, s * y, 0)))


def arm(m, sx, hand, sleeve, forearm, glove="leather", hint=(0, .4, -1), r=.052, l=(.30, .28), shoulder_z=1.40, sw=.25, elbow=False, free=False, still=False):
    """An arm to `hand`; elbow: a clip can put its hand anywhere (GameData.ANIM `reach`), else it swings stiff from the shoulder; free: it belongs to the trunk and follows
    the weapon (see wield). Returns the hand."""
    sh = V((sx * sw, 0, shoulder_z))
    el, hand = ik(sh, hand, l[0], l[1], hint if free else (sx * .3, hint[1], hint[2]))
    pid = BODY if free or still else ARM_L if sx == L else ARM_R
    upper, fore = (UPPER_LEFT, FORE_LEFT) if free and sx == L else (UPPER, FORE)
    with m.part(pid, sh):
        m.shoulder = sh.x + m.off.x if elbow else 0.0
        with m.swing(el if elbow else None), m.loose(upper if elbow else 0):
            m.limb(sh, el, r * 1.2, r, sleeve)
        with m.swing(el if elbow else None), m.loose(fore if elbow else 0):
            m.limb(el, hand, r, r * .8, forearm)
            d = (hand - el).normalized()
            m.limb(hand - d * .085, hand - d * .035, r * 1.05, r * 1.15, glove)  # cuff
            m.box(hand, (.078, .09, .085), glove, taper=.82)
            m.limb(hand + V((-sx * .035, -.02, -.01)), hand + V((-sx * .05, -.055, .045)), .02, .015, glove, n=3)  # thumb
    m.shoulder = 0.0
    m.hands.append((V(hand) + m.off, pid, V(sh) + m.off))
    return hand


# How a weapon that leads its arms is held at rest, the same numbers as GameData.ARMS: the right fist, where the shaft points (degrees above
# level, degrees to the left), the left hand's place on the shaft ahead of the fist (None: that arm is the builder's), elbows, arm lengths.
HOLDS = {
    "spear": ((-.29, -.06, 1.04), 38, 3, None, (-.3, 1, -.4), None, (.30, .28)),
    "pole": ((-.20, -.08, 1.03), 42, 20, .42, (-.6, .6, -.6), (.6, 0, -.8), (.30, .28)),
    "great": ((-.08, -.30, 1.14), 68, -8, -.17, (-.6, .3, -.8), (.6, .3, -.8), (.31, .29)),
    "crossbow": ((-.12, -.16, 1.32), 0, 0, .26, (-.8, 0, -.6), (.4, 0, -1), (.30, .28)),
    "flail": ((-.34, -.20, 1.12), 50, -15, None, (-.6, .6, -.4), None, (.30, .28)),
}


@contextmanager
def wield(m, hold, right, left=None, r=.052):
    """A weapon in one or both hands that leads them: whatever a clip does, the fists stay on it (UnitRenderer.wield). Builds the arms;
    right and left are (sleeve, forearm, glove). `with wield(m, "pole", ...) as (fist, d, edge):` build the weapon through fist
    along d, its edge towards `edge` (forward and down: the side a chop lands on)."""
    fist, up, side, apart, elbow_r, elbow_l, l = HOLDS[hold]
    fist, e, a = V(fist), rad(up), rad(side)
    d = V((sin(a) * cos(e), -cos(a) * cos(e), sin(e)))
    arm(m, R, fist, *right, hint=elbow_r, r=r, l=l, elbow=True, free=True)
    if left:
        arm(m, L, fist + d * apart, *left, hint=elbow_l, r=r, l=l, elbow=True, free=True)
    with m.part(BODY, fist), m.swing(fist), m.loose(POLE):
        yield fist, d, V((sin(a) * sin(e), -cos(a) * sin(e), -cos(e)))


def spare(m, hand, length, r=.010, head=.024):
    """The arrow or bolt the hand at `hand` fetches (GameData.ANIM `spare`), pointing ahead; no clip, no arrow."""
    h, d = V(hand), V((0, -1, 0))
    with m.part(BODY, h), m.swing(h), m.loose(SPARE):
        m.limb(h - d * .03, h + d * (length - .10), r, r, "wood", n=3)
        m.limb(h + d * (length - .10), h + d * length, head, 0, "steel", n=4, wide=(1, .4))
        m.limb(h, h + d * .13, r * 3.2, r * 1.8, "bone", n=4, wide=(.45, 1))


def face(m, z, mat_, s=1.0, y=0.0):
    """Eyes, brow, nose and jaw on the front of a head at height z; bone gets hollow sockets and teeth instead."""
    f = -.095 * s + y
    dark = "rot" if mat_ == "flesh_dead" else "hair"
    for sx in (L, R):
        m.box((sx * .036 * s, f, z + .012 * s), ((.034 if mat_ == "bone" else .024) * s, .03, (.034 if mat_ == "bone" else .016) * s), "hair")
    m.box((0, f - .004, z + .037 * s), (.115 * s, .035, .016 * s), mat_ if mat_ == "bone" else dark)  # brow
    if mat_ == "bone":
        m.box((0, f + .004, z - .025 * s), (.018 * s, .03, .026 * s), "hair")
        m.box((0, f + .012, z - .07 * s), (.075 * s, .04, .045 * s), "bone", taper=1.2)
        m.box((0, f + .008, z - .06 * s), (.06 * s, .04, .010 * s), "hair")
        return
    m.limb((0, f + .012 * s, z + .03 * s), (0, f - .028 * s, z - .025 * s), .010 * s, .018 * s, mat_, n=3)  # nose
    m.box((0, f + .016, z - .072 * s), (.08 * s, .05, .05 * s), mat_, taper=1.25)  # jaw
    m.box((0, f - .008 * s, z - .044 * s), (.045 * s, .03, .009 * s), dark)  # mouth


def head(m, z=1.61, mat_="skin", s=1.0):
    m.blob((0, -.01, z), (.088 * s, .10 * s, .11 * s), mat_)
    m.limb((0, -.03 * s, z - .05 * s), (0, -.03 * s, z - .25 * s), .055 * s, .068 * s, mat_, n=6)  # the neck: a low collar left the head in the air
    m.face_mat = mat_
    face(m, z, mat_, s)
    if VARIANT and mat_ == "skin":  # human heads only
        m.varied = True
        if VARIANT == 1:  # dark full beard
            m.blob((0, -.05, z - .075), (.075 * s, .07 * s, .075 * s), "hair", n=5)
        else:  # headband and grey stubble
            m.lathe([(.093 * s, -.015), (.093 * s, .02)], 6, "padded", X((0, -.01, z + .045)))
            m.blob((0, -.06, z - .06), (.06 * s, .05 * s, .05 * s), "grey", n=5)


def kettle(m, z=1.66, s=1.0, mat_="steel", dome="steel"):
    """Wide-brimmed kettle helmet; the brim makes a clear ring from above."""
    m.lathe([(.30 * s, 0), (.17 * s, .05)], 8, mat_, X((0, -.01, z - .02)))
    m.lathe([(.165 * s, .03), (.162 * s, .10), (.12 * s, .17), (0, .21)], 8, dome, X((0, -.01, z - .02), (0, 0, 0), (1, 1, s)))
    if VARIANT:
        m.varied = True
        if VARIANT == 1:  # nasal bar
            m.limb((0, -.115, z + .02), (0, -.125, z - .10), .014, .011, mat_, n=4)
        else:  # ridge crest of rust-red cloth front to back
            top = (0, -.01, z - .02 + .225 * s)  # it follows the dome, a straight bar showed only its two ends
            m.limb((0, -.13 * s, z - .02 + .16 * s), top, .022, .03, "rust", n=4, wide=(.4, 1))
            m.limb(top, (0, .12 * s, z - .02 + .16 * s), .03, .016, "rust", n=4, wide=(.4, 1))


def cap(m, z=1.66, mat_="cloth_dark", s=1.0):
    m.lathe([(.12 * s, -.02), (.125 * s, .03), (.085 * s, .085), (0, .10)], 6, mat_, X((0, -.01, z - .04)))
    if VARIANT:
        m.varied = True
        if VARIANT == 1:  # broad felt brim
            m.lathe([(.22 * s, 0), (.14 * s, .02)], 8, "cloth_dark", X((0, -.01, z - .035)))
        else:  # a grey feather
            m.limb((.09 * s, -.02, z + .02), (.15 * s, .10, z + .12), .02, 0, "grey", n=4, wide=(.3, 1))


def hood(m, mat_="cloth_dark", z=1.61, peak=-1, veiled=False):
    """Pulled-up hood with a drooping point at the back; veiled = no face in the opening, a veil hangs over it."""
    m.lathe([(.125, -.10), (.13, .0), (.105, .09), (0, .15)], 6, mat_, X((0, -.01, z)))
    if not veiled:
        # the opening: a dark oval on the front with the face in its shade
        m.plate([(-.062, .035), (-.03, .075), (.03, .075), (.062, .035), (.055, -.06), (0, -.095), (-.055, -.06)], .02, "hair", X((0, -.122, z)))
        skin = getattr(m, "face_mat", "skin")
        m.blob((0, -.105, z - .012), (.05, .045, .062), skin, n=5)
        face(m, z - .008, skin, .72, y=-.075)
    m.limb((0, .10, z + .06), (0, .22 * -peak, z - .12), .07, 0, mat_, n=4)
    if VARIANT:
        m.varied = True
        if VARIANT == 1:  # a cowl over the shoulders
            m.blob((0, .0, z - .20), (.23, .15, .08), mat_, n=6)
        else:  # a scarf wound round the neck, one end down the chest (a bar across the throat read as a bow tie)
            m.lathe([(.11, -.145), (.142, -.11), (.118, -.075)], 6, "padded", X((0, -.012, z)))
            m.limb((.04, -.135, z - .11), (.085, -.205, z - .34), .036, .026, "padded", n=4, wide=(1, .35))


@held
def shield_heater(m, c, face="team", rim="steel", w=.20, h=.32, yaw=-.20, notch=True, patch=True):
    """Heater shield; w, h are the half width and half height. Face material shows front, wood behind."""
    pts = [(-w, h), (w, h), (w, h * .15), (w * .55, -h * .55), (0, -h), (-w * .55, -h * .55), (-w, h * .15)]
    if notch:  # chunk bitten out of the top rim
        pts = [(-w, h), (-w * .25, h), (-w * .10, h - .06), (w * .12, h - .02), (w * .22, h)] + pts[1:]
    M = X(c, (0, 0, yaw))
    m.plate(pts, .045, (face, "wood", "wood"), M)
    if patch:
        m.plate([(-w * .8, h * .1), (-w * .1, h * .1), (-w * .1, -h * .35), (-w * .8, -h * .2)], .06, ("cloth", "cloth", "cloth"), M @ X((0, -.01, 0)))
    m.blob(M @ V((0, -.05, h * .15)), .06, "steel", n=5, flat=.35)
    for u, v in ((-w * .82, h * .72), (w * .82, h * .72), (-w * .82, h * .2), (w * .82, h * .2), (0, -h * .82)):
        m.blob(M @ V((u, -.028, v)), .018, "steel", n=4)  # rivets
    m.plate([(w * .15, -h * .05), (w * .22, -h * .05), (w * .62, -h * .32), (w * .55, -h * .34)], .052, "wood", M)  # a blade's scar
    m.plate([(-w - .004, h + .004), (w + .004, h + .004), (w + .004, h - .035), (-w - .004, h - .035)], .06, rim, M)  # proud of the board: in one plane they flicker


@held
def shield_round(m, c, r=.20, face="team", yaw=0.0, boss="rust"):
    M = X(c, (0, 0, yaw)) @ Matrix.Rotation(-pi / 2, 4, "X")  # disc axis along Y
    m.lathe([(r, 0), (r, .025), (r * .95, .06)], 8, [face, "wood"], M)
    m.blob(X(c, (0, 0, yaw)) @ V((0, -.04, 0)), .06, boss, n=6, flat=.3)


@held
def polearm(m, hand, d, back=.9, front=1.7, head="spear", r=.022, edge=(1, 0, 0)):
    """Shaft through the hand along direction d, with a head. Returns the tip."""
    d = V(d).normalized()
    a, b = V(hand) - d * back, V(hand) + d * front
    m.limb(a, b, r, r * .85, "wood", n=6)
    if head == "spear":
        m.limb(b - d * .04, b + d * .10, r * 1.7, r * 1.7, "steel")
        m.limb(b + d * .10, b + d * .40, .05, 0, "steel", wide=(1, .3))
        if VARIANT:
            m.varied = True
            if VARIANT == 1:  # a broader blade
                m.limb(b + d * .10, b + d * .36, .075, 0, "steel", wide=(1, .3))
            else:  # a pennon under the head
                m.plate([(0, 0), (.20, -.03), (.02, -.11)], .01, "team", Matrix.Translation(b - d * .06))
        return b + d * .40
    if head == "billhook":
        side = d.cross(V((1, 0, 0))).normalized()
        m.limb(b, b + d * .12, r * 1.5, r * 1.5, "rust")
        m.limb(b + d * .10, b + d * .36, .04, 0, "steel", wide=(1, .3))
        m.limb(b + d * .12 + V((.06, 0, 0)), b + d * .26 + V((.09, 0, .0)) + d * .0, .035, .02, "rust", wide=(1.2, .5))
        m.limb(b + d * .26 + V((.09, 0, 0)), b + d * .22 + V((.02, 0, 0)) - d * .0 + V((.0, 0, -.0)), .02, 0, "steel")
        return b + d * .36
    if head == "halberd":  # spike, axe blade towards edge, beak on the other side
        x = V(edge)
        M = Matrix.Translation(b) @ Matrix((x, d.cross(x).normalized(), d)).transposed().to_4x4()
        m.limb(b - d * .04, b + d * .08, r * 1.7, r * 1.7, "steel")
        m.limb(b + d * .08, b + d * .40, .035, 0, "steel", wide=(1, .3))
        m.plate([(0, .06), (.05, .09), (.20, .07), (.24, -.05), (.21, -.18), (.05, -.13), (0, -.10)], .022, "steel", M)
        m.plate([(0, .0), (-.05, .03), (-.15, -.01), (-.05, -.06)], .02, "rust", M)
        return b + d * .40
    return b


AIM_YAW, AIM_LOW = rad(35), rad(40)


def aimed(x, f, u, depth=0.0, z=1.40):
    """The model point of an archer's aim: x to his left, f in front, u above the shoulders. He aims side on, his trunk turned by
    AIM_YAW, and stands at ease with the bow lowered by AIM_LOW: the shooting clips turn and lift him by just that."""
    x, f = x * cos(AIM_YAW) + f * sin(AIM_YAW), f * cos(AIM_YAW) - x * sin(AIM_YAW)
    return V((x, depth - f * cos(AIM_LOW) - u * sin(AIM_LOW), z + u * cos(AIM_LOW) - f * sin(AIM_LOW)))


@held
def bow(m, grip, h=1.2, bulge=.18, mat_="wood", d=(0, -1, 0), up=(0, 0, 1), arrow=False):
    """Bow held at grip, shooting along d, its limbs bent that way; the string's middle is a part of its own (Model.cord), as is
    the arrow on it. Returns the string's middle."""
    g, d, up = V(grip), V(d), V(up)
    b = .117  # string to grip, the same for every bow: one set of clips draws them all
    nock = g - d * b + up * .05
    m.limb(g - up * .08, g + up * .08, .028, .028, "leather")
    for s in (1, -1):
        mt, tip = g + up * s * h / 4 - d * bulge * .1, g + up * s * h / 2 - d * b
        m.limb(g + up * s * .08, mt, .022, .018, mat_)
        m.limb(mt, tip, .018, .010, mat_)
        m.cord(tip, nock, .009, "bone")
    if arrow:
        with m.loose(LOAD):
            m.limb(nock, nock + d * .74, .010, .010, "wood", n=3)
            m.limb(nock + d * .74, nock + d * .84, .024, 0, "steel", n=4, wide=(1, .4))
            m.limb(nock + d * .03, nock + d * .17, .032, .018, "bone", n=4, wide=(.45, 1))
    return nock


def archer_arms(m, left, right, h, bulge, mat_="wood", r=.048):
    """A shooter's arms with the bow at ease, an arrow on the string and the hand at it. left and right are (sleeve, forearm, glove)."""
    d, up = aimed(0, 1, 0) - aimed(0, 0, 0), aimed(0, 0, 1) - aimed(0, 0, 0)
    g = arm(m, L, aimed(-.10, .56, .10), *left, r=r, hint=(.5, .2, -1))
    a = bow(m, g, h=h, bulge=bulge, mat_=mat_, d=d, up=up, arrow=True)
    h = arm(m, R, a - d * .02, *right, r=r, hint=(-1, .3, 0), l=(.32, .30), elbow=True)
    spare(m, h, .84)


def quiver(m, a, b, r=.055, arrows=3, mat_="leather"):
    a, b = V(a), V(b)
    m.limb(a, b, r * .8, r, mat_, n=6)
    d = (b - a).normalized()
    m.limb(b - d * .05, b + d * .012, r * 1.14, r * 1.14, "cloth_dark" if mat_ == "leather" else "leather", n=6)  # rim
    if a.y > .1 and b.z > 1.3:  # worn on the back: the strap runs over the shoulder and across the chest
        m.limb((-.17 if b.x < 0 else .17, -.02, 1.50), (.14 if b.x < 0 else -.14, -.165, 1.04), .028, .028, mat_, n=4, wide=(1, .4))
    for i in range(arrows):
        s = V(((i - 1) * .025, (i % 2) * .02, 0))
        m.limb(b + s - d * .02, b + s + d * .24, .008, .008, "wood", n=3)
        for w in ((.034, .010), (.010, .034)):  # the feathers stand on top, narrow towards the head down in the quiver (.010: clear of the shaft's faces)
            m.limb(b + s + d * .08, b + s + d * .21, .25, 1, "bone", n=4, wide=w)


@held
def sword(m, grip, d, blade=.75, mat_="steel"):
    """Short sword with the grip at the pommel end; d points along the blade."""
    g, d = V(grip), V(d).normalized()
    m.limb(g, g + d * .10, .02, .02, "leather", n=4)
    m.limb(g + d * .10 - V((.07, 0, 0)), g + d * .10 + V((.07, 0, 0)), .016, .016, "steel", n=4)
    if VARIANT:
        m.varied = True
        blade *= 1.15 if VARIANT == 1 else .85  # a longer or a shorter, rustier blade
        mat_ = mat_ if VARIANT == 1 else "rust"
    m.limb(g + d * .11, g + d * (.11 + blade), 1, .75, mat_, wide=(.032, .010))
    m.limb(g + d * (.11 + blade), g + d * (.11 + blade + .12), .75, 0, mat_, wide=(.032, .010))


def great_blade(m, b, d, edge, length, tip, w, mat_):
    """A two-handed sword's blade from b along d, one edge towards `edge`."""
    M = Matrix.Translation(b) @ Matrix((edge, d.cross(edge).normalized(), d)).transposed().to_4x4()
    m.plate([(-w, 0), (w, 0), (w * .8, length), (0, length + tip), (-w * .8, length)], .016, mat_, M)


def side_arm(m, weapon, sleeve, forearm, glove, r=.05, right=(-.27, -.32, 1.20), left=(.24, -.34, 1.12), hip=True, sw=.25):
    """A shooter's own short weapon: in a loop on his belt (belt() first) while he shoots, in his fist when a foe reaches him (Model.gear), with his
    arms on guard. weapon(m, grip, drawn) builds it."""
    if hip:
        w, d, z = m.belt
        with m.gear("far"):
            m.box((w / 2 + .012, -.05, z), (.055, .075, .10), "leather")  # the loop
            weapon(m, V((w / 2 + .03, -.05, z)), False)
    with m.gear("near"):
        arm(m, L, left, sleeve, forearm, glove, r=r, sw=sw)
        weapon(m, arm(m, R, right, sleeve, forearm, glove, r=r, sw=sw), True)


def short_sword(mat_="steel", blade=.55):
    def build(m, g, drawn):
        if drawn:
            return sword(m, g, V((0, -.5, .87)), blade=blade, mat_=mat_)
        d = V((.05, .42, -.90)).normalized()  # sheathed: the guard just over the belt, the scabbard slants back past the thigh
        g = g - d * .15
        sword(m, g, d, blade=blade * .8, mat_=mat_)
        m.limb(g + d * .115, g + d * (.26 + blade * .8), 1, .7, "leather", n=6, wide=(.042, .022))  # wide the way the blade is
    return build


def short_axe(m, g, drawn):
    hatchet(m, g if drawn else g + V((0, .03, .08 - .48)))  # hung by its head: that rests on the belt loop, the haft hangs down


# ---------------------------------------------------------------- shared sub-builders: horse and rider seat
BARREL = [  # y, centre z, half width, half height; negative y is the chest (the horse faces -Y)
    (-.72, 1.20, .18, .26), (-.40, 1.15, .27, .33), (0.0, 1.13, .27, .32), (.55, 1.16, .27, .31), (.98, 1.19, .22, .27)]
# hoof tops: front L/R, hind L/R. Every horse, centaur and hound is modelled standing: a clip adds its swing to the pose, so one modelled
# in mid-gallop never stands and walks with two legs always stretched out
STAND = [(.17, -.50, .12), (-.17, -.50, .12), (.17, .88, .12), (-.17, .82, .12)]
HOUND_STAND = [(.11, -.42, .06), (-.11, -.42, .06), (.11, .70, .06), (-.11, .66, .06)]

HOUND_BODY = [(-.50, .72, .10, .17), (-.30, .72, .16, .25), (.05, .68, .14, .19), (.30, .68, .13, .16), (.55, .70, .14, .21), (.70, .68, .09, .15)]
HOUND_SPINE = (-.38, -.24, -.10, .04, .18, .32, .46)  # y of the spikes along a hound's back


def hound_back(y):
    """Height of a hound's back at y: its war-coat (over HOUND_BODY[1:5]), before it the bare body; a spike roots .025 below."""
    coat = HOUND_BODY[1][0] <= y <= HOUND_BODY[4][0]
    tops = [(yy, zc + .03 + rz * .95 if coat else zc + rz * .866) for yy, zc, rx, rz in HOUND_BODY]
    for (y0, z0), (y1, z1) in zip(tops, tops[1:]):
        if y0 <= y <= y1:
            return z0 + (z1 - z0) * (y - y0) / (y1 - y0)
    return tops[-1][1]


def barrel_at(y):
    for (y0, *a), (y1, *b) in zip(BARREL, BARREL[1:]):
        if y0 <= y <= y1:
            t = (y - y0) / (y1 - y0)
            return [p + (q - p) * t for p, q in zip(a, b)]
    return list(BARREL[-1][1:] if y > 0 else BARREL[0][1:])


NECK_BASE = (0, -.62, 1.36)


def neck(m):
    """What a horse wears on its head and neck is built inside this: it nods with them (left on the body it floats off)."""
    return m.part(MOUNT_NECK, NECK_BASE)


def horse(m, hide="hide", mane="cloth_dark", poll=(-1.05, 1.88), muzzle=(-1.40, 1.45), barrel_mats=None):
    """Horse body facing -Y, hooves at z = 0."""
    m.loft([ring_xz(y, zc, rx, rz, 6) for y, zc, rx, rz in BARREL], barrel_mats or [hide] * 4)
    nb, nk = V(NECK_BASE), V((0, poll[0] + .05, poll[1] - .08))
    with neck(m):  # neck, head, ears and mane nod together round the base of the neck
        m.limb(nb, nk, .17, .105, hide, n=6, wide=(.78, 1.15))
        hd, mz = V((0, poll[0], poll[1])), V((0, muzzle[0], muzzle[1]))
        m.limb(hd + V((0, .04, .03)), mz, .105, .06, hide, n=4)
        dm = (mz - hd).normalized()
        m.limb(mz - dm * .10, mz + dm * .04, .074, .066, "cloth_dark", n=4)  # muzzle
        for sx in (L, R):
            m.limb(hd + V((sx * .07, .05, .02)), hd + V((sx * .09, .08, .20)), .035, 0, hide, n=3)  # ears
        # ragged mane along the top of the neck
        dn = V((nk.y - nb.y, nk.z - nb.z, 0))
        ln = dn.length
        dn /= ln
        up = V((-dn.y * -1, dn.x * -1, 0))  # perpendicular, pointing up and back
        if up.y < 0:
            up = -up
        def pt(t, h):
            return ((nb.y + dn.x * ln * t + up.x * h), (nb.z + dn.y * ln * t + up.y * h))
        poly = [pt(0, .0), pt(.0, .16), pt(.2, .30), pt(.32, .15), pt(.5, .32), pt(.66, .14), pt(.85, .27), pt(.97, .12), pt(.97, .0)]
        m.plate(poly, .06, mane, RZ)
    # legs: front legs bend forward at the knee, hind legs bend backward at the hock
    for i, (fx, fy, fz) in enumerate(STAND):
        front = i < 2
        hip = V((fx * 1.15, -.45 if front else .78, 1.02 if front else 1.10))
        foot = V((fx, fy, fz))
        kn, foot = ik(hip, foot, .47, .47, (0, -1 if front else 1, 0))
        with m.part(MOUNT_FL + i, hip):
            m.limb(hip, kn, .105 if front else .12, .065, hide)
            m.limb(kn, foot, .062, .046, hide)
            m.limb(foot, foot - V((0, 0, .11)), .05, .06, "mud")
    # tail
    m.limb((0, .96, 1.36), (0, 1.10, .90), .05, .09, mane, n=4)
    m.limb((0, 1.10, .90), (.02, 1.16, .45), .09, 0, mane, n=4)
    return 1.47


def barrel_cloth(m, mat_, y0, y1, k=1.12, n=8, drops=(.05, .22, .08, .27, .12, .20), mud="mud", steps=4):
    """Cloth wrapped round the horse's barrel (saddle cloth or barding) with a ragged hem and a mud band."""
    rings = []
    for i in range(steps):
        y = y0 + (y1 - y0) * i / (steps - 1)
        if i in (0, steps - 1):  # its ends lie over the horse's own end faces, not in them
            y += .012 if (i == 0) == (y0 > y1) else -.012
        zc, rx, rz = barrel_at(y)
        pts = ring_xz(y, zc, rx, rz, n, k)
        d = drops[i % len(drops)]
        pts = [p - V((0, 0, d * (1 if p.z < zc - .2 * rz else 0))) for p in pts]
        rings.append(pts)
    m.loft(rings, [mat_] * (steps - 1))


def seat(m, z0=.66, sx_leg=.34, foot_y=-.08, trousers="cloth_dark", boots="leather", r=.075):
    """Mounted legs, relative to a standing figure raised by z0, wrapped round the barrel."""
    for sx in (L, R):
        hip = V((sx * .11, .04, .92))
        knee = V((sx * (sx_leg + .03), -.20, .60))
        ank = V((sx * sx_leg, foot_y, .16))
        with m.part(LEG_L if sx == L else LEG_R, hip):
            m.limb(hip, knee, r * 1.15, r * .85, trousers)
            m.limb(knee, ank + V((0, 0, .26)), r * .85, r * .7, trousers)
            m.limb(ank + V((0, 0, .26)), ank, r * .95, r * .88, boots)
            m.box(ank + V((0, -.07, -.04)), (.12, .30, .10), "mud")
            m.box(ank + V((0, -.07, .02)), (.115, .26, .06), boots)
    m.box((0, .02, .86), (.31, .30, .12), "leather")  # saddle cantle



# ---------------------------------------------------------------- new parts (phase 7): crossbow, lantern, censer, ram
@held
def crossbow(m, butt, d, stock=.78, span=.34):
    """Crossbow with the butt at `butt`, aimed along d: wooden tiller, steel prod across the front, string, a bolt."""
    g, d = V(butt), V(d).normalized()
    f = g + d * stock
    side = d.cross(V((0, 0, 1))).normalized()
    m.limb(g, g + d * .20, .05, .04, "wood", n=4)
    m.limb(g + d * .18, f + d * .06, .032, .026, "wood", n=4, wide=(1, 1.5))
    for s in (1, -1):
        m.limb(f, f + side * s * span - d * .07, .024, .014, "steel", n=4)
    nut = g + d * .26 + V((0, 0, .04))
    for s in (1, -1):
        m.cord(f + side * s * span - d * .07, nut, .009, "bone")  # the string, spanned: a clip lets it go and pulls it back
    m.box(f + d * .06, (.07, .05, .06), "steel")  # stirrup
    with m.loose(LOAD):
        m.limb(nut, f + d * .14 + V((0, 0, .04)), .012, .012, "wood", n=3)  # bolt
        m.limb(f + d * .14 + V((0, 0, .04)), f + d * .22 + V((0, 0, .04)), .022, 0, "steel", n=4)


def lantern(m, top, s=1.0):
    """Lantern hanging on a short chain from `top`: roof, lit glass, base and four posts."""
    t = V(top)
    c = t - V((0, 0, .21 * s))
    m.limb(t, c + V((0, 0, .11 * s)), .006 * s, .006 * s, "steel", n=3)
    m.lathe([(.095 * s, 0), (.07 * s, .05 * s), (0, .10 * s)], 6, "steel", X(c + V((0, 0, .11 * s))))
    m.lathe([(.06 * s, 0), (.078 * s, .03 * s)], 6, "steel", X(c - V((0, 0, .125 * s))))
    m.blob(c, .066 * s, "lamp", n=6)
    for a in (.4, 1.97, 3.54, 5.11):
        p = V((.075 * s * cos(a), .075 * s * sin(a), 0))
        m.limb(c + p - V((0, 0, .11 * s)), c + p + V((0, 0, .115 * s)), .008 * s, .008 * s, "steel", n=3)


@held
def lantern_pole(m, hand, d, back=.9, front=1.25):
    """Pole through the hand with a crook at the top and a lantern hanging from it. Returns the lantern's top."""
    d = V(d).normalized()
    a, b = V(hand) - d * back, V(hand) + d * front
    m.limb(a, b, .024, .018, "wood", n=6)
    c = b + V((0, -.20, .03))
    m.limb(b, c, .017, .014, "wood", n=4)
    lantern(m, c, 1.0)
    return c


def censer(m, top, drop=.52, s=1.0):
    """Censer swinging on three chains from `top`: a steel bowl and a lid with a lit band of openwork."""
    t = V(top)
    c = t - V((0, 0, drop))
    for a in (0, 2.1, 4.2):
        m.limb(t, c + V((.06 * s * cos(a), .06 * s * sin(a), .07 * s)), .005, .005, "steel", n=3)
    m.lathe([(.035 * s, -.09 * s), (.08 * s, -.05 * s), (.09 * s, -.012 * s)], 8, "steel", X(c))
    m.lathe([(.092 * s, -.012 * s), (.092 * s, .016 * s)], 8, "lamp", X(c))
    m.lathe([(.09 * s, .016 * s), (.07 * s, .05 * s), (.03 * s, .085 * s), (0, .10 * s)], 8, "steel", X(c))


def wheel(m, c, r=.46, t=.12):
    """Cartwheel centred on c, axle along X: wood disc, steel tyre, hub and three crossing spokes on each face."""
    with m.part(WHEEL, c):  # turns round its axle (axle along X: the pivot is the wheel centre)
        M = X(c) @ Matrix.Rotation(pi / 2, 4, "Y")
        m.lathe([(r, -t / 2), (r, t / 2)], 10, "wood", M)
        m.lathe([(r * 1.05, -t * .3), (r * 1.05, t * .3)], 10, "steel", M)
        m.lathe([(r * .2, -t * .8), (r * .2, t * .8)], 6, "rust", M)
        for s in (1, -1):
            for ang in (0, 1.05, 2.1):
                m.box(V(c) + V((s * (t / 2 + .008), 0, 0)), (.022, .06, r * 1.8), "cloth_dark", rot=(ang, 0, 0))


# ---------------------------------------------------------------- the model registry
UNITS = {}


def unit(key, name, side):
    def deco(fn):
        UNITS[key] = (name, side, fn)
        return fn
    return deco


def build(key):
    name, side, fn = UNITS[key]
    m = Model(key, name, side)
    fn(m)
    return m.finish()


# ================================================================ the ten units
FOOT = 1.04  # foot troops: about 1.78 m to the top of the head, a grown man of the age


@unit("recruit", "Recruit", "player")
def recruit(m):
    m.scale = FOOT
    # a levy in a quilted linen jack with a wood-axe and no shield: the poorest troop on the field
    legs(m, trousers=("cloth", "cloth_dark"), boots=("leather", "cloth_dark"), stance=.15, fy=(-.10, .10), r=.068)
    padded_torso(m, bulk=.98)
    belt(m, "leather", w=.31, d=.21)
    skirt(m, "padded", .98, .60, .15, .11, flare=1.25)
    skirt(m, "team", 1.53, 1.27, .17, .12, flare=1.55, mud=None, jit=(0, .06, .02, .09, .0, .05, .08, .03))  # rag mantle
    head(m, 1.60)
    cap(m, 1.69, "padded")  # quilted arming cap
    # right fist holds the axe up, forearm bandaged; the left hand hangs empty by the knife on the belt
    hand = arm(m, R, (-.28, -.18, 1.12), "padded", "bone", "skin", r=.05)
    hatchet(m, hand)
    arm(m, L, (.27, -.06, .88), "padded", "cloth_dark", "skin", r=.05, hint=(0, .2, -1))
    m.limb((.16, -.15, .97), (.20, -.17, .76), .025, .012, "rust", wide=(1, .4))  # knife


@unit("spearman", "Spearman", "player")
def spearman(m):
    m.scale = FOOT
    legs(m, trousers=("cloth_dark", "cloth_dark"), shin=("steel", "cloth_dark"), boots=("leather", "leather"), stance=.17, fy=(-.12, .11))
    torso(m, ["mail", "mail", "mail"], bulk=1.05)
    skirt(m, "mail", 1.03, .72, .17, .125, n=6, flare=1.22, jit=(0, .05, .02, .07, .0, .06))
    tabard(m, "team", zt=1.46, zb=.56, w=.155)
    m.blob((0, -.15, 1.33), (.16, .04, .12), "steel", n=6)  # battered breastplate showing at the neck of the tabard
    belt(m, "leather", w=.35, d=.24)
    m.limb((0, 0, 1.47), (0, 0, 1.56), .15, .12, "mail")  # mail collar
    head(m, 1.62)
    kettle(m, 1.67, 1.08)
    m.blob((.31, .0, 1.47), (.15, .13, .09), "steel", n=6)  # one big pauldron, left only
    with wield(m, "spear", ("mail", "cloth_dark", "leather"), r=.054) as (g, d, edge):
        polearm(m, g, d, back=.75, front=2.0, head="spear")
    arm(m, L, (.25, -.24, 1.06), "mail", "steel", "leather", r=.054)
    shield_heater(m, (.29, -.33, 1.02), w=.25, h=.40)  # big kite-like heater, covers him from knee to chin


@unit("hunter", "Hunter", "player")
def hunter(m):
    m.scale = FOOT
    legs(m, trousers=("cloth_dark", "cloth_dark"), boots=("leather", "mud"), stance=.15, fy=(-.10, .12), r=.066)
    torso(m, ["leather", "leather", "leather"], bulk=.92)
    belt(m, "cloth_dark", w=.30, d=.20)
    skirt(m, "leather", 1.0, .66, .14, .10, flare=1.25, jit=(0, .08, .02, .06, .1, .01, .05, .09))
    skirt(m, "team", 1.52, 1.22, .17, .12, flare=1.6, mud=None, jit=(0, .1, .03, .12, .05, .09, .02, .07))  # mantle
    head(m, 1.60)
    hood(m, "cloth_dark", 1.62)
    quiver(m, (.12, .18, .78), (-.12, .19, 1.40), r=.055, arrows=4)
    with m.gear("far"):
        archer_arms(m, ("leather", "cloth_dark", "leather"), ("leather", "bone", "skin"), h=1.25, bulge=.20)
    m.blob((.14, -.13, .98), (.05, .045, .06), "bone", n=5)  # trophy skull on the belt
    side_arm(m, short_axe, "leather", "cloth_dark", "leather", r=.048)


@unit("archer", "Archer", "player")
def archer(m):
    m.scale = FOOT
    legs(m, trousers=("cloth_dark", "cloth"), shin=("cloth_dark", "leather"), boots=("leather", "leather"), stance=.17, fy=(-.11, .11))
    padded_torso(m, bulk=1.0)
    skirt(m, "padded", 1.04, .66, .17, .125, n=6, flare=1.22, mud="mud", jit=(0, .05, .1, .02, .07, .0))
    tabard(m, "team", zt=1.46, zb=.62, w=.15)
    belt(m, "leather", w=.34, d=.23)
    m.limb((0, 0, 1.44), (0, 0, 1.58), .17, .125, "mail", n=6)  # mail coif and collar
    head(m, 1.62)
    kettle(m, 1.71, .78)
    quiver(m, (.12, .18, .78), (-.12, .19, 1.40), r=.06, arrows=4)  # on the back, arrows over the right shoulder
    # longbow in the left hand, right hand drawing
    with m.gear("far"):
        archer_arms(m, ("padded", "leather", "leather"), ("padded", "leather", "skin"), h=1.70, bulge=.26, r=.05)
    m.blob((.30, -.02, 1.46), (.12, .11, .07), "steel", n=6)  # one pauldron
    side_arm(m, short_sword(), "padded", "leather", "leather")


@unit("hero", "Captain", "player")
def hero(m):
    m.scale = 1.12
    legs(m, trousers=("cloth_dark", "cloth_dark"), shin=("steel", "steel"), boots=("steel", "leather"), stance=.19, fy=(-.13, .12), r=.085, boot_h=.34)
    torso(m, ["mail", "steel", "steel"], bulk=1.22, d=.14)
    m.blob((0, -.12, 1.30), (.20, .06, .17), "steel", n=6)  # breastplate boss
    belt(m, "leather", w=.44, d=.28, z=.99)
    for i, x in enumerate((-.14, -.045, .045, .14)):  # tassets, uneven
        m.box((x, -.15, .78 - (i % 2) * .04), (.085, .02, .26 - (i % 2) * .05), "steel", rot=(.12, 0, 0))
    m.blob((.37, 0, 1.46), (.20, .17, .13), "steel", n=6)          # huge left pauldron
    m.blob((.37, 0, 1.62), (.05, .05, .16), "rust", n=5, flat=.3)  # spike
    m.blob((-.34, 0, 1.46), (.12, .12, .09), "cloth_dark", n=5)   # right shoulder only mail and rag
    m.limb((0, 0, 1.47), (0, 0, 1.60), .20, .15, "steel", n=6)      # gorget
    head(m, 1.65)
    # battered great bascinet with a team-colour crest
    m.lathe([(.135, -.08), (.145, .05), (.12, .13), (0, .19)], 6, "steel", X((0, -.01, 1.66)))
    m.box((0, -.136, 1.64), (.15, .02, .03), "mud")
    m.plate([(-.17, 0), (.17, 0), (.19, .20), (.08, .26), (-.04, .19), (-.12, .29), (-.19, .14)], .035, "team", X((0, 0, 1.80)) @ RZ)
    m.blob((.05, -.11, 1.70), (.03, .03, .03), "rust", n=4)
    # heavy cloak over the back, hem in strips of unequal length
    zs = [(1.52, .30, .20, .05, 0), (1.05, .36, .27, .12, .05), (.62, .42, .34, .17, .16), (.30, .46, .38, .20, .2)]
    rings = []
    jit = (.12, .0, .2, .06, .26, .03, .15, .1, .22, .05)
    for z, rx, ry, cy, _ in reversed(zs):
        pts = crescent(0, cy, z, rx, ry, .045, rad(-12), rad(192), 5)
        if z < .5:
            pts = [p + V((0, 0, jit[i % len(jit)])) for i, p in enumerate(pts)]
        rings.append(pts)
    m.loft(rings, ["mud", "team", "team"])
    # the banner pole on his back and the banner itself
    m.limb((0, .30, .50), (0, .30, 3.55), .03, .026, "wood", n=6)
    m.limb((-.50, .30, 3.34), (.50, .30, 3.34), .018, .018, "wood", n=4)
    m.plate([(-.46, 3.31), (.46, 3.31), (.46, 2.30), (.31, 2.12), (.17, 2.33), (.0, 2.02), (-.13, 2.30), (-.30, 2.10), (-.46, 2.36)], .025, "team", X((0, .30, 0)))
    m.plate([(-.12, 2.9), (.12, 2.9), (.12, 2.65), (0, 2.55), (-.12, 2.65)], .03, "bone", X((0, .275, 0)))  # bone-white sigil
    m.blob((0, .30, 3.66), (.09, .08, .10), "bone", n=6)  # skull finial
    m.limb((0, .30, 3.55), (-.09, .27, 3.82), .02, 0, "bone", n=3)
    m.limb((0, .30, 3.55), (.10, .30, 3.78), .02, 0, "bone", n=3)
    m.box((0, -.01, 1.22), (.50, .36, .05), "leather", rot=(0, 0, .0))  # baldric strap
    # two-handed greatsword held upright before him
    with wield(m, "great", ("steel", "steel", "steel"), ("steel", "cloth_dark", "steel"), r=.06) as (h, d, edge):
        g = h - d * .26
        m.limb(g, g + d * .40, .022, .022, "leather", n=4)
        m.blob(g, .045, "rust", n=5)
        m.limb(g + d * .40 - edge * .17, g + d * .40 + edge * .17, .02, .02, "steel")
        b0 = g + d * .43
        great_blade(m, b0, d, edge, 1.30, .22, .045, "steel")
    # trophy skull on the belt
    m.blob((.23, -.16, .93), (.055, .05, .06), "bone", n=5)
    m.box((.23, -.175, .88), (.05, .03, .03), "bone")


def rider_upper(m, z0, mats, bulk=1.0):
    """Torso, head and shoulders raised by z0 onto the saddle."""
    torso(m, mats, bulk=bulk)
    head(m, 1.62)


@unit("squire", "Squire", "player")
def squire(m):
    saddle = horse(m, "hide")
    barrel_cloth(m, "team", .35, -.30, k=1.10, steps=4, drops=(.02, .16, .04, .12))
    m.box((0, .06, 1.52), (.30, .50, .08), "leather")  # saddle
    # reins to the bit
    with m.at((0, 0, .66)):
        seat(m, sx_leg=.34, foot_y=-.06)
        padded_torso(m, bulk=.96)
        skirt(m, "cloth_dark", 1.0, .78, .15, .11, flare=1.2, jit=(0, .05, .02, .07))
        belt(m, "leather", w=.31, d=.21)
        skirt(m, "team", 1.53, 1.26, .17, .12, flare=1.6, mud=None)
        head(m, 1.60)
        cap(m, 1.69, "leather")
        arm(m, L, (.12, -.50, 1.14), "padded", "cloth_dark", "leather", r=.048, hint=(0, .2, -1))
        hand = arm(m, R, (-.26, -.20, 1.16), "padded", "bone", "leather", r=.048)
        polearm(m, hand, V((0, -.94, .32)), back=.9, front=2.4, head="spear")
        m.blob((-.31, 0.0, 1.46), (.1, .1, .07), "leather", n=5)


@unit("rider", "Rider", "player")
def rider(m):
    horse(m, "hide")
    barrel_cloth(m, "team", .90, -.62, k=1.14, steps=7, drops=(.05, .22, .08, .27, .12, .20, .06))
    with neck(m):
        m.limb((0, -1.10, 1.70), (0, -1.55, 1.50), .125, .075, "steel", n=4, wide=(.95, 1.0))  # chanfron
        m.box((0, -.80, 1.76), (.20, .28, .10), "steel", rot=(-.5, 0, 0))                        # crinet plate
        m.plate([(-.04, 0), (.04, 0), (.06, .22), (-.02, .30)], .03, "team", X((0, -1.03, 1.90)) @ RZ)  # plume
    m.box((0, .08, 1.55), (.36, .52, .10), "leather")
    with m.at((0, 0, .70)):
        seat(m, sx_leg=.39, foot_y=-.06, trousers="cloth_dark", boots="steel")
        torso(m, ["mail", "steel", "steel"], bulk=1.12, d=.13)
        skirt(m, "team", 1.04, .72, .18, .13, flare=1.30)
        tabard(m, "team", zt=1.46, zb=.78, w=.17)
        belt(m, "leather", w=.36, d=.25)
        m.limb((0, 0, 1.47), (0, 0, 1.58), .17, .13, "steel", n=6)
        head(m, 1.62)
        # closed great helm with a visor slit and a dented crown
        m.lathe([(.14, -.10), (.15, .08), (.125, .15), (0, .19)], 6, "steel", X((0, -.01, 1.64)))
        m.box((0, -.15, 1.64), (.16, .02, .028), "mud")
        m.box((0, -.15, 1.58), (.03, .02, .12), "steel")
        m.blob((.35, 0, 1.47), (.17, .15, .11), "steel", n=6)  # one big pauldron
        arm(m, L, (.30, -.28, 1.20), "steel", "steel", "leather", r=.056)
        shield_heater(m, (.34, -.37, 1.14), w=.21, h=.32, yaw=-.35)
        hand = arm(m, R, (-.27, -.28, 1.20), "steel", "steel", "steel", r=.056)
        tip = polearm(m, hand, V((0, -.97, .10)), back=.8, front=2.9, head="spear")
        with m.carry(hand):
            m.plate([(0, .05), (.30, .14), (.20, .04), (.52, -.04), (.30, -.10), (0, -.05)], .02, "team", X(tip + V((0, .12, 0))) @ RZ)  # pennant


# ---------------------------------------------------------------- enemies
@unit("swarm", "Ghoul", "enemy")
def ghoul(m):
    # hunched and long-armed: weight on bent legs, torso pitched forward under a bony hump, head pushed out in front
    for sx, fy in ((L, -.14), (R, .08)):
        hip, ank = V((sx * .09, .12, .66)), V((sx * .13, fy, .06))
        kn, _ = ik(hip, ank, .36, .36, (0, -1, 0))
        with m.part(LEG_L if sx == L else LEG_R, hip):
            m.limb(hip, kn, .07, .05, "flesh_dead")
            m.limb(kn, ank, .05, .035, "flesh_dead")
            m.limb(ank, ank + V((sx * .02, -.14, -.05)), .045, 0, "bone", n=3)  # clawed foot
    m.loft([ring(0, .14, .64, .11, .09, 6), ring(0, .04, .84, .12, .09, 6), ring(0, -.12, 1.04, .18, .11, 6), ring(0, -.26, 1.10, .15, .09, 6)],
           ["rot", "bone", "flesh_dead"])
    m.blob((0, -.08, 1.09), (.17, .16, .13), "rot", n=6)                 # hump, grown into the shoulders
    m.blob((0, -.35, 1.01), (.085, .105, .09), "flesh_dead", n=5)    # head, low between the shoulders
    m.lathe([(.04, 0), (.03, .07)], 4, "bone", X((0, -.44, .95), (-.3, 0, 0), (1, 1.6, 1)))  # jaw
    skirt(m, "team", .78, .50, .11, .09, cy=.10, n=6, flare=1.3, mud=None, jit=(0, .12, .03, .09, .05, .1))  # rag loincloth
    m.limb((.15, -.22, 1.12), (-.12, .03, .74), .035, .035, "team", wide=(1, .4))  # rag sash across the chest
    for sx, hx in ((L, .27), (R, -.31)):
        sh = V((sx * .18, -.20, 1.05))
        el, hand = ik(sh, V((hx * 1.1, -.50, .52)), .32, .34, (sx * .9, .5, -.6))
        with m.part(ARM_L if sx == L else ARM_R, sh):
            m.limb(sh, el, .065, .045, "flesh_dead")
            m.limb(el, hand, .045, .032, "rot" if sx == L else "bone")
            m.box(hand, (.07, .09, .07), "flesh_dead")
            if sx == R:  # an axe held forward in a closed fist, the claws round its haft
                war_axe(m, hand, s=.82, lean=.9, iron="rust")
                d = V((0, -.9, 1)).normalized()
                n = V((0, -1, -.9)).normalized()
                for k in (-1, 0, 1):
                    p = hand + d * (k * .032)
                    m.limb(p + n * .05 + V((.045, 0, 0)), p + n * .055 - V((.02, 0, 0)), .017, .015, "bone", n=3)
                    m.limb(p + n * .055 - V((.02, 0, 0)), p - n * .02 - V((.055, 0, 0)), .015, 0, "bone", n=3)
                continue
            for k in (-1, 0, 1):
                m.limb(hand + V((k * .025, -.03, 0)), hand + V((k * .05 + sx * .01, -.17, -.07)), .02, 0, "bone", n=3)


@unit("charger", "Charger", "enemy")
def charger(m):
    # a dead warhorse run wild: lowered head, bone ribs, horns and tusks reaching forward, a skeleton still riding it
    horse(m, "flesh_dead", mane="cloth_dark", poll=(-1.12, 1.62), muzzle=(-1.62, 1.30),
          barrel_mats=["flesh_dead", "bone", "flesh_dead", "bone"])
    barrel_cloth(m, "team", .75, -.05, k=1.10, steps=5, drops=(.08, .30, .12, .36, .1))
    hb = V((0, -1.18, 1.52))
    with neck(m):
        for sx in (L, R):
            m.limb(hb + V((sx * .09, 0, .10)), hb + V((sx * .26, -.28, .20)), .065, .048, "bone")
            m.limb(hb + V((sx * .26, -.28, .20)), hb + V((sx * .16, -.95, .26)), .048, 0, "bone")
            m.limb(hb + V((sx * .07, -.40, -.12)), hb + V((sx * .10, -.82, -.34)), .04, 0, "bone", n=3)  # tusk
    for i, y in enumerate((-.35, .05, .45, .85)):  # spine spikes
        m.limb((0, y, 1.40), (0, y + .06, 1.62 + (i % 2) * .12), .05, 0, "bone", n=3)
    with m.at((0, -.20, .70)):  # the dead rider, hunched forward over the neck
        m.loft([ring(0, .05, 1.0, .15, .10, 6), ring(0, -.08, 1.25, .17, .11, 6), ring(0, -.22, 1.40, .14, .09, 6)], ["bone", "cloth_dark"])
        m.limb((0, -.20, 1.37), (0, -.34, 1.44), .055, .04, "bone", n=5)  # his neck
        m.blob((0, -.36, 1.44), (.08, .09, .10), "bone", n=6)
        m.box((0, -.43, 1.38), (.07, .05, .05), "bone")
        for sx in (L, R):
            m.limb((sx * .17, -.18, 1.36), (sx * .12, -.52, 1.10), .042, .034, "bone")
            m.limb((sx * .11, .0, .92), (sx * .22, -.18, .70), .05, .04, "bone")
        m.limb((-.10, -.52, 1.12), (-.10, -1.55, 1.22), .02, .018, "wood", n=6)
        m.limb((-.10, -1.55, 1.22), (-.10, -1.95, 1.25), .04, 0, "rust", wide=(1, .4))
        m.plate([(0, 0), (-.05, .05), (-.40, -.12), (-.22, 0), (-.44, -.24), (-.08, -.10)], .02, "team", X((-.10, -1.30, 1.21)) @ RZ)
        skirt(m, "team", 1.05, .55, .16, .11, cy=.12, n=6, flare=1.5, jit=(0, .12, .03, .2, .06, .15))  # tattered cape


@unit("shooter", "Hexer", "enemy")
def hexer(m):
    robe = "cloth_dark"
    # stooped robe: hem ring (ragged), waist, shoulders pitched forward
    n = 8
    jit = (0, .10, .03, .16, .05, .12, .0, .08)
    bot = [p + V((0, 0, jit[i])) for i, p in enumerate(ring(0, .02, .0, .30, .26, n))]
    mid = ring(0, .02, .14, .27, .23, n)
    top = ring(0, .0, .85, .17, .13, n)
    sh = ring(0, -.12, 1.28, .21, .13, n)
    nk = ring(0, -.22, 1.40, .09, .08, n)
    m.loft([bot, mid, top, sh, nk], ["mud", robe, robe, robe])
    m.box((0, -.16, 1.0), (.14, .02, .85), "team", rot=(.1, 0, 0))   # sash panel hanging down the front
    m.limb((-.14, -.16, 1.40), (.18, -.15, .96), .04, .04, "team", wide=(1, .4))
    skirt(m, "team", 1.41, 1.08, .20, .14, cy=-.12, n=8, flare=1.5, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))  # mantle
    # hood, deep and pointed, face a black hollow with a bone beak mask
    m.lathe([(.14, -.12), (.14, 0), (.10, .12), (0, .27)], 6, robe, X((0, -.30, 1.50), (-.45, 0, 0)))
    m.blob((0, -.37, 1.47), (.075, .06, .09), "mud", n=5)
    m.limb((0, -.40, 1.47), (0, -.57, 1.38), .04, 0, "bone", n=4)
    # staff in the right hand with a claw cage round the sickly glowing focus
    with m.part(ARM_R, V((-.20, -.15, 1.34))):
        hand = V((-.30, -.40, 1.0))
        el, hand = ik(V((-.20, -.15, 1.34)), hand, .30, .30, (-.5, .4, -1))
        m.limb(V((-.20, -.15, 1.34)), el, .05, .04, robe)
        m.limb(el, hand, .04, .035, "bone")
        m.box(hand, (.07, .07, .07), "bone")
        top = V((-.30, -.48, 2.45))
        m.limb((-.30, -.40, 0.0), top, .028, .022, "wood", n=6)
        for a in (0, 2.1, 4.2):
            m.limb(top, top + V((.10 * cos(a), .10 * sin(a), .22)), .025, 0, "bone", n=3)
        m.blob(top + V((0, 0, .11)), .10, "glow", n=6)
    # other hand open, a trophy skull hanging at the belt
    with m.part(ARM_L, V((.20, -.15, 1.34))):
        arm_sh = V((.20, -.15, 1.34))
        el2, h2 = ik(arm_sh, V((.30, -.52, 1.12)), .30, .30, (.5, .4, -1))
        m.limb(arm_sh, el2, .05, .04, robe)
        m.limb(el2, h2, .04, .03, "bone")
        m.limb(h2 - V((0, 0, .06)), h2 + V((0, 0, .10)), .018, .015, "wood", n=4)
        m.plate([(0, .10), (-.10, .14), (-.20, .08), (-.22, -.02), (-.16, .05), (-.08, .08)], .02, "rust", X(h2) @ RZ)  # sickle
    m.blob((.15, -.15, .88), (.05, .045, .055), "bone", n=5)


# ================================================================ the Humans' new types (phase 7)
@unit("swordsman", "Swordsman", "player")
def swordsman(m):
    m.scale = FOOT
    # sword and round shield: steel greaves, mail with a plate over the chest, the shield carries the team colour
    legs(m, trousers=("cloth_dark", "cloth_dark"), shin=("steel", "steel"), boots=("leather", "leather"), stance=.18, fy=(-.13, .11))
    torso(m, ["mail", "mail", "mail"], bulk=1.08)
    skirt(m, "mail", 1.03, .74, .17, .125, n=6, flare=1.22, jit=(0, .06, .02, .08, .01, .05))
    tabard(m, "team", zt=1.46, zb=.64, w=.15)
    m.blob((0, -.15, 1.32), (.15, .04, .12), "steel", n=6)  # breastplate showing at the neck of the tabard
    belt(m, "leather", w=.36, d=.24)
    m.limb((0, 0, 1.47), (0, 0, 1.56), .15, .12, "mail")
    head(m, 1.62)
    kettle(m, 1.67, 1.0)
    m.blob((-.31, 0, 1.47), (.13, .12, .08), "steel", n=6)  # right pauldron only (the left arm has the shield)
    hand = arm(m, R, (-.27, -.30, 1.20), "mail", "steel", "leather", r=.054)
    sword(m, hand, V((0, -.45, .90)), blade=.78)
    arm(m, L, (.28, -.30, 1.08), "mail", "leather", "leather", r=.054)
    shield_round(m, (.30, -.40, 1.08), r=.29, face="team", yaw=-.15, boss="steel")


@unit("halberdier", "Halberdier", "player")
def halberdier(m):
    m.scale = FOOT
    # the heavy foot: full steel over the chest, both pauldrons, a long hanging tabard and a halberd held in two hands
    legs(m, trousers=("cloth_dark", "cloth_dark"), shin=("steel", "steel"), boots=("steel", "leather"), stance=.18, fy=(-.13, .11), r=.08)
    torso(m, ["mail", "steel", "steel"], bulk=1.14, d=.13)
    skirt(m, "mail", 1.03, .72, .18, .13, n=6, flare=1.22, jit=(0, .05, .02, .07, .0, .06))
    tabard(m, "team", zt=1.47, zb=.50, w=.17)
    skirt(m, "team", 1.50, 1.30, .20, .14, n=8, flare=1.25, mud=None, jit=(0, .05, .02, .06, .0, .04, .03, .05))  # short mantle under the pauldrons
    belt(m, "leather", w=.38, d=.25)
    m.limb((0, 0, 1.47), (0, 0, 1.58), .17, .13, "steel", n=6)  # gorget
    head(m, 1.62)
    kettle(m, 1.68, 1.12)
    m.plate([(-.04, 0), (.04, 0), (.06, .20), (-.02, .27)], .03, "team", X((0, -.01, 1.87)) @ RZ)  # plume on the kettle
    for sx in (L, R):
        m.blob((sx * .32, 0, 1.47), (.15, .13, .09), "steel", n=6)
    with wield(m, "pole", ("mail", "steel", "steel"), ("mail", "steel", "steel"), r=.056) as (g, d, edge):
        polearm(m, g, d, back=.55, front=1.75, head="halberd", edge=edge)


@unit("crossbowman", "Crossbowman", "player")
def crossbowman(m):
    m.scale = FOOT
    # padded and mailed against return fire; a crossbow at the shoulder, bolts in a case on the hip
    legs(m, trousers=("cloth_dark", "cloth_dark"), shin=("leather", "leather"), boots=("leather", "leather"), stance=.17, fy=(-.11, .11))
    torso(m, ["leather", "mail", "mail"], bulk=1.06)
    skirt(m, "leather", 1.04, .68, .17, .125, n=6, flare=1.22, jit=(0, .05, .1, .02, .07, .0))
    tabard(m, "team", zt=1.46, zb=.66, w=.15)
    m.blob((0, -.15, 1.32), (.14, .04, .11), "steel", n=6)
    skirt(m, "team", 1.50, 1.28, .19, .13, n=8, flare=1.45, mud=None, jit=(0, .06, .02, .08, .0, .05, .03, .06))  # short shoulder cape
    belt(m, "leather", w=.35, d=.24)
    m.limb((0, 0, 1.44), (0, 0, 1.58), .17, .125, "mail", n=6)
    head(m, 1.62)
    kettle(m, 1.69, .86)
    quiver(m, (.20, .14, .78), (.14, .10, 1.10), r=.065, arrows=3)  # bolt case on the hip
    m.blob((.30, -.02, 1.46), (.12, .11, .07), "steel", n=6)
    with m.gear("far"):
        with wield(m, "crossbow", ("leather", "leather", "leather"), ("leather", "cloth_dark", "leather"), r=.05) as (g, d, edge):
            crossbow(m, g + V((0, .22, .05)), d)
        spare(m, g + d * .26, .42, r=.012)
    side_arm(m, short_axe, "leather", "cloth_dark", "leather")


@unit("longbowman", "Longbowman", "player")
def longbowman(m):
    m.scale = FOOT
    # a yeoman: leather jerkin, bare cap with a feather, a team mantle, a bow taller than he is, a sheaf of arrows
    legs(m, trousers=("cloth_dark", "cloth"), boots=("leather", "leather"), stance=.16, fy=(-.10, .12), r=.068)
    torso(m, ["leather", "leather", "leather"], bulk=.98)
    belt(m, "cloth_dark", w=.32, d=.22)
    skirt(m, "leather", 1.0, .64, .15, .11, flare=1.25, jit=(0, .08, .02, .06, .1, .01, .05, .09))
    skirt(m, "team", 1.53, 1.20, .18, .13, flare=1.65, mud=None, jit=(0, .1, .03, .12, .05, .09, .02, .07))  # mantle
    head(m, 1.61)
    cap(m, 1.70, "leather")
    m.limb((.06, -.01, 1.72), (.12, .10, 1.97), .016, 0, "bone", n=3)  # feather
    quiver(m, (.12, .18, .78), (-.12, .19, 1.40), r=.06, arrows=6)
    m.limb((.20, -.10, .93), (.22, -.14, .66), .03, .02, "leather")  # arrows sheaf on the hip
    with m.gear("far"):
        archer_arms(m, ("leather", "cloth_dark", "leather"), ("leather", "bone", "skin"), h=1.95, bulge=.30)
    side_arm(m, short_sword(), "leather", "cloth_dark", "leather", r=.048)


@unit("outrider", "Outrider", "player")
def outrider(m):
    # a light rider, hooded, a sabre up and a buckler on the rein arm, a team cloak streaming behind
    horse(m, "hide", poll=(-1.10, 1.80), muzzle=(-1.50, 1.38))
    barrel_cloth(m, "team", .55, -.45, k=1.09, steps=4, drops=(.02, .14, .04, .10))
    m.box((0, .06, 1.52), (.28, .46, .08), "leather")
    with m.at((0, 0, .66)):
        seat(m, sx_leg=.34, foot_y=-.06)
        torso(m, ["leather", "leather", "leather"], bulk=.92)
        skirt(m, "cloth_dark", 1.0, .78, .15, .11, flare=1.2, jit=(0, .05, .02, .07))
        belt(m, "leather", w=.30, d=.21)
        head(m, 1.60)
        hood(m, "cloth_dark", 1.62)
        flying_cloak(m, [(.02, 1.53), (.15, 1.40), (.27, 1.20), (.47, 1.05), (.74, .99), (.98, .90)], (.15, .21, .25, .28, .31, .32))
        hl = arm(m, L, (.14, -.52, 1.14), "leather", "cloth_dark", "leather", r=.046, hint=(0, .2, -1))
        shield_round(m, hl + V((.03, -.11, 0)), r=.15, face="team", yaw=-.3, boss="steel")  # the fist grips behind it, face outward
        hand = arm(m, R, (-.26, -.30, 1.30), "leather", "bone", "leather", r=.046)
        sword(m, hand, V((-.05, -.50, .75)), blade=.80)


@unit("knight", "Knight", "player")
def knight(m):
    m.scale = 1.05
    # a heavy lancer on an armoured horse: steel on the chest and face of the horse, team trapper behind, a tall plume
    horse(m, "hide")
    barrel_cloth(m, "team", .98, -.15, k=1.17, steps=6, drops=(.05, .24, .08, .28, .12, .22))
    barrel_cloth(m, "steel", -.20, -.66, k=1.17, steps=4, drops=(.0,))
    with neck(m):
        m.limb((0, -1.10, 1.70), (0, -1.55, 1.50), .13, .08, "steel", n=4, wide=(.95, 1.0))  # chanfron
        m.box((0, -.80, 1.78), (.22, .30, .12), "steel", rot=(-.5, 0, 0))  # crinet
        m.plate([(-.05, 0), (.05, 0), (.08, .30), (-.03, .42)], .035, "team", X((0, -1.03, 1.90)) @ RZ)  # horse plume
    m.box((0, .08, 1.55), (.36, .54, .10), "leather")
    with m.at((0, 0, .70)):
        seat(m, sx_leg=.40, foot_y=-.06, trousers="steel", boots="steel")
        torso(m, ["steel", "steel", "steel"], bulk=1.18, d=.135)
        skirt(m, "team", 1.04, .70, .19, .14, flare=1.30)
        tabard(m, "team", zt=1.46, zb=.76, w=.17)
        belt(m, "leather", w=.38, d=.26)
        m.limb((0, 0, 1.47), (0, 0, 1.58), .18, .14, "steel", n=6)
        head(m, 1.62)
        m.lathe([(.145, -.10), (.155, .08), (.13, .15), (0, .20)], 6, "steel", X((0, -.01, 1.64)))  # closed great helm
        m.box((0, -.155, 1.64), (.17, .02, .028), "mud")
        m.box((0, -.155, 1.58), (.03, .02, .12), "steel")
        m.plate([(-.05, 0), (.05, 0), (.07, .34), (-.02, .50), (-.09, .36)], .04, "team", X((0, -.01, 1.83)) @ RZ)  # tall plume
        for sx in (L, R):
            m.blob((sx * .37, 0, 1.47), (.17, .15, .11), "steel", n=6)
        arm(m, L, (.30, -.28, 1.20), "steel", "steel", "steel", r=.058)
        shield_heater(m, (.35, -.38, 1.12), w=.24, h=.38, yaw=-.35)
        hand = arm(m, R, (-.27, -.28, 1.20), "steel", "steel", "steel", r=.058)
        tip = polearm(m, hand, V((0, -.97, .10)), back=.8, front=3.2, head="spear")
        with m.carry(hand):
            m.plate([(0, .05), (.34, .15), (.22, .04), (.58, -.04), (.34, -.11), (0, -.06)], .02, "team", X(tip + V((0, .12, 0))) @ RZ)


@unit("lamp_sister", "Lamp Sister", "player")
def lamp_sister(m):
    m.scale = FOOT * .97
    # a sister of the lamp in a plain wool robe, her veil and mantle in the band's colour, a lantern on a pole
    jit = (0, .10, .03, .16, .05, .12, .0, .08)
    n = 8
    bot = [p + V((0, 0, jit[i])) for i, p in enumerate(ring(0, .02, .0, .30, .25, n))]
    m.loft([bot, ring(0, .02, .14, .27, .22, n), ring(0, 0, .95, .15, .11, n), ring(0, 0, 1.30, .19, .12, n), ring(0, -.01, 1.47, .10, .09, n)],
           ["mud", "cloth", "cloth", "cloth"])
    m.box((0, -.145, .80), (.15, .02, .70), "team", rot=(.05, 0, 0))  # front panel
    m.box((0, 0, 1.0), (.30, .22, .06), "leather")  # belt
    skirt(m, "team", 1.49, 1.12, .20, .14, n=8, flare=1.45, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))  # mantle
    head(m, 1.60)
    hood(m, "team", 1.62)
    d = V((0, -.06, 1)).normalized()
    hand = arm(m, R, (-.27, -.32, 1.12), "cloth", "cloth", "skin", r=.046)
    lantern_pole(m, hand, d, back=.95, front=1.30)
    arm(m, L, (.24, -.42, 1.24), "cloth", "cloth", "skin", r=.046, hint=(0, .3, -1))  # open hand
    m.box((.14, -.16, .96), (.12, .04, .16), "leather")  # prayer book at the belt
    m.limb((-.14, -.135, 1.04), (-.10, -.145, .86), .02, .015, "bone", n=3)  # beads


@unit("chaplain", "Lantern Chaplain", "player")
def chaplain(m):
    m.scale = FOOT * 1.02
    # a chaplain: dark cassock, mail and a steel cap, a long team surcoat, a censer swung on chains, a book
    legs(m, trousers=("cloth_dark", "cloth_dark"), boots=("leather", "leather"), stance=.13, fy=(-.078, .078), bone=.412)
    torso(m, ["cloth_dark", "mail", "mail"], bulk=1.10)
    skirt(m, "cloth_dark", 1.02, .12, .17, .13, n=8, flare=1.5, jit=(0, .08, .02, .1, .04, .09, .0, .06))
    tabard(m, "team", zt=1.47, zb=.34, w=.17)
    belt(m, "leather", w=.36, d=.25)
    skirt(m, "team", 1.50, 1.24, .20, .14, n=8, flare=1.4, mud=None, jit=(0, .06, .02, .08, .0, .05, .03, .06))  # pilgrim cape
    m.limb((0, 0, 1.47), (0, 0, 1.60), .17, .13, "mail", n=6)  # coif
    head(m, 1.62)
    m.lathe([(.125, -.04), (.13, .03), (.09, .10), (0, .13)], 6, "steel", X((0, -.01, 1.65)))  # skullcap
    m.blob((.30, 0, 1.46), (.13, .12, .08), "steel", n=6)
    hand = arm(m, R, (-.30, -.36, 1.12), "cloth_dark", "mail", "leather", r=.054)
    with m.carry(hand):
        censer(m, hand + V((0, -.02, .10)), drop=.56)
    arm(m, L, (.10, -.28, 1.16), "cloth_dark", "mail", "leather", r=.054, hint=(0, .3, -1))
    with m.carry(V((.10, -.28, 1.16))):
        m.box((.10, -.34, 1.18), (.17, .05, .22), "leather", rot=(.2, 0, 0))  # book held to the chest
        m.box((.10, -.37, 1.18), (.03, .02, .20), "steel")


def ram_crew(m, off):
    """One of the crew: a foot soldier in a padded jack and cap, leaning on the push bar behind the ram."""
    with m.at(off):
        legs(m, trousers=("cloth_dark", "cloth"), boots=("leather", "leather"), stance=.17, fy=(-.16, .08), r=.068)
        padded_torso(m, bulk=1.0)
        skirt(m, "padded", .98, .62, .16, .12, flare=1.25)
        tabard(m, "team", zt=1.46, zb=.70, w=.15)
        head(m, 1.60)
        cap(m, 1.69, "padded")
        arm(m, R, (-.26, -.40, 1.06), "padded", "cloth_dark", "leather", r=.05)
        arm(m, L, (.26, -.40, 1.06), "padded", "cloth_dark", "leather", r=.05)


@unit("ram", "Ram", "player")
def ram(m):
    # a battering ram under a roofed shed on four wheels: the roof wears the band's colour, a crew of two pushes it
    for sx in (L, R):
        m.box((sx * .80, .10, .70), (.16, 4.3, .18), "wood")                # skids
        for y in (-1.3, 1.2):
            wheel(m, (sx * 1.02, y, .46))
            m.box((sx * .84, y, .55), (.18, .5, .12), "wood")                # axle beds
        for y in (-1.5, -.2, 1.0):
            m.box((sx * .86, y, 1.37), (.10, .10, 1.34), "wood")             # posts
            m.box((sx * .90, y, 1.05), (.04, 1.1, .46), "cloth_dark")        # plank screens low on the sides
    for y in (-1.3, 1.2):
        m.limb((-1.02, y, .46), (1.02, y, .46), .05, .05, "rust", n=6)       # axles
    for y in (-1.8, -.6, .6, 1.8):
        m.box((0, y, .70), (1.7, .14, .12), "wood")                          # floor beams
    m.box((0, 2.15, 1.06), (1.7, .10, .10), "wood")                          # push bar
    for sx in (L, R):
        m.box((sx * .80, 2.15, .90), (.12, .12, .42), "wood")                # its uprights, on the ends of the skids
        m.limb((sx * .80, 2.12, 1.02), (sx * .80, 1.72, .74), .04, .04, "wood", n=4)  # and a brace
    # gabled roof: team-coloured hide on the slopes, ribs of wood over it
    rise, run = .55, 1.15
    ang = math.atan2(rise, run)
    ln = sqrt(run * run + rise * rise)
    for sx in (L, R):
        c = (sx * run / 2, -.10, 1.83 + rise / 2 + .03)
        m.box(c, (ln, 3.5, .07), "team", rot=(0, sx * ang, 0))
        for y in (-1.7, -.9, -.1, .7, 1.5):
            m.box((c[0], y, c[2] + .05), (ln, .07, .06), "wood", rot=(0, sx * ang, 0))
    m.limb((0, -1.87, 2.40), (0, 1.67, 2.40), .06, .06, "wood", n=4)         # ridge
    for y in (-1.85, 1.65):
        m.plate([(-run, 1.83), (run, 1.83), (0, 2.38)], .05, "wood", X((0, y, 0)))
    # the beam on chains, an iron-shod ram's head and bands of rust
    with m.part(ENGINE_ARM, (0, -.2, 2.30)):  # the beam hangs on its chains and swings forward about their hangers
        for y in (-.9, .5):
            for sx in (L, R):
                m.limb((sx * .06, y, 2.38), (sx * .10, y, 1.50), .012, .012, "steel", n=3)
        m.limb((0, 1.30, 1.38), (0, -2.35, 1.38), .17, .16, "wood", n=6)
        for y in (-1.9, -.6, .6):
            m.limb((0, y + .06, 1.38), (0, y - .06, 1.38), .185, .185, "rust", n=6)
        m.limb((0, -2.30, 1.38), (0, -2.52, 1.38), .20, .20, "steel", n=6)
        m.limb((0, -2.50, 1.38), (0, -2.84, 1.38), .18, .09, "steel", n=6)
        for sx in (L, R):  # curling horns
            m.limb((sx * .14, -2.52, 1.50), (sx * .30, -2.64, 1.58), .045, .035, "steel", n=4)
            m.limb((sx * .30, -2.64, 1.58), (sx * .31, -2.82, 1.38), .035, 0, "steel", n=4)
    ram_crew(m, (-.42, 2.55, 0))
    ram_crew(m, (.42, 2.55, 0))


# ================================================================ export and preview
def without_near(ob):
    """Takes the hand to hand gear out of a model that no unit shader draws (<key>.glb: portraits, previews)."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    tag = bm.verts.layers.float["flame"]
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v[tag] == NEAR], context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()


def export_glb(ob, side):
    """Exports one object; the side's team material is called 'team' for the file."""
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    swap = side == "enemy" and "team_red" in _mats
    if swap:
        if "team" in _mats:  # absent when only enemy units are built (--only swarm)
            _mats["team"].name = "team_player"
        _mats["team_red"].name = "team"
    path = os.path.join(OUT_DIR, ob.get("key") + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
    if swap:
        _mats["team_red"].name = "team_red"
        if "team" in _mats:
            _mats["team"].name = "team"
    return path


METALS = ("steel", "mail", "rust")
DIRT_TOP = .65  # metres: mud splashes rise this high


def _hash(i, k):
    """Deterministic 0..1 noise per face, so the same script gives the same models."""
    x = math.sin(i * 12.9898 + k * 78.233) * 43758.5453
    return x - math.floor(x)


def weathered(me, mats):
    """Per-corner colour with wear: faces of one part differ a little (stains; on metal dents catching the light and
    rust spots), undersides are darker, and mud rises from the ground. Team faces carry the dirt in rgb with alpha
    below 1, so the game's mix(rgb, side colour, alpha) shows a stained, mud-hemmed tabard in any side colour."""
    dirt_c, rust_c = lin(PALETTE["mud"][0]), lin(PALETTE["rust"][0])
    out = []
    for p in me.polygons:
        name = mats[p.material_index].name
        team = name in ("team", "team_red")
        base = list(mats[p.material_index].diffuse_color[:3])
        metal = name in METALS
        f = 1 + (.36 if metal else .18) * (_hash(p.index, 1) - .5)
        if metal and name != "rust" and _hash(p.index, 2) < .16:
            base = [b + (r - b) * .55 for b, r in zip(base, rust_c)]
        if p.normal.z < -.5:
            f *= .72
        elif p.normal.z > .6:  # sun-bleached and rubbed on top, so shoulders and helmets read from above
            f *= 1.12
        corners = []
        for vi in p.vertices:
            z = me.vertices[vi].co.z
            d = max(0.0, min(1.0, (DIRT_TOP - z) / DIRT_TOP)) ** 1.3 * .6
            if team:
                corners.append((*dirt_c, max(.45, 1 - .6 * d - .14 * _hash(p.index, 3))))
            else:
                corners.append((*[(b * f) * (1 - d) + dc * d for b, dc in zip(base, dirt_c)], 0.0))
        out.append(corners)
    return out


def export_single_surface(ob):
    """Exports <key>_ss.glb: one surface, material colours baked to vertex colour with wear (see weathered); alpha
    is 0 on every face that is not team/team_red and between .45 and 1 on those that are."""
    me = ob.data.copy()
    cols = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for p, corners in zip(me.polygons, weathered(me, ob.data.materials)):
        for li, c in zip(p.loop_indices, corners):
            cols.data[li].color = c
    # part tags (see the docstring): UV0 = (part id, 0), UV1 = (pivot height, pivot depth) in Godot axes (Y up, +Z forward = -Y here);
    # the glTF exporter writes v as 1 - v, so v is written flipped to come out as asked
    at = me.attributes
    uv0, uv1 = me.uv_layers.new(name="part"), me.uv_layers.new(name="pivot")
    for p in me.polygons:
        for li, vi in zip(p.loop_indices, p.vertices):
            fl = at["flame"].data[vi].value
            uv0.data[li].uv = (at["part"].data[vi].value, 1.0 - {FAR: .25, NEAR: .4}.get(fl, fl))
            uv1.data[li].uv = (at["piv_z"].data[vi].value, 1.0 + at["piv_y"].data[vi].value)
    grip = [[d.value for d in at["grip_" + c].data] for c in "xyzts"]
    if any(any(g) for g in grip):  # only the few models with a sling, a javelin or a centaur's trunk carry these two layers
        uv2, uv3 = me.uv_layers.new(name="grip"), me.uv_layers.new(name="trunk")
        half = any(grip[3])  # a centaur: what is not of the man's half must not turn with it
        for q in me.polygons:
            for li, vi in zip(q.loop_indices, q.vertices):
                x, y, z, t, sh = (g[vi] for g in grip)
                uv2.data[li].uv = (x, 1.0 - z)
                uv3.data[li].uv = (-y, 1.0 - (10.0 + sh if sh else 2.0 - t if t or not half else -1.0))
    me.materials.clear()
    flat = bpy.data.materials.new("surface")
    me.materials.append(flat)
    for q in me.polygons:
        q.material_index = 0
    ss = bpy.data.objects.new(ob.get("key") + "_ss", me)
    bpy.context.scene.collection.objects.link(ss)
    bpy.ops.object.select_all(action="DESELECT")
    ss.select_set(True)
    bpy.context.view_layer.objects.active = ss
    path = os.path.join(OUT_DIR, ss.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True)
    return path


def setup_scene(samples, res):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    use_gpu(scene)
    scene.cycles.samples = samples
    scene.render.resolution_x, scene.render.resolution_y = res
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, 0))
    ground = bpy.context.active_object
    g = bpy.data.materials.new("ground")
    g.diffuse_color = (*lin("#3a2f23"), 1)
    g.use_nodes = True
    for n in g.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            n.inputs["Base Color"].default_value = (*lin("#3a2f23"), 1)
            n.inputs["Roughness"].default_value = 1.0
    ground.data.materials.append(g)
    bpy.ops.object.light_add(type="SUN", location=(4, -6, 10), rotation=(rad(50), 0, rad(35)))
    bpy.context.active_object.data.energy = 5.0
    world = bpy.data.worlds.new("overcast")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.32, 0.35, 0.40, 1.0)
    bg.inputs[1].default_value = 1.4
    return ground


def shoot(path, loc, target, lens):
    scene = bpy.context.scene
    bpy.ops.object.camera_add(location=loc)
    cam = bpy.context.active_object
    cam.data.lens = lens
    cam.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
    print("RENDERED", path)


def previews(objs, args):
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    scene = bpy.context.scene
    ground = setup_scene(args.samples, (1100, 800))
    # one close three-quarter picture per model
    for key, ob in objs.items():
        for o in objs.values():
            o.hide_render = o is not ob
        # frame the body, not the long weapon: ignore the outer few percent of vertices on every axis
        vs = [ob.matrix_world @ v.co for v in ob.data.vertices]

        def span(i):
            a = sorted(v[i] for v in vs)
            return a[int(len(a) * .04)], a[int(len(a) * .96)]
        (x0, x1), (y0, y1), (z0, z1) = span(0), span(1), span(2)
        c = V(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
        dist = max(x1 - x0, y1 - y0, z1 - z0) * 2.4 + .4
        scene.render.resolution_x, scene.render.resolution_y = 1100, 800
        shoot(os.path.join(PREVIEW_DIR, key + "_close.png"), c + V((.6, -.8, .30)).normalized() * dist, c, 50)
        if args.extra_views:
            shoot(os.path.join(PREVIEW_DIR, key + "_side.png"), c + V((1, 0, .12)).normalized() * dist, c, 50)
            shoot(os.path.join(PREVIEW_DIR, key + "_top.png"), c + V((0, -.45, 1)).normalized() * dist, c, 50)
    # the roster as the game camera sees it: pitched 55 degrees down, all ten side by side plus two blocks of nine
    for o in objs.values():
        o.hide_render = False
    order = [k for k in UNITS if k in objs]
    x = 0.0
    spots = []
    for k in order:
        w = 1.9 if k not in ("squire", "rider", "charger", "outrider", "knight") else 2.8
        w = 6.0 if k in ("ram", "mangonel") else w
        spots.append((k, x + w / 2))
        x += w
    mid = x / 2
    yaw = rad(32)
    for k, px in spots:
        objs[k].location = (px - mid, 2.2, 0)
        objs[k].rotation_euler.z = yaw
    if "spearman" in objs and "swarm" in objs:
        for name, bx in (("spearman", -mid * .45), ("swarm", mid * .40)):
            for r in range(3):
                for c in range(3):
                    d = objs[name].copy()
                    sp = 1.15 if name == "spearman" else .85
                    d.location = (bx + (c - 1) * sp, -3.2 + r * sp, 0)
                    d.rotation_euler.z = yaw
                    scene.collection.objects.link(d)
    scene.render.resolution_x, scene.render.resolution_y = 1900, 760
    pitch = rad(55)
    loc = V((0, -cos(pitch), sin(pitch))) * (mid * 2 * 1.02 + 2)
    shoot(os.path.join(PREVIEW_DIR, "roster_above.png"), loc, V((0, 0, 0)), 38)
    for o in scene.objects:  # the same field seen from behind, as the player's own army is in the game
        if o.type == "MESH" and o is not ground:
            o.rotation_euler.z += pi
            o.location.x, o.location.y = -o.location.x, -o.location.y
    shoot(os.path.join(PREVIEW_DIR, "roster_above_back.png"), loc, V((0, 0, 0)), 38)


# ================================================================ the Dead's new units (phase 7)
def candle(m, base, h=.5, r=.04, flame=True):
    """A tallow candle standing at base, wax drips down its side and a sickly flame on the wick."""
    b = V(base)
    m.limb(b, b + V((0, 0, h)), r, r * .9, "bone", n=6)
    for a, f in ((0, .55), (2.4, .8), (4.4, .4)):
        p = b + V((r * .85 * cos(a), r * .85 * sin(a), h * f))
        m.limb(p, p - V((0, 0, .07)), .014, .006, "bone", n=3)
    if flame:
        with m.flame(b.z + h):
            m.blob(b + V((0, 0, h + .07)), (r * 1.1, r * 1.1, .085), "glow", n=5)


def rot_censer(m, c, r=.085):
    """A rusted censer ball (two halves with a band between) hanging at c."""
    c = V(c)
    m.blob(c, r, "rust", n=6, flat=.6)
    m.limb(c - V((r * 1.05, 0, 0)), c + V((r * 1.05, 0, 0)), .02, .02, "mud", n=4)
    m.limb(c + V((0, 0, r * .8)), c + V((0, 0, r * 1.3)), .03, .015, "rust", n=4)


@held
def shovel(m, hand, d, back=.5, front=1.1):
    """A grave-digger's spade: wood haft with a T grip, a flat rusted blade at the front end. Returns the blade tip."""
    d = V(d).normalized()
    a, b = V(hand) - d * back, V(hand) + d * front
    m.limb(a, b, .022, .02, "wood", n=6)
    m.limb(a - V((.09, 0, 0)), a + V((.09, 0, 0)), .02, .02, "wood", n=4)  # T grip
    m.limb(b - d * .06, b + d * .24, .095, .08, "rust", wide=(1, .16))
    m.limb(b + d * .24, b + d * .31, .08, 0, "rust", wide=(1, .16))
    return b + d * .31


@unit("ossuary_guard", "Ossuary Guard", "enemy")
def ossuary_guard(m):
    m.scale = FOOT
    # a dead sentinel in rusted mail with the ribs showing through, a skull under a pitted kettle, a bone-boss shield
    legs(m, trousers=("rot", "rot"), shin=("bone", "rust"), boots=("rust", "mud"), stance=.17, fy=(-.12, .11))
    torso(m, ["mail", "rust", "mail"], bulk=1.04)
    for i, z in enumerate((1.06, 1.15, 1.24)):  # ribs through a tear in the mail
        m.box((.03 - i * .01, -.125, z), (.20 - i * .02, .03, .035), "bone")
    skirt(m, "rust", 1.03, .70, .17, .125, n=6, flare=1.22, jit=(0, .09, .03, .12, .0, .08))
    tabard(m, "team", zt=1.46, zb=.58, w=.15)
    belt(m, "leather", w=.35, d=.24)
    m.limb((0, 0, 1.47), (0, 0, 1.56), .15, .12, "mail")
    head(m, 1.62, "bone")
    m.box((0, -.095, 1.59), (.10, .02, .03), "mud")  # eye sockets
    kettle(m, 1.67, 1.0, "rust", "rust")
    m.blob((.31, .0, 1.47), (.15, .13, .09), "rust", n=6)  # pauldron
    hand = arm(m, R, (-.27, -.20, 1.12), "mail", "bone", "rust", r=.054)
    sword(m, hand + V((0, .02, -.06)), V((0, -.45, .88)), blade=.78, mat_="rust")
    arm(m, L, (.25, -.26, 1.06), "mail", "rot", "bone", r=.054)
    shield_heater(m, (.29, -.34, 1.02), w=.28, h=.44, rim="rust")
    with m.carry(V((.25, -.26, 1.06))):
        m.blob((.29, -.40, 1.10), (.055, .04, .065), "bone", n=5)  # a skull nailed to the shield face


@unit("gravebow", "Gravebow", "enemy")
def gravebow(m):
    m.scale = FOOT
    # a long-dead archer: a rag-wrapped skeleton in a mail coif with a tall bone-limbed bow and a quiver of grave-feathered arrows
    legs(m, trousers=("cloth_dark", "rot"), shin=("bone", "cloth_dark"), boots=("mud", "leather"), stance=.16, fy=(-.11, .11), r=.066)
    torso(m, ["leather", "mail", "rot"], bulk=.95)
    skirt(m, "cloth_dark", 1.02, .66, .15, .11, n=6, flare=1.25, jit=(0, .1, .02, .14, .05, .0))
    skirt(m, "team", 1.52, 1.22, .17, .12, flare=1.6, mud=None, jit=(0, .1, .03, .12, .05, .09, .02, .07))  # mantle
    belt(m, "cloth_dark", w=.31, d=.21)
    m.limb((0, 0, 1.44), (0, 0, 1.58), .16, .12, "mail", n=6)  # coif
    head(m, 1.62, "bone")
    m.box((0, -.095, 1.59), (.10, .02, .03), "mud")
    cap(m, 1.69, "mail", .95)
    quiver(m, (.12, .18, .78), (-.12, .19, 1.40), r=.06, arrows=5)
    with m.gear("far"):
        archer_arms(m, ("leather", "bone", "bone"), ("leather", "bone", "bone"), h=1.80, bulge=.28, mat_="bone", r=.046)
    m.blob((.14, -.15, .98), (.05, .045, .06), "bone", n=5)  # trophy skull on the belt
    side_arm(m, short_sword("rust"), "leather", "bone", "bone", r=.046)


@unit("barrow_rider", "Barrow Rider", "enemy")
def barrow_rider(m):
    # a dead knight on a rotting warhorse: rust plate and ragged barding, a bone-antlered great helm, a pennoned lance
    horse(m, "flesh_dead", mane="cloth_dark", barrel_mats=["flesh_dead", "bone", "flesh_dead", "bone"])
    barrel_cloth(m, "team", .90, -.62, k=1.14, steps=7, drops=(.05, .22, .08, .27, .12, .20, .06))
    with neck(m):
        m.limb((0, -1.10, 1.70), (0, -1.55, 1.50), .125, .075, "rust", n=4, wide=(.95, 1.0))  # chanfron
        m.box((0, -.80, 1.76), (.20, .28, .10), "rust", rot=(-.5, 0, 0))                       # crinet plate
        for sx in (L, R):  # horse horns
            m.limb((sx * .07, -1.08, 1.90), (sx * .18, -1.12, 2.12), .035, 0, "bone", n=3)
    m.box((0, .08, 1.55), (.36, .52, .10), "leather")
    with m.at((0, 0, .70)):
        seat(m, sx_leg=.39, foot_y=-.06, trousers="rot", boots="rust")
        torso(m, ["mail", "rust", "rust"], bulk=1.12, d=.13)
        for i, z in enumerate((1.12, 1.20)):  # ribs through the plate
            m.box((0, -.135, z), (.18, .03, .035), "bone")
        skirt(m, "rust", 1.04, .74, .18, .13, flare=1.30)
        tabard(m, "team", zt=1.46, zb=.78, w=.17)
        belt(m, "leather", w=.36, d=.25)
        m.limb((0, 0, 1.47), (0, 0, 1.58), .17, .13, "rust", n=6)
        head(m, 1.62, "bone")
        m.lathe([(.14, -.10), (.15, .08), (.125, .15), (0, .19)], 6, "rust", X((0, -.01, 1.64)))  # great helm
        m.box((0, -.15, 1.64), (.16, .02, .028), "mud")
        m.box((0, -.15, 1.58), (.03, .02, .12), "rust")
        for sx in (L, R):  # antler crest
            m.limb((sx * .08, 0, 1.80), (sx * .22, -.02, 2.02), .03, .018, "bone", n=3)
            m.limb((sx * .15, -.01, 1.92), (sx * .27, -.04, 1.98), .02, 0, "bone", n=3)
        m.blob((.35, 0, 1.47), (.17, .15, .11), "rust", n=6)
        arm(m, L, (.30, -.28, 1.20), "rust", "rust", "bone", r=.056)
        shield_heater(m, (.34, -.37, 1.14), w=.21, h=.32, yaw=-.35, rim="rust")
        hand = arm(m, R, (-.27, -.28, 1.20), "rust", "rust", "bone", r=.056)
        tip = polearm(m, hand, V((0, -.97, .10)), back=.8, front=2.9, head="spear")
        with m.carry(hand):
            m.plate([(0, .05), (.30, .14), (.20, .04), (.52, -.04), (.30, -.10), (0, -.05)], .02, "team", X(tip + V((0, .12, 0))) @ RZ)


@unit("corpse_candle", "Corpse-Candle", "enemy")
def corpse_candle(m):
    m.scale = FOOT * .97
    # a gaunt shrouded corpse crowned with guttering candles, raising a tall pole that carries a brazier of grave-fire
    n = 8
    jit = (0, .10, .03, .16, .05, .12, .0, .08)
    bot = [p + V((0, 0, jit[i])) for i, p in enumerate(ring(0, .02, .0, .30, .26, n))]
    mid = ring(0, .02, .14, .27, .23, n)
    top = ring(0, .0, .85, .15, .11, n)
    sh = ring(0, -.04, 1.28, .19, .12, n)
    nk = ring(0, -.10, 1.44, .08, .07, n)
    m.loft([bot, mid, top, sh, nk], ["mud", "padded", "padded", "padded"])
    m.box((0, -.13, .95), (.13, .02, .80), "team", rot=(.08, 0, 0))  # sash panel
    m.limb((-.15, -.13, 1.40), (.17, -.12, .98), .04, .04, "team", wide=(1, .4))
    skirt(m, "team", 1.42, 1.12, .19, .13, cy=-.04, n=8, flare=1.5, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))
    head(m, 1.62, "bone")
    m.box((0, -.105, 1.60), (.11, .02, .035), "mud")
    m.limb((0, -.10, 1.54), (0, -.10, 1.50), .05, .04, "bone", n=4)  # jaw
    for a in range(5):  # a crown of candles
        ca = a * 2 * pi / 5 + .3
        candle(m, (.10 * cos(ca), -.01 + .10 * sin(ca), 1.68), h=.15 + (a % 2) * .05, r=.022)
    # right hand low on the pole, left raised high; the brazier burns above
    hr, hl = V((-.18, -.36, 1.10)), V((.20, -.40, 1.46))
    arm(m, R, hr, "padded", "bone", "bone", r=.045, hint=(-.5, .4, -1))
    arm(m, L, hl, "padded", "bone", "bone", r=.045, hint=(.5, .4, -1))
    with m.carry(hr):
        pt = V((-.18, -.38, 2.35))
        m.limb(V((-.18, -.34, 0.0)), pt, .028, .024, "wood", n=6)
        m.lathe([(.06, 0), (.15, .08), (.17, .14), (.14, .15)], 8, "rust", X(pt - V((0, 0, .06))))  # bowl
        with m.flame(pt.z):
            m.blob(pt + V((0, 0, .16)), (.10, .10, .17), "glow", n=6)
        for a in (0, 2.1, 4.2):
            m.limb(pt + V((.09 * cos(a), .09 * sin(a), .10)), pt + V((.15 * cos(a), .15 * sin(a), .28)), .02, 0, "rust", n=3)
    m.blob((.13, -.11, .90), (.05, .045, .055), "bone", n=5)  # skull on the belt


@unit("rot_cantor", "Rot Cantor", "enemy")
def rot_cantor(m):
    m.scale = FOOT
    # a stooped chanting corpse-priest: a tall bone mitre, a swinging censer of rot, a bound book of curses
    n = 8
    jit = (0, .10, .03, .16, .05, .12, .0, .08)
    bot = [p + V((0, 0, jit[i])) for i, p in enumerate(ring(0, .02, .0, .31, .27, n))]
    mid = ring(0, .02, .14, .28, .24, n)
    top = ring(0, .0, .85, .18, .14, n)
    sh = ring(0, -.10, 1.28, .22, .14, n)
    nk = ring(0, -.18, 1.40, .09, .08, n)
    m.loft([bot, mid, top, sh, nk], ["mud", "cloth", "rot", "cloth"])
    m.box((0, -.15, .98), (.15, .02, .82), "team", rot=(.1, 0, 0))
    skirt(m, "team", 1.41, 1.04, .21, .15, cy=-.10, n=8, flare=1.55, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))
    head(m, 1.58, "bone")
    m.box((0, -.118, 1.56), (.11, .02, .035), "mud")
    m.blob((0, -.112, 1.505), (.05, .015, .03), "mud", n=4)  # open mouth, chanting
    m.lathe([(.13, 0), (.12, .10), (.075, .30), (.03, .46), (0, .50)], 6, "bone", X((0, -.14, 1.66), (-.2, 0, 0)))  # tall mitre
    m.box((0, -.205, 1.76), (.07, .02, .16), "team", rot=(-.2, 0, 0))
    # right arm swings the censer on its chain, a green reek rising from it
    hr = V((-.30, -.40, 1.28))
    arm(m, R, hr, "cloth", "bone", "bone", r=.05, hint=(-.5, .4, -1))
    cc = V((-.34, -.46, .66))
    with m.carry(hr):
        m.limb(hr, cc + V((0, 0, .10)), .008, .008, "mud", n=3)
        rot_censer(m, cc)
        for i, (dx, dz, rr) in enumerate(((0, .18, .06), (.03, .30, .07), (-.02, .43, .08))):
            m.blob(cc + V((dx, 0, dz)), rr, "rot", n=5)
    # left hand holds the book
    hl = V((.24, -.38, 1.12))
    arm(m, L, hl, "cloth", "rot", "bone", r=.05, hint=(.5, .4, -1))
    with m.carry(hl):
        m.box(hl + V((0, -.06, .08)), (.22, .05, .28), "leather", rot=(.25, 0, 0))
        m.box(hl + V((0, -.087, .08)), (.19, .015, .25), "bone", rot=(.25, 0, 0))
        m.box(hl + V((0, -.095, .08)), (.07, .012, .07), "glow", rot=(.25, 0, 0))


@unit("gravedigger", "Gravedigger", "enemy")
def gravedigger(m):
    m.scale = FOOT * .93
    # a bent labourer risen from his own work: filthy smock, a sack of bones on the back, a rusted spade in both fists
    legs(m, trousers=("cloth_dark", "mud"), shin=("cloth_dark", "rot"), boots=("mud", "leather"), stance=.15, fy=(-.10, .10), r=.068)
    torso(m, ["cloth", "cloth", "team"], bulk=.98)  # a rag-team yoke over a dirty smock
    belt(m, "leather", w=.31, d=.21)
    skirt(m, "team", 1.00, .56, .15, .11, flare=1.25, jit=(0, .08, .02, .06, .1, .01, .05, .09))  # apron
    head(m, 1.60, "flesh_dead")
    m.lathe([(.15, -.02), (.12, .06), (.08, .10)], 6, "cloth_dark", X((0, -.04, 1.64), (-.25, 0, 0)))  # floppy cap
    m.limb((0, -.02, 1.69), (0, -.14, 1.66), .05, 0, "cloth_dark", n=4)
    m.blob((0, .20, 1.14), (.17, .13, .20), "cloth", n=6)  # sack of bones
    m.limb((.0, .20, 1.34), (.0, .21, 1.40), .06, .03, "mud", n=4)
    m.limb((-.1, .16, 1.28), (.1, -.1, 1.2), .012, .012, "leather", n=3)
    m.limb((0, .20, 1.30), (.07, .24, 1.42), .02, 0, "bone", n=3)
    with wield(m, "pole", ("cloth_dark", "flesh_dead", "flesh_dead"), ("cloth_dark", "bone", "flesh_dead"), r=.05) as (g, d, edge):
        shovel(m, g, d, back=.30, front=.85)


# ---------------- The Dead's tier 3 troops, second choices and the bone catapult (phase 8 Part 2 Task 3)
@unit("bone_spear", "Bone Spear", "enemy")
def bone_spear(m):
    m.scale = FOOT
    # the Dead's braced foot: rag-wrapped bones, a rusted kettle, a long bone-tipped spear and a small bone shield
    legs(m, trousers=("rot", "cloth_dark"), shin=("bone", "rot"), boots=("mud", "leather"), stance=.17, fy=(-.12, .11), r=.07)
    torso(m, ["rot", "leather", "rot"], bulk=1.0)
    for i, z in enumerate((1.08, 1.18, 1.28)):  # ribs through the rags
        m.box((0, -.12, z), (.20 - i * .02, .03, .035), "bone")
    skirt(m, "cloth_dark", 1.02, .66, .16, .12, n=6, flare=1.22, jit=(0, .09, .03, .12, .0, .08))
    tabard(m, "team", zt=1.46, zb=.60, w=.15)
    belt(m, "leather", w=.33, d=.23)
    m.limb((0, 0, 1.47), (0, 0, 1.56), .15, .12, "rot")
    head(m, 1.62, "bone")
    m.box((0, -.095, 1.59), (.10, .02, .03), "mud")
    kettle(m, 1.67, .95, "rot", "rust")
    m.blob((-.31, 0, 1.47), (.13, .12, .08), "rust", n=6)  # right pauldron only (the left hand has the shield)
    with wield(m, "spear", ("rot", "bone", "rust"), r=.054) as (g, d, edge):
        polearm(m, g, d, back=.75, front=2.05, head="spear")
    arm(m, L, (.25, -.26, 1.06), "rot", "bone", "bone", r=.054)
    shield_heater(m, (.29, -.34, 1.02), w=.22, h=.34, rim="rust")


@unit("deathless_guard", "Deathless Guard", "enemy")
def deathless_guard(m):
    m.scale = FOOT * 1.04
    # the Dead's heavy foot: rusted plate over bone, a bone spike a pauldron, a heavy helm and a great notched blade
    legs(m, trousers=("rot", "rot"), shin=("rust", "rust"), boots=("rust", "mud"), stance=.18, fy=(-.13, .11), r=.08)
    torso(m, ["rust", "rust", "steel"], bulk=1.16, d=.135)
    for i, z in enumerate((1.08, 1.16, 1.24)):  # ribs showing through the breastplate
        m.limb((-.12, -.14, z), (.12, -.14, z), .014, .014, "bone", n=3)
    skirt(m, "rust", 1.03, .68, .18, .13, n=6, flare=1.22, jit=(0, .06, .02, .08, .0, .05))
    tabard(m, "team", zt=1.47, zb=.54, w=.17)
    belt(m, "leather", w=.40, d=.26)
    m.limb((0, 0, 1.47), (0, 0, 1.58), .18, .14, "rust", n=6)
    head(m, 1.62, "bone")
    m.box((0, -.095, 1.59), (.10, .02, .03), "mud")
    m.lathe([(.15, -.08), (.16, .05), (.13, .13), (0, .18)], 6, "rust", X((0, -.01, 1.64)))  # heavy helm
    m.box((0, -.147, 1.62), (.14, .02, .03), "glow")  # a slit of grave light
    for sx in (L, R):
        m.blob((sx * .34, 0, 1.47), (.16, .14, .10), "rust", n=6)
        m.limb((sx * .38, 0, 1.54), (sx * .44, 0, 1.76), .045, 0, "bone", n=4)  # a bone spike each side
    hand = arm(m, R, (-.27, -.24, 1.16), "rust", "rust", "bone", r=.058)
    sword(m, hand + V((0, .02, -.05)), V((0, -.5, .86)), blade=.82, mat_="rust")
    arm(m, L, (.26, -.30, 1.08), "rust", "bone", "bone", r=.058)
    shield_heater(m, (.32, -.40, 1.06), w=.30, h=.46, rim="rust")
    with m.carry(V((.26, -.30, 1.08))):
        m.blob((.32, -.46, 1.14), (.06, .045, .07), "bone", n=5)  # a skull nailed to the shield face


@unit("bone_crossbow", "Bone Crossbow", "enemy")
def bone_crossbow(m):
    m.scale = FOOT
    # the Dead's flat shooter: a shrouded skeleton, a bolt case on the hip, a bone-stocked crossbow at the shoulder
    legs(m, trousers=("cloth_dark", "rot"), shin=("bone", "cloth_dark"), boots=("mud", "leather"), stance=.16, fy=(-.11, .11), r=.066)
    torso(m, ["leather", "mail", "rot"], bulk=.96)
    skirt(m, "cloth_dark", 1.02, .66, .15, .11, n=6, flare=1.25, jit=(0, .1, .02, .14, .05, .0))
    skirt(m, "team", 1.52, 1.24, .17, .12, flare=1.5, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))  # mantle
    belt(m, "cloth_dark", w=.31, d=.21)
    m.limb((0, 0, 1.44), (0, 0, 1.58), .16, .12, "mail", n=6)  # coif
    head(m, 1.62, "bone")
    m.box((0, -.095, 1.59), (.10, .02, .03), "mud")
    cap(m, 1.69, "rot", .95)
    quiver(m, (.20, .14, .78), (.14, .10, 1.12), r=.065, arrows=3, mat_="bone")  # bolt case on the hip
    with m.gear("far"):
        with wield(m, "crossbow", ("rot", "bone", "bone"), ("rot", "bone", "bone"), r=.05) as (g, d, edge):
            crossbow(m, g + V((0, .22, .05)), d)
        spare(m, g + d * .26, .42, r=.012)
    m.blob((.14, -.15, .98), (.05, .045, .06), "bone", n=5)  # trophy skull on the belt
    side_arm(m, short_axe, "rot", "bone", "bone")


@unit("wight_archer", "Wight Archer", "enemy")
def wight_archer(m):
    m.scale = FOOT * 1.03
    # the Dead's master archer: a tall wight in a hooded coif, a bone longbow and a full quiver of grave arrows
    legs(m, trousers=("cloth_dark", "rot"), shin=("rust", "cloth_dark"), boots=("rust", "leather"), stance=.17, fy=(-.12, .11), r=.07)
    torso(m, ["rust", "mail", "rot"], bulk=1.0)
    skirt(m, "cloth_dark", 1.02, .64, .16, .12, n=6, flare=1.25, jit=(0, .1, .02, .14, .05, .0))
    skirt(m, "team", 1.54, 1.20, .18, .13, flare=1.6, mud=None, jit=(0, .1, .03, .12, .05, .09, .02, .07))  # mantle
    belt(m, "cloth_dark", w=.33, d=.22)
    m.limb((0, 0, 1.44), (0, 0, 1.58), .17, .13, "mail", n=6)
    head(m, 1.62, "bone")
    m.box((0, -.095, 1.59), (.10, .02, .03), "mud")
    hood(m, "cloth_dark", 1.62)
    quiver(m, (.12, .20, .78), (-.12, .21, 1.40), r=.065, arrows=6)
    with m.gear("far"):
        archer_arms(m, ("leather", "bone", "bone"), ("leather", "bone", "bone"), h=1.9, bulge=.30, mat_="bone")
    m.blob((.14, -.15, .98), (.05, .045, .06), "bone", n=5)
    side_arm(m, short_sword("rust", .62), "leather", "bone", "bone", r=.048)


@unit("ghoul_hound", "Ghoul Hound", "enemy")
def ghoul_hound(m):
    # the Dead's fast hound: a gaunt dog, bone showing through rotting hide, a bone-ribbed spine and bared teeth
    B = HOUND_BODY
    m.loft([ring_xz(y, zc, rx, rz, 6) for y, zc, rx, rz in B], ["flesh_dead", "bone", "flesh_dead", "rot", "flesh_dead"])
    rings = [ring_xz(y, zc + .03, rx * 1.16, rz * .95, 8) for y, zc, rx, rz in B[1:5]]
    m.loft(rings, ["team"] * 3)  # the war-coat, over the back and flanks
    m.limb((0, -.42, .80), (0, -.74, .98), .13, .09, "flesh_dead", n=6, wide=(.9, 1.1))  # neck
    m.blob((0, -.78, .99), (.085, .11, .09), "bone", n=6)  # skull
    m.limb((0, -.82, .98), (0, -1.06, .90), .06, .042, "bone", n=4)  # snout
    m.limb((0, -.86, .90), (0, -1.04, .84), .04, .03, "rot", n=4, wide=(1, .8))  # lower jaw, hanging open
    for sx in (L, R):
        m.limb((sx * .035, -1.00, .91), (sx * .035, -1.02, .86), .012, 0, "bone", n=3)  # fangs
        m.limb((sx * .07, -.76, 1.04), (sx * .12, -.72, 1.19), .035, 0, "flesh_dead", n=3)  # ears
    for i, y in enumerate(HOUND_SPINE):  # a bone-ribbed spine
        z = hound_back(y)
        m.limb((0, y, z - .03), (0, y + .06, z + .11 + (i % 2) * .06), .03, 0, "bone", n=3)
    for i, (fx, fy, fz) in enumerate(HOUND_STAND):
        front = i < 2
        hip = V((fx * 1.1, -.36 if front else .60, .56))
        kn, ft = ik(hip, V((fx, fy, fz)), .30, .32, (0, -.6 if front else 1, 0))
        with m.part(MOUNT_FL + i, hip):
            m.limb(hip, kn, .065 if front else .075, .042, "flesh_dead")
            m.limb(kn, ft, .04, .03, "rot")
            m.limb(ft, ft + V((0, -.07, -.05)), .035, 0, "bone", n=3)  # paw and claws
    m.limb((0, .66, .74), (0, .98, .80), .04, .025, "bone", n=4)  # bare tail bones
    m.limb((0, .98, .80), (0, 1.18, .98), .025, 0, "bone", n=4)


@unit("doom_rider", "Doom Rider", "enemy")
def doom_rider(m):
    # the Dead's heavy horse: a barrow lord on a horned warhorse, rust plate, ragged barding and a pennoned lance
    horse(m, "flesh_dead", mane="cloth_dark", barrel_mats=["flesh_dead", "bone", "flesh_dead", "bone"])
    barrel_cloth(m, "team", .92, -.66, k=1.16, steps=7, drops=(.05, .22, .08, .27, .12, .20, .06))
    with neck(m):
        m.limb((0, -1.10, 1.72), (0, -1.58, 1.50), .13, .08, "rust", n=4, wide=(.95, 1.0))  # chanfron
        m.box((0, -.80, 1.78), (.21, .28, .11), "rust", rot=(-.5, 0, 0))                      # crinet plate
        for sx in (L, R):  # long bone horns
            m.limb((sx * .07, -1.08, 1.92), (sx * .24, -1.14, 2.20), .045, .03, "bone", n=3)
            m.limb((sx * .24, -1.14, 2.20), (sx * .20, -1.26, 2.40), .03, 0, "bone", n=3)
    m.box((0, .08, 1.55), (.39, .52, .10), "leather")
    with m.at((0, 0, .70)):
        seat(m, sx_leg=.40, foot_y=-.06, trousers="rot", boots="rust")
        torso(m, ["rust", "rust", "steel"], bulk=1.2, d=.14)
        for i, z in enumerate((1.10, 1.18, 1.26)):  # ribs through the plate
            m.limb((-.12, -.14, z), (.12, -.14, z), .014, .014, "bone", n=3)
        skirt(m, "rust", 1.05, .72, .19, .14, flare=1.30)
        tabard(m, "team", zt=1.47, zb=.76, w=.18)
        belt(m, "leather", w=.40, d=.27)
        m.limb((0, 0, 1.47), (0, 0, 1.60), .19, .15, "rust", n=6)
        head(m, 1.62, "bone")
        m.lathe([(.15, -.08), (.16, .06), (.13, .15), (0, .20)], 6, "rust", X((0, -.01, 1.65)))  # great helm
        m.box((0, -.147, 1.65), (.16, .02, .03), "glow")
        for sx in (L, R):  # antler crest
            m.limb((sx * .09, 0, 1.82), (sx * .26, -.02, 2.06), .035, .022, "bone", n=3)
            m.limb((sx * .18, -.01, 1.96), (sx * .32, -.05, 2.02), .022, 0, "bone", n=3)
        for sx in (L, R):
            m.blob((sx * .36, 0, 1.47), (.18, .16, .12), "rust", n=6)
        arm(m, L, (.30, -.28, 1.20), "rust", "rust", "bone", r=.058)
        shield_heater(m, (.34, -.37, 1.14), w=.22, h=.34, yaw=-.35, rim="rust")
        hand = arm(m, R, (-.27, -.28, 1.20), "rust", "rust", "bone", r=.058)
        tip = polearm(m, hand, V((0, -.97, .10)), back=.8, front=3.0, head="spear")
        with m.carry(hand):
            m.plate([(0, .05), (.32, .15), (.22, .04), (.56, -.05), (.32, -.11), (0, -.05)], .02, "team", X(tip + V((0, .12, 0))) @ RZ)


@unit("bone_catapult", "Bone Catapult", "enemy")
def bone_catapult(m):
    # the Dead's stone-thrower: a bone-braced frame on four wheels, an arm laid back with a skull in its cup, a crew of two
    for sx in (L, R):
        m.box((sx * .78, .30, .66), (.20, 3.8, .22), "bone")                 # side beams
        for y in (-1.2, 1.5):
            wheel(m, (sx * 1.00, y, .46))
            m.limb((0, y, .46), (sx * 1.00, y, .46), .05, .05, "wood", n=5)  # its half of the axle
        m.limb((sx * .78, -.75, .70), (sx * .52, -.55, 2.15), .09, .08, "bone", n=4)  # uprights
        m.limb((sx * .78, .45, .70), (sx * .60, -.45, 1.85), .07, .06, "bone", n=4)   # braces
        m.box((sx * .78, .85, .95), (.26, .34, .40), "wood")                 # skein housings
    for y in (-1.2, 1.5):
        m.limb((-1.0, y, .46), (1.0, y, .46), .05, .05, "rust", n=6)         # axles
    for y in (-1.6, -.4, .85, 2.05):
        m.box((0, y, .70), (1.5, .16, .14), "bone")                          # cross beams
    m.box((0, -.55, 2.18), (1.25, .22, .22), "bone")                          # stop beam ...
    m.box((0, -.42, 2.12), (1.0, .14, .30), "team")                           # ... and its padding
    m.limb((-.66, .85, .95), (.66, .85, .95), .16, .16, "leather", n=6)       # the twisted rope skein
    for x in (-.4, 0.0, .4):
        m.limb((x, .79, .95), (x, .91, .95), .175, .175, "rust", n=6)         # iron bands on it
    with m.part(ENGINE_ARM, (0, .85, .95)):                                   # the arm swings round the skein
        m.limb((0, .85, .95), (0, 2.55, 1.30), .10, .07, "bone", n=5)         # the arm, laid back
        m.blob((0, 2.70, 1.38), (.26, .26, .12), "leather", n=6)              # the cup ...
        with m.loose(LOAD):
            m.blob((0, 2.70, 1.52), .19, "bone", n=6)                         # ... and a skull for its stone
            m.blob((0, 2.66, 1.55), (.05, .05, .05), "mud", n=5)
    m.limb((-.78, 2.05, .95), (.78, 2.05, .95), .09, .09, "bone", n=6)        # windlass
    for sx in (L, R):
        m.box((sx * .86, 2.05, .95), (.06, .06, .55), "bone")                 # its handles
    m.limb((0, 2.05, .95), (0, 2.55, 1.28), .015, .015, "cloth", n=3)         # the pull rope
    for sx in (L, R):  # a handspike through the windlass, in both of a man's hands
        m.limb((sx * .78, 2.05, .95), (sx * 1.44, 2.05, 1.07), .03, .025, "bone", n=4)
    ram_crew(m, (-1.12, 2.45, 0))
    ram_crew(m, (1.12, 2.45, 0))


# ---------------- The Cult (phase 7 Task 13c)
# Sallow robes, ash and fire, penitent chains. Everything lives in this block: the palette entries, the emissive
# hook for "ember", the helpers (all named cult_*) and the 14 models. The Cult is drawn as "enemy" art like the Dead.
PALETTE.update({
    "sallow": ("#a39650", 1.0, 0.0),       # sickly yellow-ochre wool, the Covenant's robe
    "sallow_dark": ("#6b6235", 1.0, 0.0),  # the same, soot-stained
    "ash": ("#9b9791", 1.0, 0.0),          # grey ash, plate rubbed with it
    "char": ("#2b2623", 0.9, 0.1),         # burnt black cloth and iron
    "ember": ("#ff6a1c", 0.5, 0.0),        # fire (emissive in the previews)
    "ember_hot": ("#ffc23a", 0.5, 0.0),    # the white-yellow heart of a flame
    "demon": ("#7a3022", 0.9, 0.0),        # scorched red-brown demon hide
    "horror": ("#6a5362", 0.9, 0.0),       # bruise-purple hide of the Bound Horror
})
_mat_plain = mat


def mat(name):
    fresh = name not in _mats
    m = _mat_plain(name)
    if fresh and name in ("ember", "ember_hot"):
        for n in m.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                n.inputs["Emission Color"].default_value = (*lin(PALETTE[name][0]), 1.0)
                n.inputs["Emission Strength"].default_value = 3.0
    return m


def cult_flame(m, c, h=.30, r=.07):
    """A small flame standing at c: an orange cone with a yellow heart."""
    c = V(c)
    with m.flame(c.z):
        m.lathe([(0, -.02), (r, 0), (r * .8, h * .35), (r * .4, h * .7), (0, h)], 5, "ember", X(c))
        m.lathe([(r * .5, 0), (r * .35, h * .3), (0, h * .62)], 5, "ember_hot", X(c + V((0, 0, .01))))


def cult_chain(m, a, b, sag=.10, n=7, r=.012, mat_="steel"):
    """A chain hanging between a and b: short links along a sagging curve."""
    a, b = V(a), V(b)
    pts = [a + (b - a) * (i / n) - V((0, 0, sag * 4 * (i / n) * (1 - i / n))) for i in range(n + 1)]
    for i, (p, q) in enumerate(zip(pts, pts[1:])):  # flat links turned in turn, or it reads as a rod
        m.limb(p, q, r * 1.5, r * 1.5, mat_, n=4, wide=(1, .4) if i % 2 else (.4, 1))


def cult_robe(m, robe="sallow", hem=.30, waist=.15, sh=.20, stoop=0.0, hemmat="ash", n=8, top=1.42):
    """A long robe with a ragged hem and an ash-stained band, shoulders pitched forward by `stoop`."""
    jit = (0, .10, .03, .16, .05, .12, .0, .08)
    bot = [p + V((0, 0, jit[i % len(jit)])) for i, p in enumerate(ring(0, .02, 0, hem, hem * .86, n))]
    mid = ring(0, .02, .16, hem * .9, hem * .78, n)
    m.loft([bot, mid, ring(0, -stoop * .2, .85, waist, waist * .75, n), ring(0, -stoop * .6, 1.28, sh, sh * .62, n),
            ring(0, -stoop, top, .09, .08, n)], [hemmat, robe, robe, robe])


def cult_staff(m, base, top, mat_="wood", r=.026):
    m.limb(base, top, r, r * .8, mat_, n=6)


def cult_brazier(m, top, s=1.0):
    """An iron fire-bowl on three claws, burning, with its centre at `top`."""
    t = V(top)
    m.lathe([(.05 * s, -.12 * s), (.15 * s, -.04 * s), (.19 * s, .03 * s), (.16 * s, .04 * s)], 8, "rust", X(t))
    for a in (0, 2.1, 4.2):
        p = V((.17 * s * cos(a), .17 * s * sin(a), 0))
        m.limb(t + p * .8 + V((0, 0, .02 * s)), t + p * 1.25 + V((0, 0, .22 * s)), .022 * s, .01 * s, "rust", n=3)
    cult_flame(m, t + V((0, 0, .03 * s)), h=.46 * s, r=.15 * s)
    cult_flame(m, t + V((.08 * s, .04 * s, .03 * s)), h=.30 * s, r=.08 * s)


@held
def cult_torch(m, hand, d, length=.55):
    """A torch held in the fist along d: wood, a pitch-black wrapped head and a flame."""
    g, d = V(hand), V(d).normalized()
    m.limb(g - d * .12, g + d * length, .022, .02, "wood", n=5)
    top = g + d * length
    m.limb(top - d * .04, top + d * .13, .045, .06, "char", n=5)
    cult_flame(m, top + d * .12, h=.34, r=.075)


def cult_spikeball(m, c, r=.085):
    c = V(c)
    m.blob(c, r, "steel", n=6, flat=.8)
    for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
        m.limb(c + V(d) * r * .8, c + V(d) * r * 1.9, .028, 0, "rust", n=3)


def cult_horns(m, c, sx_out=.12, up=.30, r=.035, mat_="bone"):
    """A pair of horns curving up and out from c."""
    c = V(c)
    for sx in (L, R):
        a = c + V((sx * .05, 0, 0))
        b = c + V((sx * sx_out, .0, up * .5))
        t = c + V((sx * sx_out * 1.4, -.03, up))
        m.limb(a, b, r, r * .7, mat_, n=4)
        m.limb(b, t, r * .7, 0, mat_, n=4)


def cult_ring(m, r=.55, bars=6, mat_="char"):
    """A summoning circle on the ground: a low iron ring with lit rune bars, seen from above like a coin."""
    seg = 16
    for i in range(seg):  # boxes along the circle (a lathe would close the middle with a disc)
        a = (i + .5) * 2 * pi / seg
        m.box(V(((r - .035) * cos(a), (r - .035) * sin(a), .011)), (2 * pi * r / seg * 1.05, .07, .022), mat_, rot=(0, 0, a + pi / 2))
    for i in range(bars):
        a = i * 2 * pi / bars
        c = V(((r - .035) * cos(a), (r - .035) * sin(a), .024))
        m.box(c, (.035, .06, .012), "ember", rot=(0, 0, a + pi / 2))


# ---------------------------------------------------------------- the foot
@unit("zealot", "Zealot", "enemy")
def zealot(m):
    m.scale = FOOT
    # a frenzied levy in a sallow smock to the shin, a burlap hood, a war axe and a torch, a team sash across the chest
    legs(m, trousers=("sallow_dark", "sallow"), boots=("cloth_dark", "mud"), stance=.16, fy=(-.11, .11), r=.066)
    torso(m, ["sallow", "sallow", "sallow"], bulk=.98)
    skirt(m, "sallow", 1.02, .46, .16, .12, flare=1.3, jit=(0, .09, .02, .13, .04, .10, .01, .07))
    belt(m, "leather", w=.31, d=.21)
    m.limb((.17, -.12, 1.43), (-.14, -.13, .99), .045, .045, "team", wide=(1.2, .35))
    skirt(m, "team", 1.52, 1.28, .17, .12, flare=1.55, mud=None, jit=(0, .06, .02, .09, .0, .05, .08, .03))
    head(m, 1.60)
    hood(m, "sallow_dark", 1.61)
    m.box((0, -.105, 1.60), (.13, .02, .03), "mud")  # eye slit
    hand = arm(m, R, (-.28, -.20, 1.14), "sallow", "bone", "skin", r=.05)
    war_axe(m, hand)
    hl = arm(m, L, (.27, -.32, 1.34), "sallow", "bone", "skin", r=.05, hint=(.5, .2, -1))
    with m.carry(hl):
        cult_torch(m, hl, V((0, -.10, 1)), length=.50)


@unit("flagellant", "Flagellant", "enemy")
def flagellant(m):
    m.scale = FOOT
    # half naked and scarred, chains wound round the chest, a spiked flail on a chain; a team rag round the hips and head
    legs(m, trousers=("sallow_dark", "sallow_dark"), boots=("mud", "cloth_dark"), stance=.17, fy=(-.12, .11), r=.07)
    torso(m, ["sallow_dark", "skin", "skin"], bulk=1.02)
    for z, a in ((1.18, .2), (1.30, -.2), (1.40, .15)):  # scars
        m.box((0, -.125, z), (.24, .02, .02), "demon", rot=(0, a, 0))
    cult_chain(m, (.18, -.128, 1.44), (-.16, -.14, 1.04), sag=.0, n=5, r=.016)
    cult_chain(m, (-.18, -.128, 1.44), (.16, -.14, 1.04), sag=.0, n=5, r=.016)
    belt(m, "steel", w=.34, d=.23)
    skirt(m, "team", 1.00, .52, .16, .12, flare=1.35, jit=(0, .10, .03, .15, .05, .12, .0, .08))  # loincloth
    skirt(m, "team", 1.54, 1.34, .16, .11, flare=1.5, mud=None, jit=(0, .05, .02, .08, .0, .04, .06, .02))
    head(m, 1.60)
    m.lathe([(.12, -.03), (.125, .03), (.08, .09), (0, .11)], 6, "team", X((0, -.01, 1.65)))  # headcloth
    m.limb((0, .10, 1.68), (0, .26, 1.45), .05, 0, "team", n=4)
    m.limb((0, -.01, 1.62), (0, -.01, 1.72), .12, .10, "steel", n=6)  # spiked iron band
    for a in range(5):
        m.limb((.11 * cos(a * 1.26), -.01 + .11 * sin(a * 1.26), 1.70), (.15 * cos(a * 1.26), -.01 + .15 * sin(a * 1.26), 1.80), .015, 0, "rust", n=3)
    with wield(m, "flail", ("skin", "skin", "steel")) as (g, d, edge):
        m.limb(g - d * .10, g + d * .32, .022, .020, "wood", n=5)
        m.limb(g + d * .29, g + d * .34, .028, .028, "rust", n=5)
        tip = g + d * .33
        m.shoulder = g.x  # the ball knows its fist by the pivot and this
        with m.loose(BALL), m.swing(tip):  # hangs from the end of the handle, swings about it
            cult_chain(m, tip, tip - V((0, 0, .34)), sag=.0, n=5, r=.012)
            cult_spikeball(m, tip - V((0, 0, .40)))
        m.shoulder = 0.0
    arm(m, L, (.30, -.22, 1.12), "skin", "steel", "steel", r=.052, hint=(.5, .2, -1))
    with m.carry(V((.30, -.22, 1.12))):
        cult_chain(m, (.30, -.23, 1.11), (.34, -.14, .55), sag=.0, n=7, r=.012)  # a loose chain from the left fist


@unit("ashguard", "Ashguard", "enemy")
def ashguard(m):
    m.scale = FOOT
    # plate rubbed with ash under a sallow tabard, a closed bucket helm with bone horns, a tall team shield with a lit sigil
    legs(m, trousers=("sallow_dark", "sallow_dark"), shin=("ash", "ash"), boots=("char", "char"), stance=.18, fy=(-.13, .11))
    torso(m, ["ash", "ash", "ash"], bulk=1.10, d=.13)
    skirt(m, "sallow_dark", 1.03, .66, .18, .13, n=6, flare=1.22, jit=(0, .06, .02, .08, .01, .05))
    tabard(m, "sallow", zt=1.46, zb=.58, w=.16)
    skirt(m, "team", 1.52, 1.30, .20, .14, n=8, flare=1.45, mud=None, jit=(0, .06, .02, .08, .0, .05, .03, .06))
    belt(m, "leather", w=.37, d=.25)
    m.limb((0, 0, 1.47), (0, 0, 1.58), .17, .13, "ash", n=6)
    head(m, 1.62)
    m.lathe([(.15, -.10), (.155, .05), (.13, .13), (.07, .19), (0, .20)], 6, "char", X((0, -.01, 1.65)))  # bucket helm
    m.box((0, -.155, 1.66), (.15, .02, .03), "mud")
    cult_horns(m, (0, -.01, 1.80), sx_out=.14, up=.22, r=.03)
    m.blob((-.32, 0, 1.47), (.14, .12, .09), "ash", n=6)
    hand = arm(m, R, (-.27, -.30, 1.20), "ash", "char", "char", r=.056)
    sword(m, hand, V((0, -.45, .90)), blade=.74, mat_="char")
    arm(m, L, (.28, -.30, 1.08), "ash", "char", "char", r=.056)
    shield_heater(m, (.31, -.38, 1.04), w=.26, h=.42, rim="char")
    with m.carry(V((.28, -.30, 1.08))):
        m.plate([(0, .20), (.07, .0), (0, -.20), (-.07, .0)], .02, "ember", X((.31, -.43, 1.06)))  # the sigil


@unit("pyre_warden", "Pyre Warden", "enemy")
def pyre_warden(m):
    m.scale = FOOT * 1.07
    # the Covenant's champion: burnt black plate, spiked pauldrons, a flaming crest, a pyre-hook with a burning cage
    legs(m, trousers=("char", "char"), shin=("char", "char"), boots=("char", "rust"), stance=.19, fy=(-.13, .12), r=.084)
    torso(m, ["char", "char", "char"], bulk=1.18, d=.135)
    cult_chain(m, (.20, -.14, 1.44), (-.18, -.15, 1.06), sag=.0, n=5, r=.02)
    skirt(m, "char", 1.03, .58, .19, .14, n=6, flare=1.25, jit=(0, .05, .02, .07, .0, .06))
    tabard(m, "sallow_dark", zt=1.47, zb=.44, w=.17)
    skirt(m, "team", 1.50, 1.18, .22, .15, n=8, flare=1.6, mud=None, jit=(0, .06, .02, .08, .0, .05, .03, .06))
    belt(m, "leather", w=.40, d=.26)
    m.limb((0, 0, 1.47), (0, 0, 1.60), .18, .14, "char", n=6)
    head(m, 1.63)
    m.lathe([(.15, -.10), (.16, .04), (.13, .13), (0, .20)], 6, "char", X((0, -.01, 1.65)))
    m.box((0, -.155, 1.66), (.16, .02, .03), "ember")
    cult_flame(m, (0, -.01, 1.84), h=.34, r=.08)  # the crest burns
    for sx in (L, R):
        m.blob((sx * .34, 0, 1.47), (.16, .14, .10), "char", n=6)
        m.limb((sx * .36, 0, 1.52), (sx * .44, -.02, 1.76), .045, 0, "rust", n=4)
    with wield(m, "pole", ("char", "char", "steel"), ("char", "char", "steel"), r=.058) as (g, d, edge):
        cult_staff(m, g - d * .60, g + d * 1.45, "wood", .03)
        cult_brazier(m, g + d * 1.55, s=.85)


@unit("slinger", "Ash Slinger", "enemy")
def slinger(m):
    m.scale = FOOT * .97
    # a ragged skirmisher with a team hood, a sling in his fist, a bag of ash-pots on the hip
    legs(m, trousers=("sallow", "sallow_dark"), boots=("leather", "cloth_dark"), stance=.15, fy=(-.10, .12), r=.064)
    torso(m, ["sallow", "sallow", "sallow"], bulk=.92)
    belt(m, "cloth_dark", w=.30, d=.20)
    skirt(m, "sallow", 1.0, .62, .14, .10, flare=1.25, jit=(0, .08, .02, .06, .1, .01, .05, .09))
    skirt(m, "team", 1.52, 1.24, .17, .12, flare=1.6, mud=None, jit=(0, .1, .03, .12, .05, .09, .02, .07))
    head(m, 1.60)
    hood(m, "team", 1.62)
    m.blob((.20, -.12, .86), (.09, .07, .10), "leather", n=5)  # pouch of ash-pots
    for k in range(3):
        m.blob((.20 + (k - 1) * .04, -.14, .98 + (k % 2) * .02), .03, "char", n=4)
    with m.gear("far"):
        hand = arm(m, R, (-.28, -.22, 1.02), "sallow", "bone", "skin", r=.046, hint=(-.5, .6, -.2), elbow=True)
        pouch = hand - V((0, 0, .62))
        with m.carry(hand), m.swing(hand):  # it hangs from the fist with the stone in it; the clip whirls it round his head
            for sx in (L, R):
                m.limb(hand, pouch + V((sx * .035, 0, .05)), .009, .009, "leather", n=3)
            m.blob(pouch, (.055, .055, .045), "leather", n=5)
            with m.loose(LOAD):
                m.blob(pouch + V((0, 0, .035)), .042, "char", n=5)
        arm(m, L, (.22, -.24, .98), "sallow", "cloth_dark", "skin", r=.046, hint=(.5, .6, -.2))
    side_arm(m, short_axe, "sallow", "bone", "skin", r=.046)


@unit("penitent_xbow", "Penitent Crossbow", "enemy")
def penitent_xbow(m):
    m.scale = FOOT
    # a penitent: the tall pointed hood with eye slits in the band's colour, chains hung over a padded sallow coat
    legs(m, trousers=("sallow_dark", "sallow_dark"), shin=("leather", "leather"), boots=("leather", "leather"), stance=.17, fy=(-.11, .11))
    torso(m, ["padded", "sallow", "sallow"], bulk=1.06)
    skirt(m, "sallow", 1.04, .54, .17, .125, n=6, flare=1.24, jit=(0, .05, .1, .02, .07, .0))
    cult_chain(m, (.17, -.12, 1.43), (.06, -.13, 1.0), sag=.04, n=4, r=.016)
    cult_chain(m, (-.17, -.12, 1.43), (-.06, -.13, 1.0), sag=.04, n=4, r=.016)
    cult_chain(m, (-.18, -.13, 1.30), (.18, -.13, 1.30), sag=.08, n=6, r=.016)
    skirt(m, "team", 1.50, 1.24, .20, .13, n=8, flare=1.5, mud=None, jit=(0, .06, .02, .08, .0, .05, .03, .06))
    belt(m, "leather", w=.35, d=.24)
    head(m, 1.62)
    m.lathe([(.125, -.06), (.13, .02), (.09, .14), (.04, .34), (0, .50)], 6, "team", X((0, -.01, 1.64)))  # the tall hood
    m.box((0, -.115, 1.63), (.13, .02, .03), "mud")
    m.limb((0, -.01, 1.43), (0, -.01, 1.60), .15, .12, "team", n=6)
    quiver(m, (.20, .14, .78), (.14, .10, 1.10), r=.065, arrows=3)
    with m.gear("far"):
        with wield(m, "crossbow", ("sallow", "padded", "leather"), ("sallow", "padded", "leather"), r=.05) as (g, d, edge):
            crossbow(m, g + V((0, .22, .05)), d)
        spare(m, g + d * .26, .42, r=.012)
    side_arm(m, short_axe, "sallow", "padded", "leather")


# ---------------------------------------------------------------- the priests
@unit("pyre_priest", "Pyre Priest", "enemy")
def pyre_priest(m):
    m.scale = FOOT * 1.03
    # a tall robed priest: a charred hem, a team mantle, a staff with a roaring brazier held high, a flame in the free palm
    cult_robe(m, "sallow", .31, .16, .21, stoop=.04, hemmat="char")
    m.box((0, -.150, .74), (.16, .02, .64), "team", rot=(.06, 0, 0))
    skirt(m, "team", 1.43, 1.04, .22, .15, cy=-.05, n=8, flare=1.6, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))
    with m.at((0, -.04, 0)):
        head(m, 1.60)
        hood(m, "char", 1.61)
    m.box((0, -.145, 1.60), (.10, .02, .03), "ember")
    hand = V((-.27, -.34, 1.18))
    arm(m, R, hand, "sallow", "ash", "skin", r=.05, hint=(-.5, .4, -1))
    with m.carry(hand):
        cult_staff(m, (-.27, -.30, 0), (-.27, -.38, 2.30))
        cult_brazier(m, (-.27, -.38, 2.36), s=1.15)
    hl = V((.26, -.44, 1.34))
    arm(m, L, hl, "sallow", "ash", "skin", r=.05, hint=(.5, .4, -1))
    with m.carry(hl):
        cult_flame(m, hl + V((0, -.01, .045)), h=.26, r=.06)
    m.blob((.14, -.115, .90), (.05, .045, .055), "bone", n=5)


@unit("veiled_seer", "Veiled Seer", "enemy")
def veiled_seer(m):
    m.scale = FOOT
    # a seer in a dark robe, the face lost behind a long veil in the band's colour; a short staff with a staring eye
    cult_robe(m, "sallow_dark", .30, .15, .20, stoop=.02, hemmat="char")
    m.box((0, -.145, .78), (.12, .02, .68), "sallow", rot=(.05, 0, 0))
    skirt(m, "sallow", 1.44, 1.08, .21, .14, n=8, flare=1.5, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))
    head(m, 1.60)
    hood(m, "sallow_dark", 1.61, veiled=True)
    m.plate([(-.13, .14), (.13, .14), (.18, -.30), (.09, -.34), (0, -.26), (-.09, -.35), (-.18, -.28)], .02, "team", X((0, -.135, 1.57)))  # veil
    m.plate([(-.20, .0), (.20, .0), (.26, -.42), (0, -.34), (-.26, -.40)], .02, "team", X((0, .08, 1.50)))  # veil behind
    hand = V((-.28, -.30, 1.10))
    arm(m, R, hand, "sallow_dark", "bone", "bone", r=.05, hint=(-.5, .4, -1))
    with m.carry(hand):
        cult_staff(m, (-.28, -.26, .42), (-.28, -.32, 1.78))
        eye = V((-.28, -.32, 1.88))
        m.blob(eye, .10, "bone", n=6)
        m.blob(eye + V((0, -.085, 0)), (.045, .02, .045), "char", n=5)
        for a in (0, 2.1, 4.2):
            m.limb(eye - V((0, 0, .06)), eye + V((.10 * cos(a), .10 * sin(a), -.16)), .02, 0, "rust", n=3)
    hl = V((.24, -.48, 1.32))
    arm(m, L, hl, "sallow_dark", "bone", "bone", r=.05, hint=(.5, .4, -1))
    with m.carry(hl):
        for k in (-1, 0, 1):  # an open hand, fingers spread to curse
            m.limb(hl, hl + V((k * .04, -.10, .08)), .012, 0, "bone", n=3)


@unit("ember_mother", "Ember Mother", "enemy")
def ember_mother(m):
    m.scale = FOOT * .96
    # a bent old woman in a huge team shawl, grey hair loose, cradling a bowl of embers in both hands, charms on a cord
    cult_robe(m, "sallow", .33, .17, .22, stoop=.12, hemmat="ash")
    skirt(m, "team", 1.44, .84, .26, .18, cy=-.10, n=8, flare=1.55, mud=None, jit=(0, .10, .02, .14, .05, .12, .0, .09))
    with m.at((0, -.12, 0)):
        head(m, 1.56, "skin")
        m.lathe([(.12, -.05), (.125, .02), (.09, .09), (0, .12)], 6, "ash", X((0, -.01, 1.60)))  # grey hair
        m.plate([(-.10, .0), (.10, .0), (.09, -.42), (0, -.34), (-.09, -.44)], .02, "ash", X((0, .09, 1.58)))
    hl, hr = V((.15, -.44, 1.08)), V((-.15, -.44, 1.08))
    arm(m, L, hl, "team", "skin", "skin", r=.048, hint=(.5, .4, -1), sw=.18)  # the shawl covers the upper arms
    arm(m, R, hr, "team", "skin", "skin", r=.048, hint=(-.5, .4, -1), sw=.18)
    with m.carry(hl):
        m.lathe([(.04, -.07), (.12, -.03), (.15, .03), (.13, .05)], 8, "rust", X((0, -.46, 1.10)))
        m.blob((0, -.46, 1.14), (.12, .12, .06), "ember", n=6)
        cult_flame(m, (0, -.46, 1.14), h=.24, r=.07)
    cult_chain(m, (.14, -.19, 1.40), (-.14, -.19, 1.40), sag=.14, n=6, r=.012, mat_="bone")
    for k in range(3):
        m.blob((-.07 + k * .07, -.20, 1.24 + (k % 2) * .03), .03, "bone", n=4)


@unit("fiend_caller", "Fiend-Caller", "enemy")
def fiend_caller(m):
    m.scale = FOOT
    # a summoner on a lit circle: black robe with sallow trim, a horned skull mask, one hand up with a hooked bone staff
    cult_ring(m, r=.62)
    cult_robe(m, "char", .30, .15, .20, stoop=.03, hemmat="sallow_dark")
    m.box((0, -.145, .78), (.13, .02, .66), "sallow", rot=(.05, 0, 0))
    skirt(m, "team", 1.43, 1.10, .22, .15, cy=-.03, n=8, flare=1.55, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))
    head(m, 1.60, "bone")
    m.lathe([(.125, -.08), (.13, 0), (.10, .10), (0, .15)], 6, "char", X((0, 0, 1.60)))  # hood behind the mask
    m.box((0, -.105, 1.60), (.10, .02, .035), "ember")
    cult_horns(m, (0, -.03, 1.70), sx_out=.20, up=.40, r=.035)
    hand = V((-.28, -.36, 1.50))
    arm(m, R, hand, "char", "sallow_dark", "bone", r=.05, hint=(-.5, .4, -1))
    with m.carry(hand):
        cult_staff(m, (-.28, -.32, .30), (-.28, -.40, 2.15), "bone")
        m.limb((-.28, -.40, 2.15), (-.16, -.46, 2.34), .03, 0, "bone", n=3)
        m.limb((-.28, -.40, 2.15), (-.40, -.46, 2.34), .03, 0, "bone", n=3)
        m.blob((-.28, -.40, 2.12), .06, "ember", n=5)
    hl = V((.34, -.36, 1.22))
    arm(m, L, hl, "char", "sallow_dark", "bone", r=.05, hint=(.5, .4, -1))
    with m.carry(hl):
        cult_chain(m, hl, (.46, -.55, .03), sag=.10, n=6, r=.012)  # a leash trailing to the circle
        m.blob((.46, -.55, .05), (.05, .05, .04), "rust", n=4)


@unit("horror_binder", "Horror-Binder", "enemy")
def horror_binder(m):
    m.scale = FOOT * 1.08
    # a heavy bound-iron summoner: a spiked crown, chains in both fists running taut to stakes in a wide lit circle
    cult_ring(m, r=.95, bars=8)
    cult_robe(m, "char", .34, .18, .24, stoop=.04, hemmat="sallow_dark")
    m.box((0, -.165, .78), (.16, .02, .66), "sallow", rot=(.05, 0, 0))
    skirt(m, "team", 1.44, 1.02, .25, .17, cy=-.04, n=8, flare=1.6, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))
    cult_chain(m, (-.20, -.15, 1.38), (.20, -.15, 1.0), sag=.0, n=5, r=.02)
    for sx in (L, R):
        m.blob((sx * .34, 0, 1.46), (.16, .14, .10), "rust", n=6)
        m.limb((sx * .36, 0, 1.52), (sx * .42, -.02, 1.72), .04, 0, "rust", n=4)
    head(m, 1.60, "skin")
    m.lathe([(.14, -.10), (.15, .02), (.12, .12), (.06, .17), (0, .18)], 6, "char", X((0, -.01, 1.62)))
    m.box((0, -.15, 1.62), (.13, .02, .03), "ember")
    for a in range(7):  # the iron crown
        ca = a * 2 * pi / 7
        m.limb((.11 * cos(ca), -.01 + .11 * sin(ca), 1.74), (.16 * cos(ca), -.01 + .16 * sin(ca), 1.98), .03, 0, "rust", n=3)
    sx_hands = ((R, (-.46, -.48, 1.12)), (L, (.46, -.48, 1.12)))
    for sx, h in sx_hands:
        arm(m, sx, h, "char", "rust", "rust", r=.058, hint=(sx * .5, .4, -1))
        stake = V((sx * .86, -.50, .02))
        cult_chain(m, h, stake + V((0, 0, .1)), sag=.04, n=7, r=.016)
        m.limb(stake, stake + V((0, 0, .34)), .04, .025, "rust", n=4)
        m.blob(stake + V((0, 0, .34)), .05, "ember", n=5)
    m.box((0, -.27, .98), (.18, .05, .22), "leather", rot=(.2, 0, 0))  # a chained tome at the belt
    m.box((0, -.30, .98), (.04, .02, .20), "steel")


# ---------------------------------------------------------------- the demons and the engine
@unit("ash_fiend", "Ash Fiend", "enemy")
def ash_fiend(m):
    # a small burning clawed demon: hunched on bent legs, long arms, horns, a mane of fire along the spine, a team sash
    for sx, fy in ((L, -.12), (R, .08)):
        hip, ank = V((sx * .10, .10, .62)), V((sx * .14, fy, .05))
        kn, _ = ik(hip, ank, .34, .34, (0, -1, 0))
        with m.part(LEG_L if sx == L else LEG_R, hip):
            m.limb(hip, kn, .075, .055, "demon")
            m.limb(kn, ank, .055, .035, "char")
            for k in (-1, 0, 1):
                m.limb(ank, ank + V((sx * .02 + k * .035, -.15, -.04)), .025, 0, "bone", n=3)  # clawed toes
    m.loft([ring(0, .12, .62, .12, .10, 6), ring(0, .02, .84, .13, .10, 6), ring(0, -.10, 1.02, .19, .12, 6), ring(0, -.20, 1.08, .15, .10, 6)],
           ["demon", "demon", "char"])
    m.blob((0, .02, 1.10), (.15, .13, .10), "char", n=5)  # hump
    for i, (y, z) in enumerate(((.10, 1.18), (.0, 1.20), (.16, 1.00))):  # the flame mane
        cult_flame(m, (0, y, z), h=.30 - i * .04, r=.07)
    m.blob((0, -.32, .98), (.10, .12, .10), "demon", n=6)  # head
    m.blob((0, -.38, .94), (.07, .07, .045), "ember", n=5)   # the burning maw
    m.blob((.05, -.42, 1.02), .02, "ember_hot", n=4)
    m.blob((-.05, -.42, 1.02), .02, "ember_hot", n=4)
    cult_horns(m, (0, -.30, 1.04), sx_out=.12, up=.26, r=.03, mat_="char")
    skirt(m, "team", .80, .50, .12, .10, cy=.10, n=6, flare=1.3, mud=None, jit=(0, .12, .03, .09, .05, .1))  # rag loincloth
    m.limb((.15, -.20, 1.08), (-.12, .0, .74), .04, .04, "team", wide=(1, .4))  # sash across the chest
    m.limb((-.16, .0, .76), (-.30, .20, .30), .03, 0, "demon", n=4)  # tail
    for sx in (L, R):
        sh = V((sx * .21, -.14, 1.00))
        el, hand = ik(sh, V((sx * .22, -.50, .50)), .30, .32, (sx * .8, .4, -.5))
        with m.part(ARM_L if sx == L else ARM_R, sh):
            m.limb(sh, el, .06, .045, "demon")
            m.limb(el, hand, .045, .035, "char")
            m.limb(el - V((0, 0, .0)) + V((sx * .02, 0, 0)), el + V((sx * .02, 0, 0)), .052, .052, "team", n=4)  # cloth wrap on the arm
            for k in (-1, 0, 1):
                m.limb(hand, hand + V((k * .035, -.17, -.06)), .022, 0, "bone", n=3)  # claws


@unit("bound_horror", "Bound Horror", "enemy")
def bound_horror(m):
    # a huge bruise-hided demon in iron: a horned skull, burning eyes and chest, arms to the knees in shackles trailing
    # chains, a team-coloured harness across the chest and cloth wrapped round the arms; about 3.7 m at the horns
    for sx, fy in ((L, -.25), (R, .10)):
        hip, ank = V((sx * .42, .10, 1.50)), V((sx * .50, fy, .16))
        kn, _ = ik(hip, ank, .85, .85, (0, -1, 0))
        with m.part(LEG_L if sx == L else LEG_R, hip):
            m.limb(hip, kn, .30, .22, "horror")
            m.limb(kn, ank, .22, .17, "horror")
            m.box(ank + V((0, -.12, -.06)), (.42, .60, .20), "char")
            for k in (-1, 0, 1):
                m.limb(ank + V((k * .12, -.30, -.04)), ank + V((k * .14, -.52, -.10)), .05, 0, "bone", n=3)
    m.loft([ring(0, .10, 1.45, .46, .34, 8), ring(0, .0, 1.95, .55, .38, 8), ring(0, -.14, 2.55, .80, .46, 8), ring(0, -.30, 2.95, .62, .40, 8)],
           ["horror", "horror", "horror"])
    m.blob((0, .22, 2.70), (.60, .42, .40), "horror", n=6)  # hunched back
    for k, (x, z) in enumerate(((-.3, 3.04), (0, 3.18), (.3, 3.04))):
        m.limb((x, .28, z - .35), (x, .34, z + .35), .10, 0, "char", n=4)  # spines
    m.blob((0, -.50, 2.62), (.34, .08, .30), "ember", n=6)  # burning chest
    # head: horned skull, jaw, burning eyes
    m.blob((0, -.58, 3.05), (.26, .30, .26), "bone", n=6)
    m.limb((0, -.74, 2.92), (0, -.92, 2.68), .15, .09, "bone", n=5)
    for sx in (L, R):
        m.blob((sx * .11, -.82, 3.10), .05, "ember", n=4)
        m.limb((sx * .18, -.52, 3.20), (sx * .52, -.56, 3.50), .09, .05, "bone", n=4)
        m.limb((sx * .52, -.56, 3.50), (sx * .38, -.74, 3.88), .05, 0, "bone", n=4)
    m.limb((0, -.45, 2.95), (0, -.62, 2.72), .30, .2, "rust", n=8)  # iron collar
    cult_chain(m, (.0, -.62, 2.68), (.0, -.68, 1.60), sag=.12, n=6, r=.04)
    # team harness and loincloth
    m.limb((.62, -.30, 2.85), (-.34, -.42, 1.70), .08, .08, "team", wide=(1, .4))
    m.limb((-.62, -.30, 2.85), (.34, -.42, 1.70), .08, .08, "team", wide=(1, .4))
    skirt(m, "team", 1.70, .90, .46, .34, cy=-.04, n=8, flare=1.4, mud=None, jit=(0, .2, .06, .26, .1, .22, .02, .16))
    skirt(m, "team", 3.00, 2.30, .62, .42, cy=-.06, n=8, flare=1.55, mud=None, jit=(0, .12, .04, .16, .06, .14, .02, .1))  # a ragged mantle over the shoulders: team colour from above
    for sx in (L, R):
        sh = V((sx * .98, -.10, 2.72))
        el, hand = ik(sh, V((sx * 1.05, -.62, .70)), 1.05, 1.05, (sx * .9, .5, -.3))
        with m.part(ARM_L if sx == L else ARM_R, sh):
            m.blob(sh, (.30, .28, .26), "horror", n=6)
            m.limb(sh, el, .26, .19, "horror")
            m.limb(el, hand, .19, .15, "horror")
            m.limb(sh + (el - sh) * .35, sh + (el - sh) * .55, .30, .30, "team", n=6)  # cloth wrap round the upper arm
            wr = hand + (el - hand).normalized() * .20
            m.limb(wr, hand + (hand - wr).normalized() * .02, .21, .19, "rust", n=6)  # shackle
            cult_chain(m, wr, wr + V((sx * .30, .20, -wr.z + .02)), sag=.0, n=4, r=.03)
            m.box(hand, (.26, .26, .22), "horror")
            for k in (-1, 0, 1):
                m.limb(hand + V((k * .08, -.08, -.04)), hand + V((k * .10, -.46, -.18)), .05, 0, "bone", n=3)  # claws


@unit("martyr_ram", "Martyr Ram", "enemy")
def martyr_ram(m):
    # the Humans' ram in shape and size, but burning: a charred shed with a team hide roof scorched in patches and
    # fire along the ridge, a beam ending in a horned iron skull that burns, a crew of two hooded zealots behind
    for sx in (L, R):
        m.box((sx * .80, .10, .70), (.16, 4.3, .18), "wood")
        for y in (-1.3, 1.2):
            wheel(m, (sx * 1.02, y, .46))
            m.box((sx * .84, y, .55), (.18, .5, .12), "wood")
        for y in (-1.5, -.2, 1.0):
            m.box((sx * .86, y, 1.37), (.10, .10, 1.34), "char")
            m.box((sx * .90, y, 1.05), (.04, 1.1, .46), "char")
    for y in (-1.3, 1.2):
        m.limb((-1.02, y, .46), (1.02, y, .46), .05, .05, "rust", n=6)
    for y in (-1.8, -.6, .6, 1.8):
        m.box((0, y, .70), (1.7, .14, .12), "wood")
    m.box((0, 2.15, 1.06), (1.7, .10, .10), "wood")                          # push bar
    for sx in (L, R):
        m.box((sx * .80, 2.15, .90), (.12, .12, .42), "wood")                # its uprights, on the ends of the skids
        m.limb((sx * .80, 2.12, 1.02), (sx * .80, 1.72, .74), .04, .04, "wood", n=4)  # and a brace
    rise, run = .55, 1.15
    ang = math.atan2(rise, run)
    ln = sqrt(run * run + rise * rise)
    for sx in (L, R):
        c = (sx * run / 2, -.10, 1.83 + rise / 2 + .03)
        m.box(c, (ln, 3.5, .07), "team", rot=(0, sx * ang, 0))
        for y in (-1.7, -.9, -.1, .7, 1.5):
            m.box((c[0], y, c[2] + .05), (ln, .07, .06), "char", rot=(0, sx * ang, 0))
        for y, w in ((-1.2, .7), (.3, .9), (1.3, .5)):  # scorch patches on the hide
            m.box((c[0] + sx * .1, y, c[2] + .045), (ln * .5, w, .03), "char", rot=(0, sx * ang, 0))
    m.limb((0, -1.87, 2.40), (0, 1.67, 2.40), .06, .06, "char", n=4)
    for y in (-1.85, 1.65):
        m.plate([(-run, 1.83), (run, 1.83), (0, 2.38)], .05, "char", X((0, y, 0)))
    for y, s in ((-1.2, .9), (-.3, 1.15), (.5, .8), (1.3, 1.0)):  # fire along the ridge
        cult_flame(m, (0, y, 2.42), h=.55 * s, r=.18 * s)
    with m.part(ENGINE_ARM, (0, -.2, 2.30)):  # the beam on its chains swings forward about their hangers (ENGINE_ARM)
        for y in (-.9, .5):
            for sx in (L, R):
                m.limb((sx * .06, y, 2.38), (sx * .10, y, 1.50), .012, .012, "steel", n=3)
        m.limb((0, 1.30, 1.38), (0, -2.35, 1.38), .17, .16, "char", n=6)
        for y in (-1.9, -.6, .6):
            m.limb((0, y + .06, 1.38), (0, y - .06, 1.38), .185, .185, "rust", n=6)
        m.limb((0, -2.30, 1.38), (0, -2.52, 1.38), .20, .20, "steel", n=6)
        m.limb((0, -2.50, 1.38), (0, -2.84, 1.38), .20, .11, "steel", n=6)
        m.blob((0, -2.86, 1.38), (.17, .12, .15), "bone", n=6)  # a skull on the iron head
        cult_horns(m, (0, -2.72, 1.50), sx_out=.20, up=.42, r=.05, mat_="rust")
        cult_flame(m, (0, -2.70, 1.60), h=.5, r=.14)
    for x in (-.42, .42):  # the crew: hooded zealots in sallow, a team sash each
        with m.at((x, 2.55, 0)):
            legs(m, trousers=("sallow_dark", "sallow"), boots=("cloth_dark", "mud"), stance=.17, fy=(-.16, .08), r=.068)
            torso(m, ["sallow", "sallow", "sallow"], bulk=1.0)
            skirt(m, "sallow", .98, .50, .16, .12, flare=1.25)
            m.limb((.17, -.12, 1.43), (-.14, -.13, .99), .045, .045, "team", wide=(1.2, .35))
            skirt(m, "team", 1.52, 1.28, .17, .12, flare=1.55, mud=None)
            head(m, 1.60)
            hood(m, "sallow_dark", 1.61)
            arm(m, R, (-.26, -.40, 1.06), "sallow", "bone", "skin", r=.05)
            arm(m, L, (.26, -.40, 1.06), "sallow", "bone", "skin", r=.05)


NO_VARIANTS = ("captain_general", "engine_master", "grand_lancer", "navigator", "great_cannon", "hero", "marshal", "ranger", "cairn_lord", "pale_herald", "grave_warden", "brood_chief", "stone_seer", "howl_mother", "ash_prophet", "pyre_marshal", "veil_mother", "castellan", "bone_reeve", "sky_reader", "chain_warden", "ram", "martyr_ram", "mangonel", "bone_catapult", "rock_thrower", "ribauldequin", "centaur_bow")  # one look only: the Captain, the heroes, engines (their crew are tiny), a horned half-man


def write_variants(keys, n):
    """Builds variants 1..n-1 of every key and writes <key>_v<i>_ss.glb for those a shared builder changed."""
    global VARIANT
    for k in keys:
        if k in NO_VARIANTS:
            continue
        for i in range(1, n):
            VARIANT = i
            ob = build_variant(k)
            if ob is None:
                print("VARIANT %-14s v%d none" % (k, i))
                break
            export_single_surface(ob)
            print("VARIANT %-14s v%d tris=%d" % (k, i, sum(len(p.vertices) - 2 for p in ob.data.polygons)))
    VARIANT = 0


def build_variant(k):
    name, side, fn = UNITS[k]
    m = Model(k, name, side)
    fn(m)
    if not m.varied:
        m.bm.free()
        return None
    ob = m.finish()
    ob["key"] = "%s_v%d" % (k, VARIANT)
    return ob


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--samples", type=int, default=32)
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--single-surface", action="store_true")
    ap.add_argument("--variants", type=int, default=1, help="also write variants 1..N-1 as <key>_v<i>_ss.glb (see the docstring)")
    ap.add_argument("--extra-views", action="store_true", help="also render _side and _top pictures per model")
    args = ap.parse_args(argv)
    keys = [k for k in UNITS if not args.only or k in args.only.split(",")]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()
    os.makedirs(OUT_DIR, exist_ok=True)
    objs = {}
    if args.variants > 1:
        write_variants(keys, args.variants)
        return
    for k in keys:
        ob = build(k)
        ob["key"] = k
        objs[k] = ob
        if args.single_surface:
            export_single_surface(ob)
            continue
        without_near(ob)
        export_glb(ob, UNITS[k][1])
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        print("MODEL %-9s tris=%4d materials=%d height=%.2f m" % (k, tris, len(ob.data.materials), ob.dimensions.z))
    if not args.no_render and not args.single_surface:
        previews(objs, args)


# ---------------- The Beasts (phase 7 Task 13b)
# The Briarhorn Kin: hide, fur, bone and horn. Hooved digitigrade legs, horned heads, thorn and bone armour; the centaurs
# are one horse body with the horned man-half growing out of the chest. Everything here is new; the helpers above are reused.
PALETTE.update({
    "pelt": ("#7d6347", 1.0, 0.0),      # shaggy brown fur
    "fur_pale": ("#9a8764", 1.0, 0.0),  # dun belly and patches
    "horn": ("#a99b78", 0.8, 0.0),      # old yellowed horn and hoof, a shade darker than bone
    "briar": ("#55662f", 1.0, 0.0),     # thorned bark of the Bramblehide
    "stone": ("#726b60", 1.0, 0.0),     # grey rough rock of the Beasts' boulders (phase 8 Part 3 Task 4)
})


def horn(m, base, sx, out=.16, up=.18, fwd=.22, r=.04, mat_="horn", drop=0.0):
    """One curved horn: out and up from base, then bending forward (-Y); drop tilts the tip down (ram curl). Returns the tip."""
    b = V(base)
    p1 = b + V((sx * out, 0, up))
    p2 = p1 + V((sx * out * .35, -fwd * .55, up * .55 - drop))
    p3 = p2 + V((-sx * out * .45, -fwd * .55, up * .25 - drop))
    m.limb(b, p1, r, r * .75, mat_, n=5)
    m.limb(p1, p2, r * .75, r * .5, mat_, n=5)
    m.limb(p2, p3, r * .5, 0, mat_, n=5)
    return p3


def beast_head(m, z=1.61, y=-.01, s=1.0, mat_="hide", snout=.12, tusks=False, horns=(.16, .18, .22), ear=True, mouth="mud"):
    """A horned beast head with a blunt muzzle, ears and optional tusks; horns = (out, up, fwd) or None."""
    m.blob((0, y, z), (.095 * s, .11 * s, .115 * s), mat_, n=6)
    my = y - .07 * s
    m.limb((0, my, z - .02 * s), (0, my - snout * s, z - .06 * s), .062 * s, .05 * s, mat_, n=4)
    m.box((0, my - snout * s, z - .075 * s), (.07 * s, .03 * s, .04 * s), mouth)
    for sx in (L, R):
        if ear:
            m.limb((sx * .08 * s, y + .03 * s, z + .01 * s), (sx * .17 * s, y + .06 * s, z + .05 * s), .035 * s, 0, mat_, n=3)
        if tusks:
            m.limb((sx * .035 * s, my - snout * s * .6, z - .09 * s), (sx * .06 * s, my - snout * s * .9, z + .03 * s), .022 * s, 0, "bone", n=4)
        if horns:
            o, u, f = horns
            horn(m, (sx * .04 * s, y, z + .055 * s), sx, o * s, u * s, f * s, .038 * s)  # rooted in the skull: it is six-sided, narrower than its radii


def beast_torso(m, mats, bulk=1.0, lean=0.0, d=.14):
    """Pelvis, waist, chest, shoulders like torso(), but broader, with the chest pitched forward by lean metres."""
    w = .20 * bulk
    zs = [(.90, .85 * w, .92 * d, 0), (1.06, .85 * w, .86 * d, -.25 * lean), (1.30, 1.05 * w, 1.05 * d, -.7 * lean),
          (1.50, 1.15 * w, .95 * d, -lean)]
    m.loft([ring(0, cy, z, rx, ry, 6) for z, rx, ry, cy in zs], mats)


def hoof_legs(m, mat_="pelt", hoof="horn", stance=.17, fy=(-.12, .10), r=.085, hip_z=.95):
    """Digitigrade legs: the hock bends backward, a cloven hoof wedge at the bottom."""
    for i, sx in enumerate((L, R)):
        hip, ank = V((sx * .10, 0, hip_z)), V((sx * stance, fy[i], .20))
        knee, _ = ik(hip, ank, .44, .44, (0, 1, 0))
        with m.part(LEG_L if sx == L else LEG_R, hip):
            m.limb(hip, knee, r * 1.2, r * .8, mat_)
            m.limb(knee, ank, r * .8, r * .55, mat_)
            m.limb(ank, ank + V((0, -.09, -.20)), r * .6, r * .78, hoof, n=4)


def barm(m, sx, hand, lean=0.0, r=.07, sleeve="pelt", forearm="hide", glove="horn", hint=(0, .4, -1), l=(.31, .30), sz=1.42, sw=.28, pid=None):
    """A thick arm from a shoulder pitched forward by lean; returns the hand."""
    sh = V((sx * sw, -lean, sz))
    el, hand = ik(sh, hand, l[0], l[1], (sx * .3, hint[1], hint[2]))
    pid = pid or (ARM_L if sx == L else ARM_R)
    with m.part(pid, sh):
        m.limb(sh, el, r * 1.25, r, sleeve)
        m.limb(el, hand, r, r * .8, forearm)
        m.box(hand, (r * 1.8, r * 2, r * 1.8), glove)
    m.hands.append((V(hand) + m.off, pid, V(sh) + m.off))
    return hand


def thorns(m, pts, d, length=.12, r=.022, mat_="horn"):
    """Short spikes from each point along direction d (a thorn or bone spike per point)."""
    d = V(d).normalized()
    for p in pts:
        m.limb(V(p) - d * .035, V(p) + d * length, r * 1.2, 0, mat_, n=3)  # rooted a little under the skin


@held
def bone_spear(m, hand, d, back=.9, front=1.8, head=.32, pennant=False):
    """Wood shaft with a hide binding and a bone leaf blade (the Beasts forge no steel). Returns the tip."""
    d = V(d).normalized()
    a, b = V(hand) - d * back, V(hand) + d * front
    m.limb(a, b, .026, .021, "wood", n=5)
    m.limb(b - d * .10, b + d * .05, .036, .036, "hide", n=5)
    m.limb(b, b + d * head, .05, 0, "bone", wide=(1, .45))
    tip = b + d * head
    if pennant:
        m.plate([(0, .05), (.28, .13), (.20, .03), (.46, -.04), (.28, -.10), (0, -.05)], .02, "team", X(b - d * .14 + V((0, .04, 0))) @ RZ)
    return tip


@held
def spiked_club(m, hand, d, length=.8, head_r=.12):
    """A gnarled wood club with a knobbed head set with bone spikes. Returns the head centre."""
    d = V(d).normalized()
    a, b = V(hand) - d * .22, V(hand) + d * length
    m.limb(a, b, .034, .07, "wood", n=5)
    c = b + d * head_r * .6
    m.blob(c, head_r, "wood", n=6, flat=.7)
    side = d.cross(V((1, 0, 0))).normalized()
    for k in range(6):
        v = (side * cos(k * pi / 3) + d.cross(side) * sin(k * pi / 3)).normalized()
        m.limb(c + v * head_r * .8, c + v * (head_r + .13), .028, 0, "bone", n=3)
    m.limb(c + d * head_r * .8, c + d * (head_r + .14), .03, 0, "bone", n=3)
    return c


def centaur_body(m, hide="hide", tail="pelt", barrel_mats=None, ridge=True):
    """Horse body facing -Y without neck or head; a chest blob where the horned man-half grows out (use m.at((0, -.64, .56)))."""
    m.loft([ring_xz(y, zc, rx, rz, 6) for y, zc, rx, rz in BARREL], barrel_mats or [hide] * 4)
    m.blob((0, -.68, 1.25), (.25, .25, .30), hide, n=6)
    for i, (fx, fy, fz) in enumerate(STAND):
        front = i < 2
        hip = V((fx * 1.15, -.45 if front else .78, 1.02 if front else 1.10))
        kn, foot = ik(hip, V((fx, fy, fz)), .47, .47, (0, -1 if front else 1, 0))
        with m.part(MOUNT_FL + i, hip):
            m.limb(hip, kn, .105 if front else .12, .065, hide)
            m.limb(kn, foot, .062, .046, hide)
            m.limb(foot, foot - V((0, 0, .11)), .05, .06, "horn")  # hoof
    m.limb((0, .96, 1.36), (0, 1.12, .92), .05, .09, tail, n=4)
    m.limb((0, 1.12, .92), (.02, 1.20, .42), .09, 0, tail, n=4)
    if ridge:  # ragged dorsal ridge of the fur along the back
        m.plate([(-.50, 1.38), (-.42, 1.52), (-.25, 1.44), (-.05, 1.57), (.15, 1.45), (.35, 1.55), (.55, 1.44), (.75, 1.52), (.92, 1.38)],
                .05, tail, RZ)


# ---------------------------------------------------------------- the infantry
@unit("brute", "Tusk Brute", "enemy")
def brute(m):
    m.scale = FOOT * 1.04
    # a hulking tusked boar-man: pitched forward, fur kilt, a team-dyed hide mantle, a thorn-studded club
    hoof_legs(m, "pelt", stance=.19, fy=(-.12, .10), r=.095)
    beast_torso(m, ["pelt", "pelt", "hide"], bulk=1.25, lean=.10)
    skirt(m, "pelt", 1.02, .54, .17, .13, flare=1.38, jit=(0, .08, .02, .12, .05, .1))
    belt(m, "leather", w=.40, d=.27)
    m.blob((0, -.04, 1.50), (.27, .17, .14), "pelt", n=6)  # shoulder hump
    skirt(m, "team", 1.60, 1.08, .26, .18, cy=-.06, flare=1.5, mud=None, jit=(0, .08, .02, .09, .0, .06, .1, .03))  # mantle
    m.limb((.20, -.16, 1.44), (-.14, -.12, .98), .05, .05, "team", wide=(1, .4))  # sash across the chest
    beast_head(m, 1.62, y=-.14, s=1.1, mat_="hide", tusks=True, horns=(.10, .08, .10))
    hand = barm(m, R, (-.32, -.30, 1.22), lean=.1, r=.075)
    spiked_club(m, hand, V((.05, -.45, 1)), length=.8, head_r=.13)
    barm(m, L, (.34, -.22, .98), lean=.1, r=.075, hint=(0, .3, -1))


def bone_great_axe(m, g, d, edge):
    """The Gorehorn's two-handed axe, no iron in it: a thick haft bound in hide, a broad blade ground from a shoulder bone and lashed
    into a horn cheek, a hooked horn behind, a bone point on top."""
    m.limb(g - d * .34, g + d * .98, .030, .026, "wood", n=6)
    m.limb(g - d * .42, g - d * .32, .022, .042, "horn", n=5)  # butt
    m.limb(g + d * .96, g + d * 1.14, .034, 0, "bone", n=4)
    for a, b in ((-.07, .07), (.50, .58), (.66, .70), (.92, .96)):
        m.limb(g + d * a, g + d * b, .036, .036, "hide", n=6)
    M = Matrix.Translation(g + d * .81) @ Matrix((edge, d.cross(edge).normalized(), d)).transposed().to_4x4()
    m.plate([(-.05, .10), (.05, .10), (.05, -.10), (-.05, -.10)], .080, "leather", M)  # the lashing round the haft
    m.plate([(.03, .08), (.19, .16), (.19, -.19), (.03, -.08)], .050, "horn", M)
    m.plate([(.16, .17), (.23, .27), (.30, .14), (.32, .05), (.295, .02), (.325, -.03), (.30, -.17), (.21, -.32), (.16, -.20)], .022, "bone", M)
    m.limb(M @ V((-.03, 0, 0)), M @ V((-.16, 0, .05)), .036, .026, "horn", n=5)
    m.limb(M @ V((-.16, 0, .05)), M @ V((-.27, 0, -.04)), .026, 0, "horn", n=5)


@unit("gorehorn", "Gorehorn", "enemy")
def gorehorn(m):
    m.scale = FOOT * 1.06
    # a charging bull-man: head down between great spreading horns, humped shoulders, a horn-edged axe
    hoof_legs(m, "pelt", stance=.21, fy=(-.24, .08), r=.10)
    beast_torso(m, ["pelt", "hide", "pelt"], bulk=1.32, lean=.26)
    skirt(m, "pelt", 1.0, .56, .17, .13, cy=-.04, flare=1.35, jit=(0, .08, .02, .12, .05, .1))
    belt(m, "leather", w=.40, d=.27)
    m.blob((0, -.12, 1.58), (.29, .19, .16), "pelt", n=6)  # hump
    skirt(m, "team", 1.62, 1.18, .24, .17, cy=-.04, flare=1.5, mud=None, jit=(0, .1, .02, .12, .0, .08, .1, .03))  # team back cape
    beast_head(m, 1.50, y=-.34, s=1.3, mat_="pelt", snout=.15, tusks=False, horns=(.36, .14, .50))
    for sx in (L, R):  # team wraps round the horns, a hand's width out of the skull
        a, b = V((sx * .052, -.34, 1.5715)), V((sx * .520, -.34, 1.7535))
        m.limb(a.lerp(b, .22), a.lerp(b, .48), .060, .054, "team", n=5)
    with m.at((0, -.26, .02)), wield(m, "pole", ("pelt", "hide", "horn"), ("pelt", "hide", "horn"), r=.08) as (g, d, edge):
        bone_great_axe(m, g, d, edge)


@unit("bramblehide", "Bramblehide", "enemy")
def bramblehide(m):
    m.scale = FOOT * 1.06
    # braced behind a big thorn-rimmed shield with a team face, a long bone-tipped spear, bark armour studded with thorns
    hoof_legs(m, "briar", stance=.24, fy=(-.20, .14), r=.098)
    beast_torso(m, ["briar", "briar", "hide"], bulk=1.30, lean=.06)
    skirt(m, "briar", 1.02, .54, .17, .13, flare=1.4, jit=(0, .1, .03, .13, .06, .11))
    belt(m, "leather", w=.40, d=.27)
    for sx in (L, R):  # shoulder pads of bark
        m.blob((sx * .30, -.02, 1.50), (.15, .14, .10), "briar", n=5)
    thorns(m, [(sx * .30 + dx, .0 + dy, 1.58) for sx in (L, R) for dx, dy in ((0, 0), (.06 * sx, .06), (-.05 * sx, -.05))], (0, 0, 1), .16)
    thorns(m, [(x, .10, z) for x in (-.18, 0, .18) for z in (1.12, 1.32, 1.46)], (0, 1, .5), .16)  # a hedge of thorns down the back
    skirt(m, "team", 1.58, 1.30, .22, .15, cy=-.02, flare=1.5, mud=None, jit=(0, .08, .02, .09, .0, .06, .1, .03))  # mantle
    beast_head(m, 1.62, y=-.06, s=1.1, mat_="hide", horns=(.14, .16, .12), tusks=True)
    with m.at((0, -.06, .02)), wield(m, "spear", ("briar", "hide", "horn"), r=.078) as (g, d, edge):
        bone_spear(m, g, d, back=.75, front=2.1, pennant=True)
    barm(m, L, (.30, -.40, 1.12), lean=.06, r=.078, sleeve="briar", hint=(0, .3, -1))
    shield_round(m, (.38, -.46, 1.12), r=.36, face="team", yaw=-.35, boss="horn")
    for k in range(8):  # thorn rim
        a = k * pi / 4
        c = V((.38 + .36 * cos(a) * .94, -.46 - .36 * cos(a) * .34, 1.12 + .36 * sin(a)))
        m.limb(c, c + V((cos(a) * .10, -.05, sin(a) * .10)), .026, 0, "horn", n=3)


@unit("colossus", "Horned Colossus", "enemy")
def colossus(m):
    m.scale = 2.4
    # one huge horned creature about three men tall: hunched, long-armed, a bone-spiked tree trunk for a club
    hoof_legs(m, "pelt", stance=.22, fy=(-.16, .12), r=.12)
    beast_torso(m, ["pelt", "fur_pale", "pelt"], bulk=1.55, lean=.20, d=.17)
    skirt(m, "team", 1.04, .50, .21, .17, flare=1.4, jit=(0, .08, .02, .12, .05, .1))  # team loin hide
    belt(m, "leather", w=.52, d=.33)
    m.blob((0, .08, 1.52), (.34, .20, .15), "fur_pale", n=6)  # hump
    skirt(m, "team", 1.70, 1.10, .36, .24, cy=-.04, flare=1.45, mud=None, jit=(0, .1, .02, .12, .0, .08, .1, .03))  # great team cloak
    beast_head(m, 1.58, y=-.28, s=1.35, mat_="hide", snout=.14, tusks=True, horns=(.40, .20, .42))
    thorns(m, [(x, .20, z) for x in (-.24, 0, .24) for z in (1.2, 1.42)], (0, 1, .6), .16, .03)  # bone spurs on the back
    hand = barm(m, R, (-.46, -.55, 1.30), lean=.2, r=.095, l=(.40, .38), sw=.38)
    spiked_club(m, hand, V((.02, -.55, 1)), length=1.0, head_r=.20)
    barm(m, L, (.52, -.34, .86), lean=.2, r=.095, l=(.40, .38), sw=.38, hint=(0, .3, -1))
    for x in (-.12, .06, .22):  # trophy skulls on the belt
        m.blob((x, -.225 + abs(x - .05) * .25, .98), (.055, .05, .06), "bone", n=5)


# ---------------------------------------------------------------- the horn-caller
@unit("horn_caller", "Horn-Caller", "enemy")
def horn_caller(m):
    m.scale = FOOT
    # a goat-horned beast-priest blowing a huge war-horn with a team pennant, a long team tabard over fur and hide
    hoof_legs(m, "pelt", stance=.15, fy=(-.10, .10), r=.078)
    torso(m, ["hide", "hide", "pelt"], bulk=1.02)
    tabard(m, "team", zt=1.46, zb=.40, w=.17, y=.14)
    skirt(m, "pelt", 1.60, 1.46, .20, .14, flare=1.3, mud=None, jit=(0, .03, .01, .04))  # fur collar
    skirt(m, "team", 1.54, 1.12, .22, .15, flare=1.6, mud=None, jit=(0, .08, .02, .1, .0, .06, .09, .03))  # team shoulder cloth
    belt(m, "leather", w=.33, d=.23)
    beast_head(m, 1.62, y=-.02, s=1.0, mat_="hide", snout=.10, horns=(.16, .22, -.18))  # horns sweep back
    m.limb((0, -.11, 1.50), (0, -.13, 1.34), .04, 0, "pelt", n=4)  # goat beard
    # the horn: mouthpiece at the lips, rising forward to a flared bell
    mp, mid, bell = V((0, -.20, 1.56)), V((.04, -.60, 1.72)), V((.10, -1.05, 2.10))
    with m.carry(V((.12, -.62, 1.66))):
        m.limb(mp, mid, .022, .045, "horn", n=6)
        m.limb(mid, bell - V((0, .08, .12)), .045, .075, "horn", n=6)
        m.limb(bell - V((0, .08, .12)), bell + V((.01, -.09, .10)), .075, .19, "bone", n=6)  # flared bell
        m.plate([(0, .05), (-.12, .10), (-.34, .05), (-.40, -.08), (-.22, -.10), (0, -.06)], .02, "team", X(mid + V((0, .02, -.04)), (0, 0, 0)) @ RZ)
    barm(m, R, (-.05, -.38, 1.56), r=.05, sleeve="pelt", hint=(0, .3, -1), sw=.24, sz=1.40)
    barm(m, L, (.12, -.62, 1.66), r=.05, sleeve="pelt", hint=(0, .3, -1), sw=.24, sz=1.40)


# ---------------------------------------------------------------- the centaurs
@unit("centaur", "Centaur Skirmisher", "enemy")
def centaur(m):
    # light and fast: a lean horse body, a bare-chested horned man-half with a javelin cocked, a quiver of spare javelins on each flank
    centaur_body(m, "hide", "pelt")
    barrel_cloth(m, "team", .62, -.20, k=1.09, steps=4, drops=(.02, .14, .04, .10))
    for sx in (L, R):  # a leather javelin quiver on each flank, the points up out of it (owner 2026-12-22)
        a, b = V((sx * .37, .62, .96)), V((sx * .43, .12, 1.52))
        d = (b - a).normalized()
        m.limb(a, b, .075, .105, "leather", n=6)
        m.limb(b - d * .05, b + d * .02, .118, .118, "cloth_dark", n=6)  # rim
        m.limb(a + d * .22, a + d * .27, .098, .1, "cloth_dark", n=6)  # strap band
        m.limb((sx * .40, .36, 1.28), (0, .30, 1.56), .03, .03, "leather", n=4)  # the strap over the back
        for x, y in ((-.045, -.03), (.045, -.02), (0, .045), (.01, -.05)):
            s = V((x, y, abs(x)))
            m.limb(b + s * .8 - d * .10, b + s + d * .48, .014, .014, "wood", n=3)
            m.limb(b + s + d * .46, b + s + d * .66, .034, 0, "bone", wide=(1, .4))
    with m.at((0, -.64, .56), trunk=True):
        torso(m, ["skin", "skin", "pelt"], bulk=1.12)
        m.limb((.20, -.10, 1.44), (-.14, -.06, .98), .05, .05, "team", wide=(1, .4))  # sash
        skirt(m, "team", 1.52, 1.30, .17, .12, flare=1.5, mud=None, jit=(0, .06, .02, .09))
        beast_head(m, 1.62, s=1.12, mat_="skin", snout=.10, horns=(.10, .16, .20))
        with m.gear("far"):
            arm(m, L, (.28, -.46, 1.30), "skin", "hide", "horn", r=.055, hint=(0, .3, -1), sw=.28)
            hand = arm(m, R, (-.24, .06, 1.66), "skin", "hide", "horn", r=.055, hint=(.4, .6, -.2), sw=.28, elbow=True)
            with m.carry(hand), m.swing(hand), m.loose(LOAD):  # it leaves his hand, and points at the foe whatever the arm does
                bone_spear(m, hand, V((0, -1, .10)), back=.55, front=1.15, head=.26)
        side_arm(m, short_axe, "skin", "hide", "horn", r=.055, right=(-.28, -.30, 1.30), left=(.28, -.40, 1.24), hip=False, sw=.28)


@unit("centaur_lancer", "Centaur Lancer", "enemy")
def centaur_lancer(m):
    m.scale = 1.10
    # a heavy charger: bone-banded barding and a team caparison, a bull-skull helm with great horns, a couched lance
    centaur_body(m, "pelt", "pelt", barrel_mats=["pelt", "horn", "pelt", "horn"])
    barrel_cloth(m, "team", .95, -.18, k=1.15, steps=6, drops=(.05, .22, .08, .27, .12, .20))
    m.blob((0, -.70, 1.34), (.34, .30, .34), "horn", n=6)  # bone chest plate
    with m.at((0, -.64, .56), trunk=True):
        beast_torso(m, ["horn", "bone", "pelt"], bulk=1.38)
        skirt(m, "team", 1.54, 1.22, .22, .15, flare=1.5, mud=None)
        for sx in (L, R):
            m.blob((sx * .36, 0, 1.46), (.17, .15, .11), "bone", n=6)  # bone pauldrons
        m.blob((0, -.02, 1.62), (.14, .15, .16), "bone", n=6)  # skull helm
        m.limb((0, -.10, 1.60), (0, -.28, 1.55), .08, .06, "bone", n=4)
        for sx in (L, R):
            horn(m, (sx * .09, -.02, 1.70), sx, .30, .14, .42, .05)
        arm(m, L, (.34, -.34, 1.28), "pelt", "horn", "horn", r=.07, hint=(0, .3, -1), sw=.32)
        shield_round(m, (.36, -.44, 1.26), r=.25, face="team", yaw=-.3, boss="horn")
        hand = arm(m, R, (-.32, -.34, 1.30), "pelt", "horn", "horn", r=.07, sw=.32)
        bone_spear(m, hand, V((0, -.97, -.08)), back=.9, front=2.5, head=.40, pennant=True)


@unit("centaur_bow", "Centaur Bowman", "enemy")
def centaur_bow(m):
    # lean and tall, swept-back horns, a hooded team mantle, a great horn bow drawn from the stride
    centaur_body(m, "hide", "pelt")
    barrel_cloth(m, "team", .55, -.20, k=1.08, steps=4, drops=(.02, .14, .04, .10))
    with m.at((0, -.64, .56), trunk=True):
        torso(m, ["skin", "pelt", "pelt"], bulk=1.05)
        beast_head(m, 1.62, s=1.1, mat_="skin", snout=.10, horns=(.12, .26, -.22))
        hood(m, "pelt", 1.60)
        skirt(m, "team", 1.54, 1.26, .18, .12, flare=1.3, mud=None, jit=(0, .07, .02, .09, .0, .06, .03, .08))  # a short mantle: the quiver hangs over it
        quiver(m, (.12, .18, .82), (-.12, .19, 1.40), r=.06, arrows=6)
        with m.gear("far"):
            archer_arms(m, ("skin", "hide", "horn"), ("skin", "hide", "horn"), h=1.55, bulge=.30)
        side_arm(m, short_axe, "skin", "hide", "horn", r=.048, right=(-.28, -.30, 1.30), left=(.28, -.40, 1.24), hip=False)


@unit("stampede_lord", "Stampede Lord", "enemy")
def stampede_lord(m):
    m.scale = 1.16
    # the herd's war-chief: a mountain of fur and bone barding, a crown of antlers, a tall team war-banner, a spiked maul
    centaur_body(m, "pelt", "pelt", barrel_mats=["pelt", "horn", "pelt", "horn"])
    barrel_cloth(m, "team", 1.0, -.22, k=1.16, steps=6, drops=(.05, .24, .08, .28, .12, .22))
    m.blob((0, -.70, 1.36), (.37, .32, .38), "horn", n=6)
    spine = []  # spine spikes, rooted .04 into the cloth (its top is an 8-sided ring of k=1.16: apex at x=0, shoulder at .707)
    for x, ys in ((0, (.05, .27, .49, .71, .90)), (.13, (.16, .60)), (-.13, (.38, .82))):
        for y in ys:
            zc, rx, rz = barrel_at(y)
            spine.append((x, y, zc + 1.16 * rz * (1 - .293 * abs(x) / (1.16 * rx * .707)) - .04))
    thorns(m, spine, (0, .25, 1), .18, .035, "bone")
    with m.at((0, -.64, .56), trunk=True):
        beast_torso(m, ["pelt", "fur_pale", "pelt"], bulk=1.6, lean=.08, d=.17)
        skirt(m, "pelt", 1.62, 1.14, .28, .19, flare=1.5, mud=None, jit=(0, .1, .02, .12, .0, .08, .1, .03))  # shaggy mantle
        skirt(m, "team", 1.66, 1.34, .30, .21, cy=.04, flare=1.35, mud=None)
        for sx in (L, R):
            m.blob((sx * .40, -.04, 1.52), (.19, .16, .12), "bone", n=6)
        beast_head(m, 1.62, y=-.07, s=1.2, mat_="pelt", snout=.12, tusks=True, horns=None)
        for sx in (L, R):  # antler crown: two big horns and two tines each
            tip = horn(m, (sx * .05, -.07, 1.69), sx, .36, .26, .44, .06)
            horn(m, (sx * .06, -.05, 1.67), sx, .20, .34, .12, .04, drop=-.05)
        # the war-banner on its pole behind the shoulders
        m.limb((.12, .26, 1.0), (.12, .26, 3.00), .03, .022, "wood", n=5)
        m.plate([(0, 0), (.80, -.05), (.60, -.40), (.80, -.80), (0, -.85)], .02, "team", X((.12, .26, 2.98)) @ RZ)
        m.blob((.12, .26, 3.05), (.07, .07, .09), "bone", n=5)
        arm(m, L, (.40, -.38, 1.28), "pelt", "horn", "horn", r=.08, hint=(0, .3, -1), sw=.36)
        hand = arm(m, R, (-.38, -.40, 1.40), "pelt", "horn", "horn", r=.08, sw=.36)
        iron_mace(m, hand, V((.02, -.55, 1)))


@held
def iron_mace(m, hand, d, reach=1.0):
    """A big flanged mace: a long wooden haft with a leather grip wrap, a steel pommel, a heavy head of eight flanges round an
    iron core with rusted collars and a top spike, all on the haft line from the hand. Returns the head centre."""
    d = V(d).normalized()
    c = V(hand) + d * reach
    m.limb(V(hand) - d * .32, c, .03, .036, "wood", n=5)
    m.limb(V(hand) - d * .12, V(hand) + d * .26, .043, .043, "leather", n=5)  # grip wrap
    m.blob(V(hand) - d * .34, .055, "steel", n=5)  # pommel
    m.limb(c - d * .30, c - d * .12, .04, .10, "steel", n=6)  # socket
    m.blob(c, (.13, .13, .16), "steel", n=6)  # core
    for z in (-.15, .15):  # rusted collars
        m.limb(c + d * z, c + d * (z + .04 * (1 if z > 0 else -1)), .12, .12, "rust", n=8)
    ref = V((1, 0, 0)) if abs(d.x) < .9 else V((0, 1, 0))
    side = d.cross(ref).normalized()
    for k in range(8):  # flanges
        a = k * pi / 4
        v = (side * cos(a) + d.cross(side) * sin(a)).normalized()
        M = Matrix.Translation(c) @ Matrix((v, d.cross(v), d)).transposed().to_4x4()
        m.plate([(.07, -.14), (.21, -.09), (.27, 0), (.21, .09), (.07, .14)], .035, "steel" if k % 2 else "rust", M)
    m.limb(c + d * .15, c + d * .42, .06, 0, "steel", n=6)  # top spike
    return c


# ---------------------------------------------------------------- the hound
@unit("war_hound", "War-Hound", "enemy")
def war_hound(m):
    # a lean, deep-chested war-dog at the bound: bristled spine, a team war-coat on its back, bared teeth
    B = HOUND_BODY
    m.loft([ring_xz(y, zc, rx, rz, 6) for y, zc, rx, rz in B], ["pelt", "fur_pale", "fur_pale", "pelt", "pelt"])
    rings = [ring_xz(y, zc + .03, rx * 1.16, rz * .95, 8) for y, zc, rx, rz in B[1:5]]
    m.loft(rings, ["team"] * 3)  # the coat, over the back and flanks
    m.limb((0, -.42, .80), (0, -.74, .98), .13, .09, "pelt", n=6, wide=(.9, 1.1))  # neck
    m.blob((0, -.78, .99), (.085, .11, .09), "pelt", n=6)  # skull
    m.limb((0, -.82, .98), (0, -1.06, .90), .06, .042, "fur_pale", n=4)  # snout
    m.limb((0, -.86, .90), (0, -1.04, .84), .04, .03, "mud", n=4, wide=(1, .8))  # lower jaw, hanging open
    for sx in (L, R):
        m.limb((sx * .035, -1.00, .91), (sx * .035, -1.02, .86), .012, 0, "bone", n=3)  # fangs
        m.limb((sx * .07, -.76, 1.04), (sx * .12, -.72, 1.19), .035, 0, "pelt", n=3)  # ears
    thorns(m, [(0, y, hound_back(y) - .025) for y in HOUND_SPINE], (0, .35, 1), .13, .026, "pelt")  # bristles, rooted in the coat, leaning back
    for i, (fx, fy, fz) in enumerate(HOUND_STAND):
        front = i < 2
        hip = V((fx * 1.1, -.36 if front else .60, .56))
        kn, ft = ik(hip, V((fx, fy, fz)), .30, .32, (0, -.6 if front else 1, 0))
        with m.part(MOUNT_FL + i, hip):
            m.limb(hip, kn, .065 if front else .075, .042, "pelt")
            m.limb(kn, ft, .04, .03, "pelt")
            m.limb(ft, ft + V((0, -.07, -.05)), .035, 0, "bone", n=3)  # paw and claws
    m.limb((0, .66, .74), (0, .98, .80), .04, .025, "pelt", n=4)  # tail
    m.limb((0, .98, .80), (0, 1.18, .98), .025, 0, "pelt", n=4)


# ---------------------------------------------------------------- the mangonel (phase 7 Task 14)
@unit("mangonel", "Mangonel", "player")
def mangonel(m):
    # a torsion stone-thrower on four wheels, cocked: the arm laid back with a stone in its cup, a padded stop beam in the
    # band's colour up front, a twisted rope skein at the pivot, a windlass at the rear and a crew of two
    for sx in (L, R):
        m.box((sx * .78, .30, .66), (.20, 3.8, .22), "wood")                 # side beams
        for y in (-1.2, 1.5):
            wheel(m, (sx * 1.00, y, .46))
            m.limb((0, y, .46), (sx * 1.00, y, .46), .05, .05, "wood", n=5)  # its half of the axle
        m.limb((sx * .78, -.75, .70), (sx * .52, -.55, 2.15), .09, .08, "wood", n=4)  # uprights
        m.limb((sx * .78, .45, .70), (sx * .60, -.45, 1.85), .07, .06, "wood", n=4)   # braces
        m.box((sx * .78, .85, .95), (.26, .34, .40), "wood")                 # skein housings
    for y in (-1.2, 1.5):
        m.limb((-1.0, y, .46), (1.0, y, .46), .05, .05, "rust", n=6)         # axles
    for y in (-1.6, -.4, .85, 2.05):
        m.box((0, y, .70), (1.5, .16, .14), "wood")                          # cross beams
    m.box((0, -.55, 2.18), (1.25, .22, .22), "wood")                          # stop beam ...
    m.box((0, -.42, 2.12), (1.0, .14, .30), "team")                          # ... and its padding
    m.limb((-.66, .85, .95), (.66, .85, .95), .16, .16, "leather", n=6)      # the twisted rope skein
    for x in (-.4, 0.0, .4):
        m.limb((x, .79, .95), (x, .91, .95), .175, .175, "rust", n=6)        # iron bands on it
    with m.part(ENGINE_ARM, (0, .85, .95)):                                  # the arm swings round the skein
        m.limb((0, .85, .95), (0, 2.55, 1.30), .10, .07, "wood", n=5)        # the arm, laid back
        m.blob((0, 2.70, 1.38), (.26, .26, .12), "leather", n=6)             # the cup ...
        with m.loose(LOAD):
            m.blob((0, 2.70, 1.52), .19, "mail", n=6)                        # ... and its stone
    m.limb((-.78, 2.05, .95), (.78, 2.05, .95), .09, .09, "wood", n=6)       # windlass
    for sx in (L, R):
        m.box((sx * .86, 2.05, .95), (.06, .06, .55), "wood")                # its handles
    m.limb((0, 2.05, .95), (0, 2.55, 1.28), .015, .015, "cloth", n=3)        # the pull rope
    for sx in (L, R):  # a handspike through the windlass, in both of a man's hands
        m.limb((sx * .78, 2.05, .95), (sx * 1.44, 2.05, 1.07), .03, .025, "wood", n=4)
    ram_crew(m, (-1.12, 2.45, 0))
    ram_crew(m, (1.12, 2.45, 0))



# ---------------- Hero types (phase D Part 2 Task 6)
# Five foot leaders from the kit's parts, each with its own helmet, cloak and weapon. They are drawn bigger than a
# trooper (UnitRenderer.HERO_SCALE) and carry a team-colour cloak so they read as the faction's.
@unit("marshal", "Marshal", "player")
def marshal(m):
    m.scale = FOOT * 1.06
    # an old field marshal: full plate, a wide plumed kettle helm, a team cloak, a heater shield and a raised arming sword
    legs(m, trousers=("cloth_dark", "cloth_dark"), shin=("steel", "steel"), boots=("steel", "steel"), stance=.18, fy=(-.12, .10), r=.08)
    torso(m, ["steel", "steel", "steel"], bulk=1.18, d=.135)
    belt(m, "leather", w=.40, d=.26)
    tabard(m, "team", zt=1.47, zb=.55, w=.17)
    skirt(m, "team", 1.50, .30, .20, .15, cy=.12, n=8, flare=1.45, mud=None, jit=(0, .1, .03, .16, .05, .12, .02, .08))  # long cloak
    m.limb((0, 0, 1.47), (0, 0, 1.58), .17, .13, "steel", n=6)
    head(m, 1.62)
    kettle(m, 1.68, 1.35)
    m.plate([(-.04, 0), (.04, 0), (.07, .30), (-.03, .40), (-.08, .26)], .03, "team", X((0, -.01, 1.88)) @ RZ)  # tall plume
    for sx in (L, R):
        m.blob((sx * .34, 0, 1.47), (.17, .15, .10), "steel", n=6)
    arm(m, L, (.30, -.30, 1.15), "steel", "steel", "steel", r=.058)
    shield_heater(m, (.34, -.38, 1.10), w=.24, h=.36, yaw=-.30)
    hand = arm(m, R, (-.26, -.34, 1.36), "steel", "steel", "steel", r=.058, hint=(-.4, .5, -1))
    sword(m, hand, V((0, -.2, 1)), blade=.85)


@unit("ranger", "Ranger", "player")
def ranger(m):
    m.scale = FOOT * 1.02
    # a woodland captain: green-brown leathers, a deep hood, a long cloak, a tall bow and a full quiver
    legs(m, trousers=("leather", "leather"), boots=("leather", "mud"), stance=.17, fy=(-.12, .10))
    torso(m, ["leather", "padded", "leather"], bulk=1.02)
    belt(m, "leather", w=.34, d=.23)
    skirt(m, "team", 1.48, .45, .19, .14, cy=.10, n=8, flare=1.40, mud=None, jit=(0, .12, .04, .18, .06, .14, .0, .1))  # cloak
    head(m, 1.61)
    hood(m, "cloth_dark", 1.61)
    m.limb((0, -.015, 1.43), (0, -.02, 1.53), .125, .095, "cloth_dark", n=8)  # a scarf wound close round the neck
    quiver(m, (.12, .20, 1.10), (.10, .22, 1.52), arrows=3)
    quiver(m, (-.12, .20, 1.10), (-.10, .22, 1.50), arrows=3, mat_="rust")
    hl = arm(m, L, (.22, -.42, 1.28), "cloth_dark", "leather", "leather", r=.05, hint=(.3, .3, -1))
    bow(m, hl, h=1.55, bulge=.22)
    arm(m, R, (-.14, -.20, 1.34), "cloth_dark", "leather", "leather", r=.05, hint=(-.4, .5, -1))
    m.box((.205, -.10, .93), (.04, .03, .20), "bone")  # a hunting knife at the hip


@unit("ash_prophet", "Ash Prophet", "enemy")
def ash_prophet(m):
    m.scale = FOOT * 1.08
    # a gaunt old prophet in an ash-grey robe and a team mantle, a staff crowned with a ring of ash round a living coal, a skull-charm on a cord
    cult_robe(m, "ash", .33, .16, .22, stoop=.06, hemmat="char")
    skirt(m, "team", 1.44, 1.00, .24, .16, cy=-.04, n=8, flare=1.6, mud=None, jit=(0, .09, .02, .12, .04, .1, .0, .07))
    with m.at((0, -.05, 0)):
        head(m, 1.60, "skin")
        hood(m, "char", 1.62)
    m.box((0, -.15, 1.60), (.10, .02, .03), "ember")
    hand = V((-.27, -.34, 1.18))
    arm(m, R, hand, "ash", "ash", "skin", r=.05, hint=(-.5, .4, -1))
    with m.carry(hand):
        cult_staff(m, (-.27, -.30, 0), (-.27, -.38, 2.40))
        m.limb(V((-.27, -.38, 2.40)) + V((-.20, 0, 0)), V((-.27, -.38, 2.40)) + V((.20, 0, 0)), .02, .02, "char", n=4)  # the ring of ash (a bar seen end-on reads as a ring from above)
        for a in range(8):
            t = a * pi / 4
            m.blob(V((-.27 + .20 * cos(t), -.38, 2.40 + .20 * sin(t))), .035, "ash", n=4)
            u = t + pi / 4
            m.limb((-.27 + .20 * cos(t), -.38, 2.40 + .20 * sin(t)), (-.27 + .20 * cos(u), -.38, 2.40 + .20 * sin(u)), .014, .014, "char", n=4)
        cult_flame(m, (-.27, -.38, 2.34), h=.30, r=.07)
    hl = V((.26, -.44, 1.30))
    arm(m, L, hl, "ash", "ash", "skin", r=.05, hint=(.5, .4, -1))
    cult_chain(m, (.14, -.19, 1.40), (-.14, -.19, 1.40), sag=.12, n=6, r=.012, mat_="bone")
    m.blob((0, -.20, 1.24), .035, "bone", n=4)


@unit("pyre_marshal", "Pyre Marshal", "enemy")
def pyre_marshal(m):
    m.scale = FOOT * 1.10
    # the zealots' warleader: a sallow smock under scorched iron plate, a horned iron helm, a tall shield with the burning sun and a heavy war axe
    legs(m, trousers=("sallow_dark", "sallow"), boots=("char", "mud"), stance=.18, fy=(-.12, .12), r=.075)
    torso(m, ["steel", "steel", "sallow"], bulk=1.18, d=.14)
    skirt(m, "sallow", 1.00, .44, .19, .14, flare=1.35, jit=(0, .1, .02, .13, .04, .1, .01, .07))
    belt(m, "leather", w=.38, d=.25)
    for sx in (L, R):
        m.blob((sx * .35, 0, 1.46), (.17, .15, .11), "char", n=6)
    head(m, 1.62)
    m.lathe([(.14, -.07), (.15, .05), (.12, .13), (0, .17)], 6, "steel", X((0, -.01, 1.64)))
    m.box((0, -.14, 1.62), (.13, .02, .03), "ember")
    cult_horns(m, (0, 0, 1.76), sx_out=.16, up=.30)
    hr, hl = V((-.30, -.30, 1.18)), V((.28, -.34, 1.22))
    arm(m, R, hr, "sallow", "steel", "skin", r=.06, hint=(-.4, .5, -1))
    arm(m, L, hl, "sallow", "steel", "skin", r=.06, hint=(.4, .5, -1))
    war_axe(m, hr, s=1.35)
    cult_shield(m, hl + V((.03, -.09, .02)), yaw=.18)


@unit("veil_mother", "Veil Mother", "enemy")
def veil_mother(m):
    m.scale = FOOT * 1.04
    # a tall veiled matriarch: a dark robe, a team veil falling from a gold-pinned hood, a staff hung with a lamp and called imps' horns on her brow
    cult_robe(m, "sallow_dark", .34, .16, .22, stoop=.03, hemmat="char")
    m.box((0, -.150, .76), (.13, .02, .66), "sallow", rot=(.05, 0, 0))
    skirt(m, "team", 1.44, 1.02, .24, .16, n=8, flare=1.55, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))
    head(m, 1.62)
    hood(m, "sallow_dark", 1.63, veiled=True)
    m.plate([(-.14, .14), (.14, .14), (.20, -.34), (.10, -.38), (0, -.30), (-.10, -.39), (-.20, -.32)], .02, "team", X((0, -.14, 1.59)))
    m.plate([(-.22, .0), (.22, .0), (.30, -.50), (0, -.40), (-.30, -.48)], .02, "team", X((0, .09, 1.52)))
    cult_horns(m, (0, 0, 1.73), sx_out=.12, up=.25, mat_="bone")
    hand = V((-.28, -.32, 1.12))
    arm(m, R, hand, "sallow_dark", "bone", "bone", r=.05, hint=(-.5, .4, -1))
    with m.carry(hand):
        cult_staff(m, (-.28, -.28, .30), (-.28, -.34, 2.05))
        m.blob(V((-.28, -.36, 2.12)), .09, "bone", n=6)
        m.blob(V((-.28, -.445, 2.12)), (.04, .02, .04), "char", n=5)
        m.limb(V((-.28, -.34, 1.90)), V((-.28, -.40, 1.72)), .01, .01, "steel", n=3)
        m.blob(V((-.28, -.40, 1.64)), .07, "ember", n=5)  # a hanging lamp of embers
    hl = V((.24, -.48, 1.32))
    arm(m, L, hl, "sallow_dark", "bone", "bone", r=.05, hint=(.5, .4, -1))
    with m.carry(hl):
        for k in (-1, 0, 1):
            m.limb(hl, hl + V((k * .04, -.10, .08)), .012, 0, "bone", n=3)


@unit("cairn_lord", "Cairn Lord", "enemy")
def cairn_lord(m):
    m.scale = FOOT * 1.10
    # a barrow king: rusted plate over bone, a horned crown-helm, a long tattered cloak and a notched greatsword
    legs(m, trousers=("cloth_dark", "mud"), shin=("rust", "rust"), boots=("rust", "mud"), stance=.19, fy=(-.13, .12), r=.08)
    torso(m, ["rust", "rust", "steel"], bulk=1.24, d=.14)
    for i, y in enumerate((-.13, -.14, -.13)):  # ribs showing through the breastplate
        m.limb((-.12, y, 1.18 + i * .07), (.12, y, 1.18 + i * .07), .014, .014, "bone", n=3)
    belt(m, "leather", w=.42, d=.27)
    skirt(m, "team", 1.50, .26, .20, .15, cy=.12, n=8, flare=1.55, mud=None, jit=(0, .14, .03, .2, .06, .16, .0, .11))
    for sx in (L, R):
        m.blob((sx * .37, 0, 1.47), (.19, .16, .12), "rust", n=6)
        m.limb((sx * .40, 0, 1.55), (sx * .46, 0, 1.78), .05, 0, "bone", n=4)  # a spike of bone on each pauldron
    m.limb((0, 0, 1.47), (0, 0, 1.58), .18, .14, "rust", n=6)
    head(m, 1.63, "flesh_dead")
    m.lathe([(.14, -.08), (.15, .05), (.12, .13), (0, .17)], 6, "rust", X((0, -.01, 1.66)))
    m.box((0, -.140, 1.64), (.15, .02, .03), "glow")  # a green slit of light
    for sx in (L, R):  # two great horns
        m.limb((sx * .13, 0, 1.76), (sx * .26, -.04, 1.88), .04, .03, "bone", n=4)
        m.limb((sx * .26, -.04, 1.88), (sx * .24, -.14, 2.06), .03, 0, "bone", n=4)
    with wield(m, "great", ("rust", "rust", "steel"), ("rust", "bone", "steel"), r=.06) as (h, d, edge):
        g = h - d * .26
        m.limb(g, g + d * .40, .022, .022, "leather", n=4)
        m.limb(g + d * .40 - edge * .15, g + d * .40 + edge * .15, .02, .02, "rust")
        great_blade(m, g + d * .43, d, edge, 1.20, .22, .05, "rust")
    m.blob((.23, -.16, .93), (.055, .05, .06), "bone", n=5)


@unit("pale_herald", "Pale Herald", "enemy")
def pale_herald(m):
    m.scale = FOOT * 1.06
    # a gaunt herald of the grave: a long pale gown, a tall bone mitre, a lantern pole held high that calls the dead
    n = 8
    jit = (0, .12, .04, .18, .06, .14, .0, .09)
    bot = [p + V((0, 0, jit[i])) for i, p in enumerate(ring(0, .02, .0, .36, .32, n))]
    mid = ring(0, .02, .18, .30, .26, n)
    top = ring(0, .0, .90, .17, .13, n)
    sh = ring(0, -.08, 1.30, .23, .14, n)
    nk = ring(0, -.16, 1.42, .09, .08, n)
    m.loft([bot, mid, top, sh, nk], ["mud", "bone", "cloth", "bone"])
    m.box((0, -.16, 1.0), (.14, .02, .90), "team", rot=(.08, 0, 0))
    skirt(m, "team", 1.46, 1.10, .22, .16, cy=-.06, n=8, flare=1.6, mud=None, jit=(0, .09, .02, .12, .05, .1, .0, .07))  # mantle
    head(m, 1.60, "bone")
    m.box((0, -.118, 1.58), (.11, .02, .035), "mud")
    m.lathe([(.135, 0), (.12, .12), (.07, .36), (.02, .56), (0, .62)], 6, "bone", X((0, -.14, 1.67), (-.18, 0, 0)))  # taller mitre
    m.box((0, -.21, 1.84), (.06, .02, .20), "team", rot=(-.18, 0, 0))
    hr = arm(m, R, (-.28, -.36, 1.42), "bone", "bone", "bone", r=.048, hint=(-.5, .4, -1))
    lantern_pole(m, hr, V((0, -.05, 1)), back=1.0, front=1.05)
    arm(m, L, (.22, -.34, 1.18), "bone", "bone", "bone", r=.048, hint=(.5, .4, -1))
    m.box((.22, -.40, 1.22), (.15, .04, .20), "leather", rot=(.2, 0, 0))  # a book of names


@unit("grave_warden", "Grave Warden", "enemy")
def grave_warden(m):
    m.scale = FOOT * 1.04
    # a hulking tomb-keeper: a ragged hood and mantle, a sack-cloth apron, a round iron shield and a great spade-axe
    legs(m, trousers=("cloth_dark", "mud"), shin=("mail", "rot"), boots=("mud", "leather"), stance=.18, fy=(-.12, .11), r=.082)
    torso(m, ["mail", "cloth", "mail"], bulk=1.28, d=.14)
    belt(m, "leather", w=.44, d=.28)
    skirt(m, "cloth", 1.00, .40, .18, .14, n=7, flare=1.3, jit=(0, .1, .02, .08, .12, .01, .06))  # apron
    skirt(m, "team", 1.52, 1.12, .24, .17, n=8, flare=1.35, mud=None, jit=(0, .08, .02, .1, .04, .09, .0, .06))  # mantle
    head(m, 1.61, "flesh_dead")
    hood(m, "cloth_dark", 1.62)
    for sx in (L, R):
        m.blob((sx * .35, 0, 1.47), (.17, .15, .10), "mail", n=6)
    m.limb((0, 0, 1.47), (0, 0, 1.58), .18, .14, "mail", n=6)
    arm(m, L, (.30, -.32, 1.12), "mail", "rust", "leather", r=.06)
    shield_round(m, (.36, -.40, 1.10), r=.30, face="team", yaw=-.25, boss="steel")
    hr = arm(m, R, (-.22, -.30, 1.10), "mail", "mail", "leather", r=.06, hint=(-.4, .5, -1))
    polearm(m, hr, V((.05, -.35, .93)), back=.8, front=1.5, head="halberd")


# ---------------- The Beasts' heroes and siege engine (phase 8 Part 3 Task 4)
def boulder(m, c, r=.16):
    """A rough grey rock at centre c: a chipped blob with a couple of flinty facets and grit. Returns c."""
    m.blob(V(c), (r, r * .92, r * .88), "stone", n=6)
    for k in range(3):
        a = k * 2.1
        p = V(c) + V((cos(a) * r * .7, sin(a) * r * .55, r * .45))
        m.limb(p, p + V((cos(a) * r * .5, sin(a) * r * .35, r * .3)), r * .3, 0, "grey", n=4)
    return c


# ---------------------------------------------------------------- The Sun-Forged Crown (note 72)
@unit("musketeer", "Musketeer", "player")
def musketeer(m):
    m.scale = FOOT
    # the Crown's gun line, 17th century: buff coat over breeches, sash in the band's colour, wide felt hat with a plume, a bandolier of
    # wooden charges over the left shoulder, a matchlock with a long barrel
    legs(m, trousers=("cloth_dark", "cloth"), boots=("leather", "leather"), stance=.17, fy=(-.11, .11))
    torso(m, ["padded", "padded", "padded"], bulk=1.02)
    skirt(m, "padded", 1.00, .66, .175, .13, n=8, flare=1.3)
    belt(m, "leather", w=.35, d=.24)
    for sy in (-1, 1):  # sash from the left shoulder to the right hip, on the chest and on the back: three points, or the chest swallows it
        path = [(.17, sy * .085, 1.475), (.02, sy * .142, 1.27), (-.17, sy * .112, 1.03)]
        for a, b in zip(path, path[1:]):
            m.limb(a, b, .034, .034, "team", n=4, wide=(1.5, .7))
    for sy in (-1, 1):  # bandolier over the other shoulder, across the sash, chest and back
        path = [V((-.17, sy * .090, 1.475)), V((-.02, sy * .158, 1.27)), V((.17, sy * .125, 1.04))]
        for a, b in zip(path, path[1:]):
            m.limb(a, b, .022, .022, "leather", n=4, wide=(1.4, .6))
    for x in (-.17, .17):  # both straps go over the shoulder
        m.limb((x, -.095, 1.475), (x, .095, 1.475), .028, .028, "leather" if x < 0 else "team", n=4, wide=(1.3, .7))
    path = [V((-.17, -.090, 1.475)), V((-.02, -.158, 1.27)), V((.17, -.125, 1.04))]
    for a, b in zip(path, path[1:]):
        for t in (.3, .6, .9):  # the charges hang from it
            c = a.lerp(b, t)
            m.limb(c + V((0, -.008, .008)), c + V((0, -.016, -.085)), .017, .014, "wood", n=5)
    m.limb((0, 0, 1.44), (0, 0, 1.53), .15, .10, "cloth", n=8)                                     # falling collar
    head(m, 1.62)
    felt_hat(m, 1.70)
    with m.gear("far"):
        with wield(m, "crossbow", ("padded", "padded", "leather"), ("padded", "padded", "leather"), r=.052) as (g, d, edge):
            musket(m, g + V((0, .22, .03)), d)
        ramrod(m, g + d * .26, .80)
    side_arm(m, short_sword(), "padded", "padded", "leather")


def ramrod(m, hand, length):
    """The plain rod the free hand rams with (GameData.ANIM `spare`): wood with a blunt brass end, no arrow. It lies under the barrel at rest."""
    h, d = V(hand), V((0, -1, 0))
    with m.part(BODY, h), m.swing(h), m.loose(SPARE):
        m.limb(h - d * .03, h + d * (length - .05), .010, .010, "wood", n=5)
        m.limb(h + d * (length - .05), h + d * length, .014, .014, "brass", n=6)


def felt_hat(m, z, s=1.0, plume="team"):
    """Wide-brimmed felt hat, one side of the brim turned up, a plume in the band's colour lying back over it."""
    m.lathe([(.25 * s, .010), (.12 * s, .0), (.115 * s, .035)], 10, "cloth_dark", X((0, -.01, z)))
    m.lathe([(.118 * s, .0), (.105 * s, .09), (.075 * s, .125), (0, .13)], 8, "cloth_dark", X((0, -.01, z)))
    m.limb((0, -.01, z + .01), (0, -.01, z + .035), .124 * s, .120 * s, "leather", n=8)            # hat band
    m.limb((.11 * s, -.06, z + .04), (.15 * s, .10, z + .11), .022, .040, plume, n=5, wide=(.5, 1))
    m.limb((.15 * s, .10, z + .11), (.12 * s, .27, z + .05), .040, .012, plume, n=5, wide=(.5, 1))


def musket(m, butt, d, length=1.36):
    """Matchlock with the butt at `butt`, aimed along d: walnut stock under a long barrel, lock and match, ramrod in its groove."""
    g, d = V(butt), V(d).normalized()
    up = V((0, 0, 1)) - d * d.z
    m.limb(g, g + d * .20, .060, .034, "wood", n=4, wide=(.6, 1.2))              # butt
    m.limb(g + d * .18, g + d * (length - .10), .030, .022, "wood", n=4, wide=(.9, 1.2))  # fore stock
    m.limb(g + d * .26 + up * .034, g + d * length + up * .034, .021, .017, "steel", n=6)  # barrel
    m.limb(g + d * (length - .04) + up * .034, g + d * length + up * .034, .024, .024, "steel", n=6)
    m.box(g + d * .30 + up * .02 + V((-.032, 0, 0)), (.02, .13, .05), "steel")   # lock plate ...
    m.limb(g + d * .33 + up * .04 + V((-.045, 0, 0)), g + d * .27 + up * .09 + V((-.045, 0, 0)), .009, .009, "rust", n=4)  # ... and the cock
    m.blob(g + d * .27 + up * .095 + V((-.045, 0, 0)), .013, "lamp", n=4)        # burning match in it


def morion(m, z, s=1.0, plume="team"):
    """The Crown's infantry helmet: a high comb over a brim that rises to a point before and behind."""
    m.lathe([(.135 * s, .0), (.13 * s, .07), (.09 * s, .15), (0, .18)], 8, "steel", X((0, -.01, z)))
    m.plate([(-.15 * s, .06), (.15 * s, .06), (.10 * s, .22), (0, .27), (-.10 * s, .22)], .018, "steel", X((0, -.01, z)) @ RZ)  # comb
    for sy in (-1, 1):
        m.limb((0, -.01 + sy * .08, z + .005), (0, -.01 + sy * .27 * s, z + .055), .17 * s, .02, "steel", n=6, wide=(.14, 1))  # brim
    m.limb((.06, .10, z + .06), (.09, .26, z + .13), .030, .012, plume, n=5, wide=(.5, 1))


def cuirass(m, z=1.27):
    """Breast and back plate with a ridge in front, tassets over the thighs."""
    m.limb((0, 0, z - .20), (0, 0, z + .16), .20, .235, "steel", n=8, wide=(1, .72))
    m.limb((0, -.155, z - .19), (0, -.185, z + .10), .030, .020, "steel", n=4)
    for sx in (L, R):
        m.box((sx * .12, -.13, z - .33), (.19, .035, .24), "steel", rot=(.14, 0, 0))


@held
def pistol(m, grip, d, length=.42):
    """Wheel-lock pistol: a drooping butt with a round pommel in the fist, the barrel along d."""
    g, d = V(grip), V(d).normalized()
    up = V((0, 0, 1)) - d * d.z
    m.limb(g + d * .06 + up * .03, g - d * .07 - up * .07, .024, .022, "wood", n=5)
    m.blob(g - d * .08 - up * .08, (.032, .032, .032), "brass", n=5)
    m.limb(g + d * .04 + up * .035, g + d * (length - .06) + up * .035, .024, .018, "wood", n=4)
    m.limb(g + d * .06 + up * .058, g + d * length + up * .058, .017, .015, "steel", n=6)
    m.limb(g + d * .10 + up * .045 + V((-.03, 0, 0)), g + d * .10 + up * .045 + V((-.012, 0, 0)), .034, .034, "steel", n=8)  # the wheel


@unit("pikeman", "Pikeman", "player")
def pikeman(m):
    m.scale = FOOT
    # the wall before the guns: morion, breastplate and tassets over a buff coat, a pike of five metres in both hands
    legs(m, trousers=("cloth_dark", "cloth"), boots=("leather", "leather"), stance=.18, fy=(-.13, .11), r=.075)
    torso(m, ["padded", "padded", "padded"], bulk=1.04)
    skirt(m, "team", 1.02, .70, .175, .13, n=8, flare=1.32)
    cuirass(m)
    belt(m, "leather", w=.36, d=.25)
    m.limb((0, 0, 1.44), (0, 0, 1.54), .15, .10, "cloth", n=8)
    head(m, 1.62)
    morion(m, 1.70)
    with wield(m, "pole", ("padded", "padded", "leather"), ("padded", "padded", "leather"), r=.054) as (g, d, edge):
        polearm(m, g, d, back=1.15, front=3.45, head="spear", r=.024)


@unit("swordbearer", "Swordbearer", "player")
def swordbearer(m):
    m.scale = FOOT
    # sword and target: goes under the pikes; morion, cuirass, a steel-rimmed round shield in the band's colour
    legs(m, trousers=("cloth", "cloth_dark"), boots=("leather", "leather"), stance=.18, fy=(-.13, .11), r=.075)
    torso(m, ["padded", "padded", "padded"], bulk=1.06)
    skirt(m, "cloth_dark", 1.02, .70, .175, .13, n=8, flare=1.32)
    cuirass(m)
    belt(m, "team", w=.37, d=.26)
    m.limb((0, 0, 1.44), (0, 0, 1.54), .15, .10, "cloth", n=8)
    head(m, 1.62)
    morion(m, 1.70, 1.04)
    hand = arm(m, R, (-.27, -.30, 1.20), "padded", "padded", "leather", r=.054)
    sword(m, hand, V((0, -.45, .90)), blade=.92)
    arm(m, L, (.28, -.30, 1.10), "padded", "padded", "leather", r=.054)
    shield_round(m, (.30, -.40, 1.10), r=.33, face="team", yaw=-.15, boss="brass")


@unit("grenadier", "Grenadier", "player")
def grenadier(m):
    m.scale = FOOT * 1.04
    # a big man with a tall cap instead of a hat, which would be in the way of his arm; a satchel of iron grenades, a burning match on his chest
    legs(m, trousers=("cloth_dark", "cloth_dark"), boots=("leather", "leather"), stance=.18, fy=(-.12, .11), r=.078)
    torso(m, ["padded", "padded", "padded"], bulk=1.10)
    skirt(m, "team", 1.03, .62, .18, .135, n=8, flare=1.3)
    belt(m, "leather", w=.37, d=.26)
    for sy in (-1, 1):  # the satchel's strap, chest and back, over the right shoulder
        path = [(-.17, sy * .095, 1.475), (.0, sy * .160, 1.27), (.19, sy * .125, 1.02)]
        for a, b in zip(path, path[1:]):
            m.limb(a, b, .026, .026, "leather", n=4, wide=(1.4, .6))
    m.limb((-.17, -.10, 1.475), (-.17, .10, 1.475), .028, .028, "leather", n=4, wide=(1.3, .7))
    m.box((.25, .03, .90), (.12, .26, .22), "leather")
    m.box((.255, .03, 1.00), (.14, .28, .05), "leather")
    m.limb((0, 0, 1.44), (0, 0, 1.54), .15, .10, "cloth", n=8)
    head(m, 1.62)
    m.lathe([(.135, .0), (.13, .08), (.08, .24), (0, .36)], 8, "team", X((0, -.01, 1.70)))  # tall cap ...
    m.lathe([(.145, -.01), (.145, .06), (.125, .065)], 8, "hide", X((0, -.01, 1.70)))       # ... with a fur band
    with m.gear("far"):
        hand = arm(m, R, (-.29, -.20, 1.08), "padded", "padded", "leather", r=.056)
        with m.carry(hand), m.loose(LOAD):
            grenade(m, hand + V((0, -.02, -.07)))
        arm(m, L, (.25, -.24, 1.04), "padded", "padded", "leather", r=.056)
    side_arm(m, short_sword(), "padded", "padded", "leather", r=.056)


def grenade(m, c):
    m.blob(c, (.060, .060, .060), "char", n=8)
    m.limb(c + V((0, 0, .05)), c + V((0, 0, .09)), .018, .014, "wood", n=5)
    m.blob(c + V((0, 0, .10)), .016, "lamp", n=4)


@unit("pistoleer", "Pistoleer", "player")
def pistoleer(m):
    # light horse of the Crown: rides up, fires, turns away and loads; buff coat, wide hat, a pair of holsters before the saddle
    horse(m, "hide", poll=(-1.10, 1.80), muzzle=(-1.50, 1.38))
    barrel_cloth(m, "team", .55, -.45, k=1.09, steps=4, drops=(.02, .10, .02, .10))
    m.box((0, .06, 1.52), (.28, .46, .08), "leather")
    for sx in (L, R):
        m.limb((sx * .20, -.30, 1.56), (sx * .32, -.24, 1.24), .055, .035, "leather", n=5)  # holster
    with m.at((0, 0, .66)):
        seat(m, sx_leg=.34, foot_y=-.06)
        torso(m, ["padded", "padded", "padded"], bulk=.98)
        skirt(m, "padded", 1.0, .80, .16, .12, flare=1.25)
        belt(m, "team", w=.33, d=.23)
        m.limb((0, 0, 1.44), (0, 0, 1.53), .145, .10, "cloth", n=8)
        head(m, 1.62)
        felt_hat(m, 1.70, .92)
        with m.gear("far"):
            arm(m, L, (.14, -.42, 1.10), "padded", "padded", "leather", r=.048, hint=(0, .2, -1))
            hand = arm(m, R, (-.24, -.50, 1.36), "padded", "padded", "leather", r=.048)
            pistol(m, hand, V((0, -1, .02)))
        side_arm(m, short_sword(blade=.75), "padded", "padded", "leather", r=.048, right=(-.28, -.30, 1.30), left=(.16, -.42, 1.10), hip=False)


@unit("cuirassier", "Cuirassier", "player")
def cuirassier(m):
    m.scale = 1.04
    # heavy horse of the Crown: three-quarter armour, closed burgonet, a long straight sword; the horse bare but for a cloth
    horse(m, "hide")
    barrel_cloth(m, "team", .80, -.55, k=1.13, steps=6, drops=(.05, .16, .16, .16, .16, .05))
    m.box((0, .08, 1.55), (.36, .54, .10), "leather")
    with m.at((0, 0, .70)):
        seat(m, sx_leg=.39, foot_y=-.06, trousers="steel", boots="leather")
        torso(m, ["steel", "steel", "steel"], bulk=1.12, d=.13)
        skirt(m, "cloth_dark", 1.03, .78, .18, .13, flare=1.28)
        cuirass(m)
        for sy in (-1, 1):  # sash over the armour, chest and back
            path = [(.18, sy * .115, 1.475), (.0, sy * .205, 1.27), (-.19, sy * .165, 1.04)]
            for a, b in zip(path, path[1:]):
                m.limb(a, b, .036, .036, "team", n=4, wide=(1.5, .7))
        m.limb((.18, -.12, 1.475), (.18, .12, 1.475), .036, .036, "team", n=4, wide=(1.3, .7))
        belt(m, "leather", w=.38, d=.27)
        m.limb((0, 0, 1.45), (0, 0, 1.56), .16, .12, "steel", n=8)
        head(m, 1.62)
        m.lathe([(.14, -.09), (.15, .06), (.12, .15), (0, .20)], 8, "steel", X((0, -.01, 1.64)))
        m.box((0, -.15, 1.64), (.17, .02, .026), "mud")
        m.box((0, -.16, 1.70), (.20, .10, .018), "steel", rot=(.25, 0, 0))  # peak
        m.limb((0, .10, 1.82), (0, .32, 1.76), .05, .02, "team", n=5, wide=(.5, 1))
        for sx in (L, R):
            m.blob((sx * .285, 0, 1.42), (.115, .13, .095), "steel", n=8)
        arm(m, L, (.16, -.44, 1.12), "steel", "steel", "leather", r=.054, hint=(0, .2, -1))
        hand = arm(m, R, (-.27, -.30, 1.30), "steel", "steel", "leather", r=.054)
        sword(m, hand, V((-.03, -.50, .75)), blade=1.0)


@unit("engineer", "Engineer", "player")
def engineer(m):
    m.scale = FOOT
    # the man who keeps the machines alive: rolled sleeves, leather apron, goggles up on a flat cap, a long wrench in the fist, a tool bag
    legs(m, trousers=("cloth_dark", "cloth"), boots=("leather", "leather"), stance=.15, fy=(-.09, .09))
    torso(m, ["cloth", "cloth", "cloth"], bulk=1.02)
    skirt(m, "leather", 1.05, .52, .165, .13, n=8, flare=1.22)
    m.box((0, -.150, 1.24), (.27, .035, .38), "leather")  # bib of the apron ...
    for sx in (L, R):                                      # ... its straps go over the shoulders and meet at the back
        path = [(sx * .11, -.155, 1.42), (sx * .13, 0, 1.485), (sx * .10, .135, 1.36), (0, .145, 1.06)]
        for a, b in zip(path, path[1:]):
            m.limb(a, b, .020, .020, "leather", n=4, wide=(1.3, .7))
    belt(m, "team", w=.36, d=.27)
    m.limb((0, 0, 1.44), (0, 0, 1.53), .145, .10, "team", n=8)  # neckerchief in the band's colour
    m.box((.25, .02, .90), (.12, .24, .18), "leather")          # tool bag, a hammer and tongs look out
    m.limb((.25, -.04, .92), (.25, -.04, 1.10), .012, .012, "wood", n=5)
    m.box((.25, -.04, 1.11), (.05, .12, .045), "steel")
    m.limb((.25, .07, .92), (.25, .07, 1.08), .013, .010, "steel", n=5)
    head(m, 1.62)
    m.lathe([(.145, .0), (.15, .04), (.10, .085), (0, .095)], 9, "cloth_dark", X((0, -.01, 1.70)))  # flat cap
    m.box((0, -.17, 1.715), (.18, .10, .018), "cloth_dark", rot=(.15, 0, 0))                         # its peak
    for sx in (L, R):
        m.limb((sx * .05, -.135, 1.765), (sx * .05, -.175, 1.77), .036, .036, "brass", n=8)            # goggles
    hand = arm(m, R, (-.29, -.30, 1.06), "cloth", "skin", "leather", r=.052)
    wrench(m, hand, V((0, -.55, .83)))
    arm(m, L, (.26, -.28, 1.04), "cloth", "skin", "leather", r=.052)


@held
def wrench(m, grip, d, length=.62):
    """A long iron wrench: the bar through the fist, an open jaw at its head."""
    g, d = V(grip), V(d).normalized()
    side = d.cross(V((1, 0, 0))).normalized()
    m.limb(g - d * .10, g + d * length, .018, .020, "steel", n=6)
    m.limb(g + d * (length - .02), g + d * (length + .07), .050, .055, "steel", n=6, wide=(.45, 1))
    for s in (-1, 1):
        m.limb(g + d * (length + .05) + side * s * .038, g + d * (length + .16) + side * s * .045, .022, .016, "steel", n=4)


@unit("powder_master", "Powder Master", "player")
def powder_master(m):
    m.scale = FOOT * 1.03
    # master of the guns: long coat, wide hat, a linstock taller than himself with a burning match, a powder keg on his back
    legs(m, trousers=("cloth_dark", "cloth_dark"), boots=("leather", "leather"), stance=.14, fy=(-.08, .08))
    torso(m, ["cloth_dark", "cloth_dark", "cloth_dark"], bulk=1.12)
    skirt(m, "cloth_dark", 1.03, .40, .185, .14, n=8, flare=1.35)
    m.box((0, -.155, 1.24), (.09, .03, .42), "team")  # the coat's facing in the band's colour
    belt(m, "leather", w=.39, d=.28)
    m.limb((0, 0, 1.45), (0, 0, 1.54), .15, .105, "cloth", n=8)
    for sx in (L, R):  # the keg hangs on two straps over the shoulders
        path = [(sx * .13, -.115, 1.14), (sx * .14, -.150, 1.36), (sx * .14, 0, 1.495), (sx * .11, .19, 1.38)]
        for a, b in zip(path, path[1:]):
            m.limb(a, b, .022, .022, "leather", n=4, wide=(1.3, .7))
    m.limb((-.19, .27, 1.27), (.19, .27, 1.27), .135, .135, "wood", n=10)
    for x in (-.15, 0, .15):
        m.limb((x - .012, .27, 1.27), (x + .012, .27, 1.27), .142, .142, "steel", n=10)
    head(m, 1.62)
    felt_hat(m, 1.70, 1.06)
    hand = arm(m, R, (-.30, -.34, 1.14), "cloth_dark", "cloth_dark", "leather", r=.054)
    with m.carry(hand):  # linstock: a staff with a two-armed fork, the match wound round it and burning at one end
        foot, top = hand - V((0, 0, 1.12)), hand + V((0, 0, .92))
        m.limb(foot, top, .020, .018, "wood", n=6)
        m.limb(top - V((0, 0, .02)), top + V((0, 0, .20)), .026, 0, "steel", n=5)
        for sx in (L, R):
            m.limb(top + V((0, 0, .02)), top + V((sx * .11, 0, .11)), .014, .010, "steel", n=5)
        m.limb(top + V((-.11, 0, .11)), top + V((-.13, 0, .17)), .010, .010, "bone", n=5)
        m.blob(top + V((-.13, 0, .19)), .022, "lamp", n=5)
        m.limb(top - V((0, 0, .32)), top - V((0, 0, .12)), .027, .027, "bone", n=6)
    arm(m, L, (.24, -.30, 1.08), "cloth_dark", "cloth_dark", "leather", r=.054)


@unit("great_cannon", "Great Cannon", "player")
def great_cannon(m):
    # a bronze siege gun on a two-wheeled carriage: two heavy cheeks run back to a trail on the ground, the barrel lies on its trunnions
    # between them with a wedge under the breech, a sun in the band's colour over the vent; powder keg, balls and a crew of two
    for sx in (L, R):
        wheel(m, (sx * .82, -.55, .72), r=.72, t=.16)
        m.limb((sx * .42, -1.05, 1.02), (sx * .42, .55, .92), .21, .21, "wood", n=4, wide=(1.1, .42))  # cheek, level part ...
        m.limb((sx * .42, .45, .92), (sx * .20, 2.55, .22), .19, .13, "wood", n=4, wide=(.42, 1.1))    # ... and down to the trail
        for y, z in ((-.95, 1.03), (.35, .95)):
            m.box((sx * .42, y, z), (.21, .09, .46), "rust")                                            # iron bands
        m.box((sx * .42, -.55, 1.24), (.22, .34, .10), "rust")                                          # trunnion caps
    m.limb((-.86, -.55, .72), (.86, -.55, .72), .075, .075, "rust", n=8)                                # axle
    m.box((0, -.55, .82), (.92, .26, .20), "wood")                                                      # axle bed, up to the cheeks
    for y, z, w in ((.30, .92, .80), (1.20, .68, .66), (2.05, .40, .46)):
        m.box((0, y, z), (w, .16, .16), "wood")                                                         # cross pieces
    m.box((0, 2.56, .16), (.52, .30, .24), "rust")                                                      # shoe of the trail
    m.box((0, .34, 1.06), (.34, .40, .16), "wood")                                                      # wedge under the breech
    with m.part(ENGINE_ARM, (0, -.55, 1.24)):                                                           # rocks on its trunnions when it fires
        m.limb((-.52, -.55, 1.24), (.52, -.55, 1.24), .075, .075, "brass", n=8)
        m.limb((0, .62, 1.27), (0, -.60, 1.31), .275, .245, "brass", n=12)                              # breech ...
        m.limb((0, -.58, 1.31), (0, -2.30, 1.37), .225, .165, "brass", n=12)                            # ... and chase
        for y, r in ((.58, .305), (.05, .285), (-.58, .270), (-1.35, .222)):
            z = 1.27 + (.62 - y) * .034
            m.limb((0, y + .04, z), (0, y - .04, z), r, r, "brass", n=12)                               # rings
        m.limb((0, -2.24, 1.368), (0, -2.42, 1.374), .205, .225, "brass", n=12)                         # muzzle swell ...
        m.limb((0, -2.405, 1.374), (0, -2.43, 1.375), .115, .115, "mud", n=10)                          # ... and the bore
        m.limb((0, .60, 1.27), (0, .84, 1.262), .07, .05, "brass", n=8)
        m.blob((0, .88, 1.26), (.095, .095, .095), "brass", n=8)                                        # the knob
        m.box((0, .24, 1.565), (.34, .34, .05), "team")                                                 # cloth over the vent ...
        m.lathe([(.085, 0), (.085, .03), (0, .04)], 10, "brass", X((0, .24, 1.585)))                    # ... with the sun
        for a in range(8):
            t = a * pi / 4
            m.limb((.08 * cos(t), .24 + .08 * sin(t), 1.595), (.155 * cos(t), .24 + .155 * sin(t), 1.59), .02, 0, "brass", n=4)
    m.box((0, 1.62, .53), (.56, .30, .14), "wood")
    m.limb((-.21, 1.62, .76), (.21, 1.62, .76), .17, .17, "wood", n=10)                                 # powder keg strapped on the trail: nothing stands on the ground
    for x in (-.14, .14):
        m.limb((x - .02, 1.62, .76), (x + .02, 1.62, .76), .182, .182, "rust", n=10)
    for x, z in ((-.11, .575), (.11, .575), (0, .74)):
        m.blob((x, 2.05, z), (.115, .115, .115), "char", n=8)                                           # balls behind it
    crown_gunner(m, (1.30, .05, 0))
    with m.at((-1.10, 1.55, 0)):
        crown_crew(m, (0, 0, 0))
        hand = arm(m, R, (-.24, -.36, 1.10), "padded", "padded", "leather", r=.05)
        with m.carry(hand):  # sponge and rammer on one long pole
            m.limb(hand + V((0, .25, -.95)), hand + V((0, -.22, .95)), .020, .020, "wood", n=5)
            m.limb(hand + V((0, -.20, .86)), hand + V((0, -.27, 1.14)), .075, .075, "hide", n=8)
        arm(m, L, (.20, -.36, 1.18), "padded", "padded", "leather", r=.05)


def hero_sash(m, front=.150, back=.150):
    """A broad sash from the left shoulder to the right hip, chest and back, a knot at the hip."""
    for sy, d in ((-1, front), (1, back)):
        path = [(.18, sy * d * .62, 1.475), (.0, sy * (d + .035), 1.27), (-.19, sy * d * .85, 1.03)]
        for a, b in zip(path, path[1:]):
            m.limb(a, b, .042, .042, "team", n=4, wide=(1.6, .6))
    m.limb((.18, -front * .62, 1.475), (.18, back * .62, 1.475), .042, .042, "team", n=4, wide=(1.4, .6))
    m.blob((-.215, -.02, 1.02), (.05, .07, .05), "team", n=6)
    m.limb((-.225, -.02, 1.02), (-.25, .0, .74), .035, .050, "team", n=4, wide=(.5, 1))


@unit("captain_general", "Captain-General", "player")
def captain_general(m):
    m.scale = FOOT * 1.07
    # the commander of the Crown's foot: blackened three-quarter armour edged in brass, a morion with a great plume, a cloak, a drawn sword and a baton
    legs(m, trousers=("cloth_dark", "cloth_dark"), boots=("leather", "leather"), stance=.18, fy=(-.13, .11), r=.082)
    torso(m, ["padded", "steel", "steel"], bulk=1.12, d=.13)
    skirt(m, "cloth_dark", 1.03, .66, .185, .14, n=8, flare=1.32)
    skirt(m, "team", 1.48, .45, .20, .14, cy=.11, n=8, flare=1.42, mud=None, jit=(0, .10, .04, .14, .06, .12, .0, .08))  # cloak
    cuirass(m)
    for z in (1.10, 1.425):
        m.limb((0, 0, z - .015), (0, 0, z + .015), .228, .240, "brass", n=8, wide=(1, .73))  # brass edges of the plate
    belt(m, "leather", w=.39, d=.28)
    m.lathe([(.05, 0), (.05, .02), (0, .03)], 8, "brass", X((0, -.185, 1.33)) @ Matrix.Rotation(pi / 2, 4, "X"))  # the sun on his chest
    for a in range(8):
        t = a * pi / 4
        m.limb((.045 * cos(t), -.188, 1.33 + .045 * sin(t)), (.095 * cos(t), -.186, 1.33 + .095 * sin(t)), .014, 0, "brass", n=4)
    for sx in (L, R):
        m.blob((sx * .295, 0, 1.43), (.13, .14, .10), "steel", n=8)
    m.limb((0, 0, 1.45), (0, 0, 1.545), .17, .11, "bone", n=9)  # white collar
    head(m, 1.62)
    morion(m, 1.70, 1.08)
    for k in range(3):
        m.limb((0, .10 + k * .05, 1.86 - k * .02), (0, .33 + k * .05, 1.96 - k * .11), .045, .020, "team", n=5, wide=(.6, 1))  # the plume
    hand = arm(m, R, (-.27, -.32, 1.22), "steel", "steel", "leather", r=.058)
    sword(m, hand, V((-.02, -.45, .90)), blade=.95)
    hl = arm(m, L, (.27, -.32, 1.10), "steel", "steel", "leather", r=.058)
    with m.carry(hl):
        m.limb(V(hl) + V((-.03, .08, -.10)), V(hl) + V((.04, -.16, .24)), .026, .026, "wood", n=8)  # baton with brass caps
        m.limb(V(hl) + V((.036, -.145, .22)), V(hl) + V((.045, -.175, .262)), .034, .034, "brass", n=8)


@unit("engine_master", "Master of Engines", "player")
def engine_master(m):
    m.scale = FOOT * 1.08
    # broad and scorched: a long leather coat, a heavy apron, goggles over his eyes, a two-handed sledge, a coil of brass pipe and tools on the back
    legs(m, trousers=("cloth_dark", "cloth_dark"), boots=("leather", "steel"), stance=.19, fy=(-.13, .11), r=.086)
    torso(m, ["leather", "leather", "leather"], bulk=1.26, d=.14)
    skirt(m, "leather", 1.05, .42, .205, .155, n=8, flare=1.32)
    m.box((0, -.180, 1.22), (.30, .035, .40), "hide")           # apron, bib and lap
    m.box((0, -.215, .80), (.32, .035, .46), "hide", rot=(.10, 0, 0))
    m.box((0, -.200, 1.30), (.13, .02, .13), "team")            # the band's cloth sewn on it
    belt(m, "team", w=.43, d=.31)
    for sx in (L, R):
        m.blob((sx * .33, 0, 1.45), (.14, .14, .10), "steel", n=8)
        path = [(sx * .13, -.175, 1.41), (sx * .14, 0, 1.50), (sx * .12, .185, 1.38)]
        for a, b in zip(path, path[1:]):
            m.limb(a, b, .024, .024, "leather", n=4, wide=(1.3, .7))
    for z, r in ((1.12, .15), (1.17, .15), (1.22, .15), (1.27, .15)):  # a coil of pipe on his back
        m.lathe([(r, -.022), (r + .022, 0), (r, .022), (r - .022, 0), (r, -.022)], 10, "brass", X((0, .30, z)))
    m.box((0, .19, 1.20), (.30, .06, .34), "wood")               # the board it hangs on
    m.limb((0, 0, 1.45), (0, 0, 1.55), .17, .12, "team", n=8)
    head(m, 1.62)
    m.lathe([(.135, .02), (.13, .08), (.08, .14), (0, .155)], 9, "leather", X((0, -.01, 1.655)))  # leather cap
    m.limb((0, -.01, 1.665), (0, -.01, 1.695), .145, .145, "leather", n=9)
    for sx in (L, R):
        m.limb((sx * .052, -.125, 1.665), (sx * .052, -.180, 1.667), .040, .040, "brass", n=8)
        m.limb((sx * .052, -.178, 1.667), (sx * .052, -.186, 1.667), .028, .028, "mud", n=8)
    m.limb((0, -.10, 1.55), (0, -.13, 1.43), .085, .035, "cloth_dark", n=6)  # beard
    with wield(m, "great", ("leather", "leather", "leather"), ("leather", "leather", "leather"), r=.062) as (g, d, edge):
        side = d.cross(V(edge)).normalized()
        m.limb(g - d * .30, g + d * .92, .024, .024, "wood", n=6)
        c = g + d * .92
        m.limb(c - V(edge) * .19, c + V(edge) * .19, .085, .085, "steel", n=8)
        for s in (-1, 1):
            m.limb(c + V(edge) * s * .15, c + V(edge) * s * .19, .097, .097, "brass", n=8)
        m.limb(c - d * .10, c + d * .12, .036, .036, "rust", n=6)


@unit("grand_lancer", "Grand Lancer", "player")
def grand_lancer(m):
    m.scale = 1.08
    # leader of the Crown's horse: bright armour, a burgonet with a crest of plumes, a long lance with a sun pennon, a caparisoned charger
    horse(m, "hide")
    barrel_cloth(m, "team", .98, -.62, k=1.16, steps=8, drops=(.10, .26, .26, .26, .26, .26, .26, .10))
    with neck(m):
        m.limb((0, -1.10, 1.70), (0, -1.55, 1.50), .13, .08, "steel", n=4, wide=(.95, 1.0))
        m.lathe([(.045, 0), (.045, .02), (0, .03)], 8, "brass", X((0, -1.34, 1.690)) @ Matrix.Rotation(.45, 4, "X"))
        m.plate([(-.05, 0), (.05, 0), (.08, .30), (-.03, .42)], .035, "team", X((0, -1.03, 1.90)) @ RZ)
    m.box((0, .08, 1.55), (.36, .54, .10), "leather")
    with m.at((0, 0, .70)):
        seat(m, sx_leg=.40, foot_y=-.06, trousers="steel", boots="steel")
        torso(m, ["steel", "steel", "steel"], bulk=1.14, d=.13)
        skirt(m, "team", 1.03, .76, .185, .135, flare=1.30)
        cuirass(m)
        hero_sash(m, .165, .165)
        belt(m, "leather", w=.39, d=.28)
        m.limb((0, 0, 1.45), (0, 0, 1.56), .165, .125, "steel", n=8)
        head(m, 1.62)
        m.lathe([(.145, -.09), (.155, .06), (.125, .15), (0, .20)], 8, "steel", X((0, -.01, 1.64)))
        m.box((0, -.155, 1.64), (.17, .02, .026), "mud")
        m.box((0, -.165, 1.70), (.21, .11, .018), "steel", rot=(.25, 0, 0))
        for k in range(3):
            m.limb((0, .02 + k * .05, 1.82 - k * .01), (0, .20 + k * .08, 2.00 - k * .10), .045, .025, "team", n=5, wide=(.6, 1))
        for sx in (L, R):
            m.blob((sx * .295, 0, 1.43), (.13, .14, .10), "steel", n=8)
        arm(m, L, (.16, -.44, 1.12), "steel", "steel", "leather", r=.056, hint=(0, .2, -1))
        hand = arm(m, R, (-.27, -.28, 1.20), "steel", "steel", "steel", r=.056)
        tip = polearm(m, hand, V((0, -.97, .10)), back=.8, front=3.2, head="spear", r=.026)
        with m.carry(hand):
            m.plate([(0, .05), (.44, .17), (.30, .04), (.70, -.04), (.42, -.13), (0, -.06)], .02, "team", X(tip + V((0, .12, 0))) @ RZ)


@unit("navigator", "Navigator", "player")
def navigator(m):
    m.scale = FOOT * 1.05
    # the one who found the way here: a long weathered coat, a cloak, a wide hat, a brass star-ring in the left hand, a curved hanger in the right, a spyglass
    legs(m, trousers=("cloth", "cloth"), boots=("leather", "leather"), stance=.17, fy=(-.12, .10))
    torso(m, ["cloth_dark", "cloth_dark", "cloth_dark"], bulk=1.06)
    skirt(m, "cloth_dark", 1.03, .46, .18, .135, n=8, flare=1.36)
    skirt(m, "team", 1.48, .62, .19, .135, cy=.10, n=8, flare=1.42, mud=None, jit=(0, .12, .04, .18, .06, .14, .0, .1))  # half cloak
    m.box((0, -.150, 1.24), (.12, .03, .40), "bone")      # shirt front between the lapels
    belt(m, "leather", w=.38, d=.27)
    m.limb((.21, -.10, .96), (.24, .16, .84), .034, .030, "leather", n=8)  # spyglass at the belt
    m.limb((.205, -.13, .973), (.212, -.08, .95), .042, .042, "brass", n=8)
    m.limb((.236, .12, .858), (.246, .19, .826), .037, .037, "brass", n=8)
    m.limb((0, 0, 1.44), (0, 0, 1.54), .15, .105, "bone", n=8)
    head(m, 1.62)
    m.limb((0, -.10, 1.55), (0, -.125, 1.46), .07, .025, "cloth_dark", n=6)  # short beard
    felt_hat(m, 1.70, 1.10)
    hand = arm(m, R, (-.28, -.32, 1.18), "cloth_dark", "cloth_dark", "leather", r=.052)
    sword(m, hand, V((-.04, -.50, .80)), blade=.78)
    hl = arm(m, L, (.25, -.36, 1.24), "cloth_dark", "cloth_dark", "leather", r=.052)
    with m.carry(hl):  # astrolabe: a ring on a loop, a bar across it
        c = V(hl) + V((0, -.02, -.20))
        m.limb(V(hl), c + V((0, 0, .13)), .010, .010, "brass", n=4)
        for k in range(10):
            a, b = k * pi / 5, (k + 1) * pi / 5
            m.limb(c + V((.12 * cos(a), 0, .12 * sin(a))), c + V((.12 * cos(b), 0, .12 * sin(b))), .017, .017, "brass", n=4)
        m.limb(c + V((-.115, 0, -.05)), c + V((.115, 0, .05)), .014, .014, "brass", n=4)
        m.blob(c, (.026, .026, .026), "brass", n=6)


@unit("ribauldequin", "Ribauldequin", "player")
def ribauldequin(m):
    # a steam cart: two long beams on four wheels carry all of it. At the front fourteen barrels in two rows lie in an iron
    # cradle that rocks on trunnions between two posts; behind it the boiler lies in saddles, its firebox at the rear, its
    # chimney riveted to the top; a cylinder on each side drives a crank on the rear wheel. The gunner walks at the left with a
    # match on a pole, the stoker stands on the footboard at the rear, shovel in the coal box
    for sx in (L, R):
        m.box((sx * .62, .20, .78), (.18, 4.0, .20), "wood")                     # the beams
        for y, r in ((-1.15, .50), (1.25, .60)):
            wheel(m, (sx * .92, y, r), r=r, t=.14)
            m.box((sx * .62, y, (r + .70) / 2), (.20, .34, .72 - r + .16), "wood")  # axle beds under the beams
    m.limb((-.92, -1.15, .50), (.92, -1.15, .50), .055, .055, "rust", n=6)      # axles
    m.limb((-.92, 1.25, .60), (.92, 1.25, .60), .055, .055, "rust", n=6)
    for y in (-1.70, -.70, .10, 1.0, 1.95):
        m.box((0, y, .78), (1.10, .16, .16), "wood")                             # cross beams
    # the barrels: posts, trunnions, cradle, two rows of seven, a sun plate in the band's colour
    for sx in (L, R):
        m.box((sx * .62, -1.20, 1.12), (.16, .30, .52), "wood")                  # posts on the beams
        m.box((sx * .62, -1.20, 1.40), (.18, .22, .10), "rust")                  # iron caps the trunnions turn in
        m.limb((sx * .62, -.88, .88), (sx * .62, -1.12, 1.30), .05, .045, "wood", n=4)  # braces
    with m.part(ENGINE_ARM, (0, -1.20, 1.40)):                                   # rocks on the trunnions when it fires
        m.limb((-.72, -1.20, 1.40), (.72, -1.20, 1.40), .055, .055, "steel", n=8)
        for y in (-1.62, -1.20, -.78):
            m.box((0, y, 1.40), (1.02, .09, .38), "rust")                        # iron bands round all the barrels
        for z in (1.31, 1.49):
            for k in range(7):
                x = (k - 3) * .145
                m.limb((x, -.62, z), (x, -2.12, z), .062, .050, "steel", n=8)    # a barrel ...
                m.limb((x, -2.05, z), (x, -2.14, z), .064, .064, "rust", n=8)    # ... its muzzle ring
                m.limb((x, -2.135, z), (x, -2.145, z), .032, .032, "mud", n=6)   # ... and its bore
        m.box((0, -.60, 1.40), (1.06, .10, .42), "wood")                         # breech board
        m.box((0, -1.20, 1.605), (.84, .60, .05), "team")                        # cloth over the cradle
        m.lathe([(.15, 0), (.15, .035), (0, .05)], 10, "brass", X((0, -1.20, 1.625)))  # the sun: a brass disc ...
        for a in range(8):
            t = a * pi / 4
            m.limb((.14 * cos(t), -1.20 + .14 * sin(t), 1.64), (.27 * cos(t), -1.20 + .27 * sin(t), 1.635), .035, 0, "brass", n=4)  # ... with its rays
    # the boiler in its saddles
    for y in (-.15, .85):
        m.box((0, y, .98), (.90, .14, .28), "rust")                              # saddles on the cross beams' height
        m.box((0, y, .87), (1.30, .16, .08), "wood")
    m.lathe([(0, -.84), (.30, -.82), (.44, -.74), (.44, .80), (.40, .88), (0, .92)], 12, "rust", X((0, .35, 1.42)) @ Matrix.Rotation(-pi / 2, 4, "X"))
    for y in (-.38, .10, .60, 1.05):
        m.limb((0, y - .035, 1.42), (0, y + .035, 1.42), .465, .465, "steel", n=12)  # hoops
    m.box((0, 1.42, 1.28), (.92, .56, .84), "steel")                             # firebox on the beams, joined to the boiler
    m.box((0, 1.715, 1.18), (.44, .04, .34), "rust")                             # its door ...
    m.box((0, 1.74, 1.10), (.30, .02, .06), "lamp")                              # ... with the glow in the slit
    m.limb((0, -.20, 1.80), (0, -.20, 2.75), .15, .13, "rust", n=10)             # chimney out of the boiler's top
    m.limb((0, -.20, 1.80), (0, -.20, 1.92), .20, .18, "steel", n=10)            # its collar
    m.lathe([(.13, 0), (.22, .16), (.20, .20), (.12, .20)], 10, "steel", X((0, -.20, 2.70)))  # its crown
    m.limb((0, .60, 1.84), (0, .60, 2.02), .11, .09, "brass", n=8)               # brass steam dome
    m.blob((0, .60, 2.03), (.10, .10, .07), "brass", n=8)
    # a cylinder on each beam, its rod into the gear case on the rear axle, inside the wheel (a crank on the wheel's face
    # would stand still while the wheel turns)
    for sx in (L, R):
        m.box((sx * .74, .02, .98), (.20, .16, .24), "rust")                     # bracket on the beam
        m.limb((sx * .84, -.26, 1.02), (sx * .84, .34, 1.02), .12, .12, "steel", n=8)
        m.limb((sx * .82, .30, 1.02), (sx * .775, 1.05, .84), .035, .035, "steel", n=5)  # the rod
        m.limb((sx * .70, 1.25, .60), (sx * .84, 1.25, .60), .27, .27, "rust", n=10)     # the gear case round the axle
        m.limb((sx * .72, 1.02, .82), (sx * .83, 1.02, .82), .09, .09, "rust", n=8)      # its neck, where the rod goes in
        m.limb((sx * .84, -.10, 1.10), (sx * .40, -.10, 1.42), .035, .035, "brass", n=5)  # steam pipe into the boiler
    # the footboard with its coal box
    m.box((0, 2.05, .91), (1.40, .62, .06), "wood")
    m.box((-.44, 2.10, 1.14), (.48, .44, .40), "wood")
    for x, y, r in ((-.54, 2.04, .10), (-.36, 2.16, .11), (-.42, 2.00, .09), (-.55, 2.20, .09)):
        m.blob((x, y, 1.35), (r, r, .07), "mud", n=5)                            # coal
    crown_gunner(m, (1.42, -.60, 0))
    crown_stoker(m, (.30, 2.12, .94))


def crown_crew(m, off, still=False):
    """A crew man of the Crown: breeches, a padded jack, a kettle hat; still: he rides, his legs never walk."""
    legs(m, trousers=("cloth_dark", "cloth"), boots=("leather", "leather"), stance=.15, fy=(-.10, .08), r=.068, still=still)
    padded_torso(m, bulk=1.0)
    belt(m, "leather", w=.34, d=.24)
    head(m, 1.60)
    kettle(m, 1.67, 1.05)


def crown_gunner(m, off):
    with m.at(off):
        crown_crew(m, off)
        hand = arm(m, R, (-.28, -.42, 1.12), "padded", "cloth_dark", "leather", r=.05)
        with m.carry(hand):
            m.limb((-.28, -.42, .30), (-.28, -.42, 2.0), .022, .018, "wood", n=5)  # the linstock, upright through his fist
            m.limb((-.28, -.42, 1.92), (-.28, -.56, 2.04), .016, .014, "rust", n=4)
            m.blob((-.28, -.57, 2.05), .03, "lamp", n=4)                          # the burning match
        arm(m, L, (.24, -.14, .92), "padded", "cloth_dark", "leather", r=.05)


def crown_stoker(m, off):
    with m.at(off), m.part(BODY, (0, 0, 0)):
        crown_crew(m, off, still=True)
        hr = arm(m, R, (-.24, -.34, 1.04), "padded", "cloth_dark", "leather", r=.05, still=True)
        hl = arm(m, L, (.10, -.40, .84), "padded", "cloth_dark", "leather", r=.05, still=True)
        d = (V(hl) - V(hr)).normalized()
        m.limb(V(hr) - d * .18, V(hl) + d * .22, .02, .02, "wood", n=5)           # the shovel through both fists
        m.box(V(hl) + d * .30, (.18, .20, .03), "steel", rot=(.6, 0, 0))



@unit("rock_thrower", "Rock Thrower", "enemy")
def rock_thrower(m):
    m.scale = FOOT * 1.16
    # a hulking horned brute that hurls boulders: a stone held overhead and a spare in the sling at its hip, hide harness,
    # bone spurs down the back (design D: it breaks walls and the burst hurts the men near where the rock lands)
    hoof_legs(m, "pelt", stance=.26, fy=(-.18, .14), r=.11)
    beast_torso(m, ["hide", "pelt", "hide"], bulk=1.42, lean=.16, d=.16)
    skirt(m, "pelt", 1.02, .52, .19, .14, flare=1.4, jit=(0, .09, .02, .13, .06, .11))
    belt(m, "leather", w=.44, d=.29)
    m.blob((0, .06, 1.54), (.30, .19, .15), "pelt", n=6)  # shoulder hump
    skirt(m, "team", 1.66, 1.14, .28, .20, cy=-.04, flare=1.45, mud=None, jit=(0, .1, .02, .12, .0, .08, .1, .03))
    beast_head(m, 1.60, y=-.22, s=1.25, mat_="hide", snout=.12, tusks=True, horns=(.03, .09, -.40))  # swept straight back: the stone passes beside them
    thorns(m, [(x, .16, z) for x in (-.20, 0, .20) for z in (1.18, 1.40)], (0, 1, .5), .17, .03)  # bone spurs down the back
    m.blob((.32, -.10, .92), (.13, .11, .10), "leather", n=5)  # the sling of spare stones
    for k in range(3):
        boulder(m, (.33 + .02 * k, -.12 + .02 * (k % 2), .93), .05)
    hand = barm(m, R, (-.30, -.34, 1.74), lean=.16, r=.085, l=(.36, .34), sw=.34, pid=ENGINE_ARM)  # the throwing arm is the engine's
    with m.part(ENGINE_ARM, m.hands[-1][2] - m.off), m.loose(LOAD):
        boulder(m, V(hand) + V((0, -.02, .13)), .17)
    hl = barm(m, L, (.34, .16, 1.54), lean=.16, r=.085, l=(.36, .34), sw=.34, hint=(0, .5, .2))
    boulder(m, V(hl), .13)


@unit("brood_chief", "Brood Chief", "enemy")
def brood_chief(m):
    m.scale = 1.12
    # the warband's chief: a scarred centaur with a boar-hide over the shoulders, a bone-bladed glaive and a torn team banner
    centaur_body(m, "hide", "pelt")
    barrel_cloth(m, "team", .78, -.20, k=1.12, steps=5, drops=(.03, .18, .06, .22, .10))
    for k in range(2):  # war-trophies strung along the flank
        m.limb((.20, .30 + .24 * k, 1.38), (.35, .30 + .24 * k, 1.06), .012, .012, "leather", n=3)
        m.blob((.37, .30 + .24 * k, 1.04), .045, "bone", n=5)
    with m.at((0, -.64, .56), trunk=True):
        beast_torso(m, ["pelt", "hide", "pelt"], bulk=1.34, lean=.06, d=.16)
        skirt(m, "team", 1.56, 1.18, .24, .17, flare=1.5, mud=None, jit=(0, .09, .02, .11, .04, .1, .0, .07))
        for sx in (L, R):
            m.blob((sx * .40, -.04, 1.50), (.18, .16, .12), "hide", n=6)
        beast_head(m, 1.62, y=-.05, s=1.15, mat_="skin", snout=.11, tusks=True, horns=(.20, .18, .24))
        m.limb((0, -.13, 1.48), (0, -.15, 1.30), .04, 0, "pelt", n=4)  # beard
        arm(m, L, (.34, -.36, 1.30), "pelt", "hide", "horn", r=.062, hint=(0, .3, -1), sw=.30)
        hand = arm(m, R, (-.34, -.32, 1.26), "pelt", "hide", "horn", r=.062, sw=.30)
        bone_spear(m, hand, V((0, -.97, .12)), back=1.0, front=2.0, head=.36, pennant=False)  # a bone-bladed glaive
        m.limb((.16, .28, .40), (.16, .28, 2.70), .028, .02, "wood", n=5)  # the torn team war-banner
        m.plate([(0, 0), (.70, -.06), (.52, -.36), (.68, -.70), (0, -.74)], .02, "team", X((.16, .28, 2.68)) @ RZ)


@unit("stone_seer", "Stone Seer", "enemy")
def stone_seer(m):
    m.scale = FOOT
    # a brooding beast-shaman: a heavy hide robe, a horned head, a staff crowned with a hurled stone and a second stone at
    # the belt (design D: it lends the rock throwers their reach)
    hoof_legs(m, "pelt", stance=.16, fy=(-.10, .10), r=.078)
    torso(m, ["hide", "hide", "pelt"], bulk=1.06)
    skirt(m, "pelt", 1.04, .34, .19, .15, flare=1.5, jit=(0, .1, .02, .12, .05, .09, .11, .03))
    skirt(m, "team", 1.56, 1.10, .23, .16, flare=1.55, mud=None, jit=(0, .08, .02, .1, .0, .06, .09, .03))
    belt(m, "leather", w=.34, d=.24)
    beast_head(m, 1.62, y=-.02, s=1.05, mat_="hide", snout=.10, horns=(.18, .24, -.16))
    m.limb((0, -.11, 1.50), (0, -.13, 1.32), .04, 0, "pelt", n=4)  # beard
    barm(m, L, (.30, -.36, 1.12), r=.05, sleeve="hide", hint=(0, .3, -1), sw=.26, sz=1.40)
    hand = barm(m, R, (-.28, -.40, 1.34), r=.05, sleeve="hide", sw=.26, sz=1.40)
    d = V((0, -.30, 1)).normalized()
    with m.carry(hand):
        m.limb(V(hand) - d * 1.0, V(hand) + d * .95, .026, .022, "wood", n=5)  # the staff
        boulder(m, V(hand) + d * 1.06, .14)
    m.limb((.17, -.10, 1.00), (.27, -.13, .82), .01, .01, "leather", n=3)  # it hangs down the hip
    boulder(m, (.28, -.13, .77), .07)


@unit("howl_mother", "Howl Mother", "enemy")
def howl_mother(m):
    m.scale = FOOT * 1.02
    # the pack's matriarch: a heavy pelted beast with a great curling horn, a pale wolf-hide cloak and a bone cleaver
    hoof_legs(m, "pelt", stance=.17, fy=(-.11, .11), r=.082)
    beast_torso(m, ["pelt", "fur_pale", "pelt"], bulk=1.18, lean=.08)
    skirt(m, "pelt", 1.04, .50, .18, .14, flare=1.38, jit=(0, .09, .02, .12, .05, .1))
    belt(m, "leather", w=.40, d=.27)
    skirt(m, "fur_pale", 1.60, 1.06, .26, .19, cy=.02, flare=1.5, mud=None, jit=(0, .1, .03, .14, .06, .12, .0, .08))  # wolf cloak
    beast_head(m, 1.60, y=-.04, s=1.1, mat_="hide", snout=.11, tusks=True, horns=(.30, .10, .10))
    for sx in (L, R):  # team wraps on the horn roots
        m.limb((sx * .10, -.06, 1.68), (sx * .16, -.06, 1.74), .04, .034, "team", n=5)
    hand = barm(m, R, (-.30, -.34, 1.26), lean=.08, r=.078)
    d = V((0, -.3, 1)).normalized()
    with m.carry(hand):
        m.limb(V(hand) - d * .26, V(hand) + d * .70, .028, .028, "wood", n=5)  # a heavy bone cleaver
        m.plate([(0, .10), (.05, .28), (.32, .34), (.40, .06), (.34, -.24), (.05, -.20), (0, -.08)], .03, "bone",
                X(V(hand) + d * .60) @ Matrix.Rotation(rad(-10), 4, "X"))
    barm(m, L, (.32, -.28, 1.02), lean=.08, r=.078, hint=(0, .3, -1))


# ---------------- The fourth hero of each faction (phase 9 Part 3 Task 3)
@unit("castellan", "Castellan", "player")
def castellan(m):
    m.scale = FOOT * 1.07
    # the keeper of a border keep: full plate, a great helm crowned with battlements, a tall gate shield, a war hammer, a ring of keys
    legs(m, trousers=("mail", "mail"), shin=("steel", "steel"), boots=("steel", "steel"), stance=.19, fy=(-.13, .11), r=.084)
    torso(m, ["mail", "steel", "steel"], bulk=1.24, d=.14)
    belt(m, "leather", w=.42, d=.27)
    tabard(m, "team", zt=1.47, zb=.50, w=.18)
    for sx in (L, R):
        m.blob((sx * .36, 0, 1.47), (.18, .16, .11), "steel", n=6)
    m.limb((0, 0, 1.47), (0, 0, 1.58), .18, .14, "steel", n=6)
    m.lathe([(.125, -.13), (.140, .0), (.138, .13), (.10, .17), (0, .18)], 8, "steel", X((0, -.01, 1.65)))  # great helm
    m.box((0, -.143, 1.68), (.17, .02, .025), "cloth_dark")  # its slit
    m.box((0, -.145, 1.61), (.022, .02, .12), "rust")
    m.lathe([(.125, 0), (.150, .02), (.150, .07), (.125, .08)], 8, "rust", X((0, -.01, 1.80)))
    for k in range(8):  # the battlements of the crown
        a = k * pi / 4 + pi / 8
        m.box((.135 * cos(a), -.01 + .135 * sin(a), 1.905), (.055, .03, .06), "rust", rot=(0, 0, a + pi / 2))
    arm(m, L, (.28, -.30, 1.10), "steel", "steel", "steel", r=.06)
    with m.carry(V((.28, -.30, 1.10))):  # a gate shield, chest to shin
        m.box((.34, -.40, .98), (.44, .05, .98), "wood", rot=(0, 0, -.22))
        m.box((.345, -.430, 1.00), (.32, .025, .80), "team", rot=(0, 0, -.22))
        for z in (.60, 1.36):
            m.box((.345, -.435, z), (.46, .03, .05), "steel", rot=(0, 0, -.22))
        m.blob((.35, -.455, .98), (.07, .04, .07), "steel", n=6)
    hr = arm(m, R, (-.26, -.34, 1.22), "steel", "steel", "steel", r=.06, hint=(-.4, .5, -1))
    d = V((0, -.22, 1)).normalized()
    with m.carry(hr):  # a war hammer
        m.limb(V(hr) - d * .30, V(hr) + d * .62, .022, .022, "wood", n=6)
        c = V(hr) + d * .60
        m.box(c, (.09, .26, .11), "steel", rot=(.22, 0, 0))
        m.limb(c + V((0, .12, .02)), c + V((0, .28, .05)), .045, 0, "steel", n=4)
        m.limb(c, c + d * .20, .03, 0, "steel", n=4)
    ring_c = V((-.20, -.17, .90))
    for k in range(6):  # the ring of keys at his belt
        a, b = k * pi / 3, (k + 1) * pi / 3
        m.limb(ring_c + V((.06 * cos(a), 0, .06 * sin(a))), ring_c + V((.06 * cos(b), 0, .06 * sin(b))), .009, .009, "steel", n=3)
    for k in (-1, 0, 1):
        m.limb(ring_c + V((k * .03, 0, -.052)), ring_c + V((k * .05, -.01, -.19)), .010, .010, "steel", n=3)
        m.box(ring_c + V((k * .05 + .014, -.01, -.18)), (.035, .012, .03), "steel")


@unit("bone_reeve", "Bone Reeve", "enemy")
def bone_reeve(m):
    m.scale = FOOT * 1.05
    # the tally-keeper of the dead: a stooped skeleton in a long mould-green coat and a broad hat, a pannier of bones on his back, a bone rake
    n = 8
    jit = (0, .10, .03, .15, .05, .12, .0, .08)
    bot = [p + V((0, 0, jit[i])) for i, p in enumerate(ring(0, .02, .02, .33, .29, n))]
    m.loft([bot, ring(0, .02, .20, .28, .24, n), ring(0, .0, .90, .17, .13, n), ring(0, -.06, 1.30, .22, .14, n), ring(0, -.12, 1.44, .09, .08, n)],
           ["mud", "rot", "rot", "cloth_dark"])
    m.box((0, -.155, .78), (.12, .02, .66), "bone", rot=(.05, 0, 0))  # the ribs and shins show where the coat hangs open
    for k in range(4):
        m.limb((-.12, -.17, 1.08 + k * .07), (.12, -.17, 1.08 + k * .07), .014, .014, "bone", n=3)
    skirt(m, "team", 1.47, 1.12, .23, .16, cy=-.05, n=8, flare=1.5, mud=None, jit=(0, .08, .02, .11, .04, .09, .0, .06))
    with m.at((0, -.10, 0)):
        head(m, 1.60, "bone")
        for sx in (L, R):
            m.blob((sx * .045, -.115, 1.63), (.028, .02, .028), "glow", n=5)
        m.lathe([(.30, -.02), (.31, .0), (.13, .04), (.12, .16), (.07, .21), (0, .22)], 8, "cloth_dark", X((0, 0, 1.70), (-.10, 0, 0)))
        m.lathe([(.128, .045), (.130, .085)], 8, "team", X((0, 0, 1.70), (-.10, 0, 0)))
    m.lathe([(.13, 0), (.19, .40), (.205, .42), (.19, .42)], 7, "leather", X((0, .24, .98)))  # the pannier
    m.limb((-.14, -.10, 1.44), (-.12, .16, 1.30), .022, .022, "leather", n=4)
    m.limb((.14, -.10, 1.44), (.12, .16, 1.30), .022, .022, "leather", n=4)
    for k, (x, y, lean) in enumerate(((-.08, .22, -.10), (.02, .30, .03), (.10, .22, .12), (.0, .18, -.03))):
        a, b = V((x, y, 1.14)), V((x + lean, y + .04, 1.66 + .05 * (k % 2)))
        m.limb(a, b, .022, .020, "bone", n=5)
        m.blob(b, (.038, .028, .028), "bone", n=5)
    m.blob((.06, .25, 1.45), (.075, .085, .08), "bone", n=6)  # a skull on the heap
    hr = V((-.28, -.38, 1.16))
    arm(m, R, hr, "rot", "bone", "bone", r=.046, hint=(-.5, .4, -1))
    with m.carry(hr):  # the bone rake
        a, b = V((-.28, -.34, .10)), V((-.28, -.42, 2.12))
        m.limb(a, b, .022, .020, "wood", n=6)
        m.limb(b + V((-.24, 0, 0)), b + V((.24, 0, 0)), .024, .024, "bone", n=5)
        for k in range(5):
            x = -.22 + k * .11
            m.limb(b + V((x, 0, 0)), b + V((x, -.17, -.10)), .018, 0, "bone", n=4)
    hl = V((.24, -.40, 1.20))
    arm(m, L, hl, "rot", "bone", "bone", r=.046, hint=(.5, .4, -1))
    with m.carry(hl):
        m.box((.24, -.45, 1.25), (.19, .04, .25), "leather", rot=(.35, 0, 0))  # the ledger of the fallen
        m.box((.24, -.475, 1.255), (.16, .02, .22), "bone", rot=(.35, 0, 0))


@unit("sky_reader", "Sky Reader", "enemy")
def sky_reader(m):
    m.scale = FOOT * 1.03
    # a lean antlered beast in a cloak of feathers, a wind staff with streamers and a hoop in the raised hand
    hoof_legs(m, "fur_pale", stance=.17, fy=(-.13, .13), r=.074)
    beast_torso(m, ["fur_pale", "pelt", "fur_pale"], bulk=1.0, lean=.08)
    skirt(m, "pelt", 1.02, .56, .16, .12, flare=1.3, jit=(0, .1, .02, .13, .05, .1))
    belt(m, "leather", w=.35, d=.24)
    for row, (z0, r0) in enumerate(((1.56, .18), (1.36, .21), (1.14, .24))):  # three rows of feathers over the shoulders and back
        for k in range(7):
            a = -.35 + k * (pi + .70) / 6
            c = V((r0 * cos(a), .02 + r0 * .74 * sin(a) + row * .007, z0))  # each row a little behind the one above
            out = V((cos(a), sin(a), 0))
            tip = c + out * .09 + V((0, 0, -.36))
            m.limb(c, tip, .070, .012, "team" if (k + row) % 3 == 0 else ("grey" if row % 2 else "fur_pale"), wide=(1, .32), n=4)
    beast_head(m, 1.60, y=-.04, s=1.0, mat_="fur_pale", snout=.12, tusks=False, horns=None)
    for sx in (L, R):  # tall antlers, rooted in the skull
        a, b, c = V((sx * .045, -.04, 1.67)), V((sx * .22, .02, 1.98)), V((sx * .20, -.06, 2.26))
        m.limb(a, b, .034, .024, "bone", n=5)
        m.limb(b, c, .024, .006, "bone", n=5)
        m.limb(b, b + V((sx * .17, -.04, .12)), .018, .004, "bone", n=4)
        m.limb((b + c) / 2, (b + c) / 2 + V((sx * .13, -.03, .10)), .015, .004, "bone", n=4)
    hr = barm(m, R, (-.30, -.32, 1.34), lean=.08, r=.062)
    with m.carry(hr):
        a, b = V(hr) + V((0, .06, -1.16)), V(hr) + V((0, -.06, 1.00))
        m.limb(a, b, .024, .020, "wood", n=6)
        c = b + V((0, 0, .15))
        for k in range(8):  # the wind hoop
            u, v = k * pi / 4, (k + 1) * pi / 4
            m.limb(c + V((.16 * cos(u), 0, .16 * sin(u))), c + V((.16 * cos(v), 0, .16 * sin(v))), .015, .015, "bone", n=4)
        for k in (-1, 1):
            m.limb(c + V((-.15 * k, 0, -.05)), c + V((.15 * k, 0, .05)), .006, .006, "leather", n=3)
        for k, z in enumerate((-.10, -.18, -.26)):  # streamers blown back
            m.plate([(0, 0), (.36 - k * .06, .05), (.42 - k * .06, .0), (.34 - k * .06, -.03), (0, -.05)], .012, "team",
                    X(b + V((0, 0, z))) @ Matrix.Rotation(pi / 2, 4, "Z") @ Matrix.Rotation(pi / 2, 4, "X"))
    barm(m, L, (.34, -.30, 1.20), lean=.08, r=.062, hint=(0, .3, -1))


@unit("chain_warden", "Chain Warden", "enemy")
def chain_warden(m):
    m.scale = FOOT * 1.10
    # the gaoler of the called and the converted: a scorched apron over a broad bare chest, an iron mask, chains crossed on him, a hook-pole
    legs(m, trousers=("sallow_dark", "sallow_dark"), shin=("char", "char"), boots=("char", "char"), stance=.19, fy=(-.13, .12), r=.086)
    torso(m, ["sallow_dark", "skin", "skin"], bulk=1.30, d=.15)
    skirt(m, "char", 1.02, .42, .20, .15, flare=1.28, jit=(0, .08, .02, .1, .04, .09))
    belt(m, "leather", w=.45, d=.29)
    m.box((0, -.168, 1.12), (.26, .03, .42), "leather", rot=(.03, 0, 0))  # the smith's bib of the apron
    m.box((0, -.200, .74), (.17, .02, .50), "team", rot=(.05, 0, 0))
    for sx in (L, R):
        m.blob((sx * .38, 0, 1.47), (.18, .16, .12), "char", n=6)
        m.limb((sx * .40, 0, 1.54), (sx * .47, 0, 1.70), .04, 0, "steel", n=4)
    m.limb((0, 0, 1.45), (0, 0, 1.58), .17, .14, "team", n=6)
    head(m, 1.62)
    m.lathe([(.130, -.12), (.142, .0), (.132, .12), (.07, .18), (0, .19)], 7, "steel", X((0, -.01, 1.65)))  # a full iron mask
    for sx in (L, R):
        m.box((sx * .05, -.140, 1.68), (.05, .02, .022), "ember")
    for k in (-1, 0, 1):
        m.box((k * .035, -.142, 1.585), (.012, .02, .07), "char")
    cult_chain(m, (.25, -.17, 1.46), (-.20, -.225, 1.02), sag=.0, n=9, r=.019)
    cult_chain(m, (-.25, -.17, 1.46), (.20, -.225, 1.02), sag=.0, n=9, r=.019)
    hr = V((-.30, -.36, 1.18))
    arm(m, R, hr, "skin", "steel", "leather", r=.066, hint=(-.4, .5, -1))
    with m.carry(hr):  # the hook-pole
        a, b = V((-.30, -.32, .06)), V((-.30, -.42, 2.16))
        m.limb(a, b, .026, .024, "wood", n=6)
        m.limb(b - V((0, 0, .10)), b + V((0, 0, .10)), .038, .034, "steel", n=6)
        pts = [b + V((0, 0, .08)), b + V((0, -.10, .22)), b + V((0, -.24, .20)), b + V((0, -.28, .06))]
        for k in range(3):
            m.limb(pts[k], pts[k + 1], .028 - k * .007, .021 - k * .007 if k < 2 else 0, "steel", n=4)
        m.limb(b + V((0, 0, .08)), b + V((0, 0, .36)), .026, 0, "steel", n=4)
    hl = V((.32, -.38, 1.12))
    arm(m, L, hl, "skin", "steel", "leather", r=.066, hint=(.4, .5, -1))
    with m.carry(hl):  # a hanging chain with an open collar
        cult_chain(m, hl, hl + V((.03, -.05, -.52)), sag=.0, n=8, r=.018)
        c = hl + V((.03, -.05, -.60))
        for k in range(6):
            u, v = pi / 2 + k * pi / 3.4, pi / 2 + (k + 1) * pi / 3.4
            m.limb(c + V((.09 * cos(u), 0, .09 * sin(u))), c + V((.09 * cos(v), 0, .09 * sin(v))), .020, .020, "rust", n=4)


if __name__ == "__main__":
    main()
