"""The places of the main menu pictures (menu.py): a way seen from the height of a man, its signs' room left free in front.

`build(kind, night, groups)` puts up the faction's place and lists its parts for the scene check. Buildings and things are the
town screen's own (town_kit.py, town_<kind>.py). What moves is noted in kit.MARKS: the game draws flames and smoke.
"""
import importlib
from math import cos, pi, radians as rad, sin

import bpy
from mathutils import Euler, Vector as V

import town_kit as kit

kit.land = lambda x, y: 0.0  # the way is flat (town parts stand on the land unless told otherwise)
from town_kit import *  # noqa: E402,F403
from town_kit import MADE, MARKS, TOWN  # noqa: E402

TOWN.update(mound=(0, 0, 1, 0), edge=1000, soil=kit.MUD, grass=kit.TURF)
POST_X = 3.6   # the posts of the signs and, beyond it, the buildings (menu.py)
WIDE = 4.5     # half the way between the houses, outside the Lantern Holds
LANES = []     # further roads of a place, for the scene check: (points, width)
END = {"humans": 27, "dead": 58, "beasts": 33, "cult": 46, "crown": 57}  # where the way ends: the gate, the keep, the den, the temple's steps, the citadel


def part(groups, name, fn, *args):
    old = len(MADE)
    fn(*args)
    groups.append((name, MADE[old:]))


def build(kind, night, groups):
    if kind == "humans":
        humans(night, groups)
        return
    town = importlib.import_module("town_" + kind)
    old = len(MADE)
    {"dead": dead, "beasts": beasts, "cult": cult, "crown": crown}[kind](town, groups)
    for o in MADE[old:]:  # the town's fires are made to be seen from far off
        if o.type == "LIGHT":
            o.data.energy *= .16
        elif o.type == "MESH" and o.name.startswith("box") and o.data.materials[0] == kit.WINDOW:
            bars(o)
    kit.WINDOW.node_tree.nodes["light"].inputs[1].default_value = 1.8  # as the town screen lights them, not white slabs
    for p, w in MARKS["flag"]:  # in the town screen the game hangs these cloths, here they are part of the picture
        mesh([p + V((x * w * .8, .02 * sin(x * 9), -z * w * .55 * (1 - x * .85) - x * w * .2)) for z in (0, 1) for x in (0, .25, .5, .75, 1)],
             [(i, i + 1, i + 6, i + 5) for i in range(4)], kit.CLOTH, .02)
    sky(night["sky"], 110)
    for y in (-3, 4, 12):  # the night sky and the far fires do not light the way enough
        lamp((0, y, 6.5), 130, night["lamp"], 1.0)


def bars(o):
    """A frame and two crossing bars on a window of the town screen, which is only a lit block: seen close it needs them."""
    size = [max(abs(v.co[i]) for v in o.data.vertices) * 2 for i in range(3)]
    thin = size.index(min(size))
    a, b = (i for i in range(3) if i != thin)
    for axis, other in ((a, b), (b, a)):
        for q in (-.5, 0, .5):
            c, s = [0, 0, 0], [0, 0, 0]
            c[other] = q * size[other]
            s[axis], s[other], s[thin] = size[axis] + .08, .05 if q == 0 else .09, size[thin] + .06
            bar = box(c, s, kit.BEAM, bev=0)
            bar.matrix_basis = o.matrix_basis @ bar.matrix_basis


def sky(colours, y):
    """A wall of sky far behind: from the land up through four colours, broken by cloud."""
    m = mat("sky", colours[0], emit=1.2)
    n, l = m.node_tree.nodes, m.node_tree.links
    em = n["light"]
    tx, sx, no, mm, mr, rp = (n.new("ShaderNode" + k) for k in ("TexCoord", "SeparateXYZ", "TexNoise", "Math", "MapRange", "ValToRGB"))
    no.inputs["Scale"].default_value, no.inputs["Detail"].default_value = .12 * 40 / y, 8
    mm.operation = "MULTIPLY_ADD"
    mm.inputs[1].default_value = y / 5
    mr.inputs[1].default_value, mr.inputs[2].default_value = -y / 5, y / 2
    for a, b in ((tx.outputs["Object"], sx.inputs[0]), (tx.outputs["Object"], no.inputs["Vector"]), (no.outputs[0], mm.inputs[0]), (sx.outputs[2], mm.inputs[2]),
                 (mm.outputs[0], mr.inputs[0]), (mr.outputs[0], rp.inputs[0]), (rp.outputs[0], em.inputs[0])):
        l.new(a, b)
    e = rp.color_ramp.elements
    e[0].color, e[1].color = (*colours[0], 1), (*colours[3], 1)
    e.new(.35).color = (*colours[1], 1)
    e.new(.62).color = (*colours[2], 1)
    box((0, y, y / 5), (y * 3.4, .2, y * 1.6), m, bev=0)


def check(kind, groups):
    import scene_check
    doors = [(a, b, w) for (a, w), (b, _) in zip(MARKS["door"], MARKS["front"])]
    corner = [p for p, _ in MARKS["yard"]]
    road = [V((0, y)) for y in range(-8, END[kind] + 1)]
    if kind == "humans" and any(n == "signs" for n, _ in groups):  # the signs hang on arms bolted to the houses, so they are one with them
        by = dict(groups)
        groups = [(n, o + by["signs"] if n == "houses" else o) for n, o in groups if n != "signs"]
    scene_check.check("menu_" + kind, groups, doors, [(road, 2 * (3.9 if kind == "humans" else WIDE))] + LANES, [], [corner[i:i + 4] for i in range(0, len(corner), 4)],
                      lambda x, y: 0.0, lambda p: p.y > -6, [("crag", "keep")])


# ---- the Lantern Holds: a street of their town with the gate at its end ----

GATE = 27
# Every house is the same: two floors, the upper one jutting out, five bays between posts.
WALL, LOW, HIGH, JUT, LONG, BAYS, FIRST = 3.9, 3.0, 3.0, .5, 5.8, 5, -8.5
BAY = (LONG - .2) / BAYS


def country():
    """Open land outside the gate: a road over a rise, bare trees, nobody. Returns its objects."""
    old = set(bpy.data.objects)
    rise = lambda x, y: 3.1 * (max(0, y - GATE - 2) / 13.5) ** 1.35 + .12 * sin(x * .9 + y * .5) * min(1, max(0, y - GATE - 3) / 4) + .05 * abs(x) * max(0, y - GATE - 4) / 12
    bend = lambda y: 1.15 * sin(max(0, y - GATE - 3.5) * .42) * min(1, max(0, y - GATE - 3.5) / 5)  # straight out of the gate first
    half = lambda y: 2.1 - .06 * (y - GATE)  # fills the gateway where it leaves it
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

    def bare(x, y, h):
        def branch(a, d, l, r, deep):
            b = a + d * l
            cyl(a, b, r, WOOD, r * .62, 7)
            for _ in range(2 if deep < 2 else 3) if deep else ():
                turn = V((R.uniform(-1, 1), R.uniform(-.4, .4), R.uniform(-.1, .75)))
                branch(b, (d + turn * .75).normalized(), l * R.uniform(.58, .78), r * .6, deep - 1)
        branch(V((x, y, rise(x, y) - .1)), V((R.uniform(-.12, .12), 0, 1)).normalized(), h * .36, h * .035, 4)

    for x, y, h in ((-2.3, GATE + 7.6, 3.0), (2.45, GATE + 11, 2.6), (-2.9, GATE + 13, 2.2), (1.8, GATE + 14, 2.0)):
        bare(x, y, h)
    for i in range(9):  # a broken fence along the road
        y = GATE + 3.6 + i * 1.05
        x = bend(y) + half(y) + .2
        if i != 4:
            cyl((x, y, rise(x, y) - .1), (x + R.uniform(-.06, .06), y, rise(x, y) + .55), .035, WOOD, n=6)
    return set(bpy.data.objects) - old


ARCH, SPRING, TOWERS = 2.1, 3.1, 5.6  # the gateway: half its width, where the arch starts; the towers' middles from it


def portcullis(y):
    """A grille of timber and iron, drawn up: it hangs out of a slot in the arch and runs in grooves down both sides."""
    r, low = ARCH, SPRING - .1
    top = lambda x: SPRING + max(0, r * r - x * x) ** .5
    for q in (-.24, .24):  # the stone lips of the groove, up the sides and round the vault
        for s in (-1, 1):
            box((s * (r - .07), y + q, SPRING / 2), (.18, .18, SPRING), CUT, bev=.02)
        for i in range(12):
            a = pi * (i + .5) / 12
            box((cos(a) * (r - .07), y + q, SPRING + sin(a) * (r - .07)), (.18, .18, pi * r / 12 + .02), CUT, (0, -a, 0), .02)
    for i in range(12):  # the dark of the slot between the lips
        a = pi * (i + .5) / 12
        box((cos(a) * (r - .01), y, SPRING + sin(a) * (r - .01)), (.03, .3, pi * r / 12 + .02), DARK, (0, -a, 0), 0)
    for k in range(9):
        x = (k - 4) * .45
        z = top(x)
        box((x, y, (low + z) / 2), (.15, .15, z - low), OAK, bev=.015)
        box((x, y, low + .07), (.18, .18, .2), IRON, bev=.01)
        cyl((x, y, low - .02), (x, y, low - .46), .11, IRON, .004, 8)
    for z in (low + .33, low + .98, low + 1.63):
        half = r if z <= SPRING else (r * r - (z - SPRING) ** 2) ** .5
        box((0, y - .1, z), (2 * half - .06, .07, .13), IRON, bev=.01)
        for k in range(9):
            if abs((k - 4) * .45) < half - .1:
                rivet(V(((k - 4) * .45, y - .13, z)), .035, IRON)


def gate():
    for s in (-1, 1):
        x = s * TOWERS
        cyl((x, GATE, 0), (x, GATE, 9.5), 2.1, STONE, n=24)
        cyl((x, GATE, 9.5), (x, GATE, 10.3), 2.48, STONE, n=24)
        for i in range(10):
            a = i * pi / 5
            box((x + cos(a) * 2.2, GATE + sin(a) * 2.2, 10.65), (.6, .6, .8), STONE, (0, 0, a))
        for z in (6.0, 7.8):
            box((s * (TOWERS - .5), GATE - 2.06, z), (.14, .2, .8), DARK, bev=0)  # arrow slits
        box((s * 13.6, GATE + .3, 3.6), (14, 2.2, 7.2), STONE)
        plate([(-.6, 0), (.6, 0), (.6, -2.6), (.28, -2.2), (0, -2.9), (-.28, -2.3), (-.6, -2.7)], (s * 3.95, GATE - 1.85, 8.0), .03, RED)
        cyl((s * 3.95 - .75, GATE - 1.85, 8.02), (s * 3.95 + .75, GATE - 1.85, 8.02), .05, WOOD)
    with Spot(0, GATE, z=0):
        kit.gate(2 * ARCH, SPRING, 2 * TOWERS, 8.4, 3.0, STONE, CUT, swing=145, arched=True)
    MARKS["door"].pop(), MARKS["front"].pop()  # it is the road's own end, not a house door
    for s in (-1, 1):  # the cut stones up both sides of the opening, long and short by turns
        for i in range(int(SPRING / .44)):
            w = .75 if i % 2 else .5
            box((s * (ARCH + w / 2), GATE - 1.5, .22 + i * .443), (w, .36, .41), CUT, bev=.04)
        box((s * (ARCH + .42), GATE - 1.52, SPRING + .02), (.88, .42, .24), CUT, bev=.04)  # where the arch springs
    box((0, GATE - 1.54, SPRING + ARCH + .42), (.55, .42, .8), CUT, bev=.05)  # the keystone
    box((0, GATE - 1.5, 7.55), (2 * TOWERS - 4.0, .35, .28), CUT, bev=.04)
    for i in range(6):
        box((-3.1 + i * 1.24, GATE - 1.25, 8.85), (.7, .55, .9), STONE)
    for x in range(-20, 21, 2):
        if abs(x) > 8:
            box((x, GATE - .6, 7.7), (1, .6, 1), STONE)
    portcullis(GATE)
    for s in (-1, 1):  # torches on the gate wall, above the open leaves
        x, y = s * 3.2, GATE - 1.56
        cyl((x, y, 5.3), (x, y - .35, 6.0), .06, WOOD)
        box((x, y + .02, 5.35), (.22, .12, .3), IRON)
        MARKS["torch"].append((V((x, y - .35, 5.95)), .5))
        lamp((x - s * .3, y - .9, 6.2), 160)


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
                MARKS["door"].append((V((bx, y, 0)), .9)), MARKS["front"].append((V((bx + f, y, 0)), .9))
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
    """Barrels and crates against the walls between the doors, the barricade drawn aside, two braziers."""
    for x, y in ((-3.05, 2.2), (-3.15, 3.0), (-2.8, 2.65), (3.15, 3.2), (3.0, 4.0), (-3.05, -2.2)):
        barrel(x, y)
    for x, y, s, a in ((3.0, 1.7, .8, .2), (3.1, -1.6, .62, .6), (3.1, 8.6, .5, .5), (-3.05, 8.0, .8, .1), (-3.0, 9.0, .6, .5)):
        crate(x, y, s, a)
    for s in (-1, 1):  # the barricade, drawn aside to both walls
        for i in range(2):
            x = s * (2.45 + i * .7)
            for q in (-1, 1):
                cyl((x - q * .4, 14.9 - .3 * i, 0), (x + q * .4, 15.1 - .3 * i, 1.6), .07, WOOD, .02)
        cyl((s * 2.0, 15.1, .8), (s * 3.6, 14.5, .8), .09, WOOD)
    for x, y in ((-2.35, 8.5), (2.35, 8)):  # braziers; the game draws the flames
        cyl((x, y, .75), (x, y, 1.1), .2, IRON, .34, 18)
        for i in range(14):
            ball((x + R.uniform(-.24, .24), y + R.uniform(-.24, .24), 1.08), .07, DARK if i % 3 else FLAME)
        for a in (0, 2.1, 4.2):
            cyl((x + cos(a) * .35, y + sin(a) * .35, 0), (x + cos(a) * .18, y + sin(a) * .18, .85), .025, IRON)
        lamp((x, y, 1.7), 190, (1, .45, .14), .2)
        MARKS["fire"].append((V((x, y, 1.08)), .62))


def humans(night, groups):
    global CUT, OAK
    CUT = mat("cut stone", (.25, .23, .2), .9, scale=5, var=.3, bump=.6)
    OAK = mat("grille oak", (.16, .09, .045), .7, scale=5, stretch=(6, 6, 1), bump=.6)
    box((0, 14, -.1), (60, 60, .2), COBBLE, bev=0)
    part(groups, "gate", gate)
    part(groups, "houses", lambda: [house(side, FIRST + LONG * k) for k in range(5) for side in (-1, 1)])
    part(groups, "clutter", clutter)
    land = country()
    sky(night["sky"], GATE + 16)
    glow = [lamp((0, GATE + 5, 3), 5200, (1, .36, .1), 1.5), lamp((9, GATE + 6, 10), 3000, (1, .36, .1), 2)]
    d = bpy.data.lights.new("dusk", "SUN")  # low from behind the hills, on the open country only
    d.energy, d.color, d.angle = 5, (1, .42, .16), .1
    dusk = bpy.data.objects.new("dusk", d)
    dusk.rotation_euler = (rad(-68), 0, rad(18))
    bpy.context.scene.collection.objects.link(dusk)
    for state, lights in (("EXCLUDE", glow), ("INCLUDE", [dusk, lamp((0, GATE + 5, 3), 2600, (1, .4, .14), 1.5)])):
        group = bpy.data.collections.new(state)  # the state is kept in the collection, so each needs its own
        for o in land:
            group.objects.link(o)
        for c in group.collection_objects:
            c.light_linking.link_state = state
        for o in lights:
            o.light_linking.receiver_collection = group


# ---- the other three ----

def dead(town, groups):
    """An avenue of crypts and leaning houses up to the black spires on their crag."""
    box((0, 40, -.15), (90, 140, .2), kit.MUD, bev=0)
    box((0, 26, -.1), (6.6, 72, .2), kit.PAVE, bev=0)

    def row(side, kinds):
        for i, c in enumerate(kinds):
            town.hovels([(side * (WIDE + (3.3 if c % 3 else 3.2)), -5.6 + i * 6.6, -side * 90, 4.8 if c % 3 else 6.8, c)])  # clear of the posts

    part(groups, "row left", row, -1, (1, 3, 2, 4, 0))
    part(groups, "row right", row, 1, (4, 2, 3, 1, 0))
    for y in (10.8, 24):
        with Spot(0, y, z=0):
            part(groups, "rib", kit.rib, 0, 0, 6.6, 3.5)
    for s in (-1, 1):
        for y in (4.3, 17.4, 33, 43):
            part(groups, "obelisk", town.obelisk, s * 3.5, y, 4.6)
        for y in (8.2, 34):
            with Spot(s * 2.2, y, z=0):
                part(groups, "brazier", kit.firepot, 0, 0, 1.0 if y < 20 else 1.3)
        for i in range(10):
            part(groups, "grave", town.grave, s * R.uniform(5, 11), 28 + i * 2.6 + R.uniform(-.5, .5), 1.2)

    def crag():
        for _ in range(60):
            x, y = R.uniform(9, 26) * R.choice((-1, 1)), R.uniform(58, 74)
            blob((x, y, R.uniform(-.5, 1.5)), R.uniform(1.5, 4.5), kit.ROUGH)

    part(groups, "crag", crag)
    with Spot(0, 64, z=0):
        part(groups, "keep", town.keep, 3)
    for x, y, h in ((-15, 3, 10), (15, 9, 11), (-16, 20, 12), (16, 24, 10), (-13, 34, 13), (14, 36, 12), (-21, 48, 14), (22, 46, 13), (-13.5, 45, 8), (14, 50, 9)):
        part(groups, "dead tree", kit.tree, x, y, h, False)


def beasts(town, groups):
    """The war camp: a track between hide tents, bone and totems up to the den under the ancient tree."""
    box((0, 40, -.15), (110, 160, .2), kit.TURF, bev=0)

    kit.road([(0, -10), (0, 0), (.2, 12), (-.2, 22), (0, 33)], 6.4, kit.SOIL)  # trodden earth
    for side, things in ((-1, ((-4.5, "tent", 2.6), (1.4, "lean", 4.2), (7.2, "tent", 3.0), (14.4, "tent", 2.4), (20.6, "lean", 4.6), (27, "tent", 2.8))),
                         (1, ((-3.6, "lean", 4.2), (2.6, "tent", 2.8), (9, "tent", 2.3), (15, "lean", 4.6), (21.6, "tent", 3.1), (28.4, "tent", 2.4)))):
        for y, what, size in things:
            x = side * (WIDE + .2 + (size if what == "tent" else 1.9))
            with Spot(x, y, -side * 90 + R.uniform(-8, 8), z=0):
                if what == "tent":
                    part(groups, "tent", town.tent, size, size * 1.4, True, kit.HIDE if size > 2.5 else kit.CANVAS)
                else:
                    part(groups, "lean-to", town.lean_to, size)
    kit.DARK.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0  # the den's mouth takes no shine
    for s in (-1, 1):
        part(groups, "pike", town.pike, s * 3.9, 18, 3.6)
        with Spot(s * 2.35, 8.2, z=0):
            part(groups, "brazier", kit.firepot, 0, 0)
        with Spot(s * 3.7, -5.6, z=0):
            part(groups, "torch", kit.torch, 0, 0, 2.6)

    def great_fire():
        with Spot(-2.6, 21, z=0):
            for i in range(10):
                a = i * 2 * pi / 10
                blob((cos(a) * 1.2, sin(a) * 1.1, .1), .32, kit.ROUGH)
            for i in range(8):
                a = i * 2 * pi / 8
                cyl((cos(a) * .95, sin(a) * .9, 0), (cos(a) * .1, sin(a) * .1, 1.5), .11, WOOD, .07, 7)
            cyl((0, 0, 0), (0, 0, .3), .9, kit.COALS, .5, 10)
            fire((0, -.3, .3), 1.5, 500)
            smoke((0, 0, 2), 1.4)

    part(groups, "great fire", great_fire)
    with Spot(0, 37, z=0):
        part(groups, "den", town.den, 3)

    def wood():
        grown = []
        for i in range(260):
            x, y = R.uniform(-48, 48), R.uniform(2, 88)
            old = i % 5 == 0
            h = R.uniform(12, 17) if old else R.uniform(9, 16)
            r = h * (.34 if old else .2)
            if (abs(x) > 13 or y > 55) and all((x - u) ** 2 + (y - v) ** 2 > (r + w) ** 2 * .8 for u, v, w in grown):
                grown.append((x, y, r))
                (town.oak if old else kit.tree_far)(x, y, h)

    wood()


def cult(town, groups):
    """A street of brick houses, shrines, ash and pyres up to the temple with fire for a crown."""
    box((0, 40, -.15), (90, 160, .2), kit.ASH, bev=0)
    box((0, 20, -.1), (7.4, 62, .2), kit.PAVE, bev=0)

    def row(side, floors):
        for i, f in enumerate(floors):
            town.rows([(side * (WIDE + 3.4), -5.8 + i * 6.5, -side * 90, 5.4, f, i + (side > 0))])

    part(groups, "row left", row, -1, (2, 3, 2, 3, 2))
    part(groups, "row right", row, 1, (3, 2, 3, 2, 2))

    def shrine(x, y):
        """An iron saint on a stone, candles round its feet."""
        with Spot(x, y, z=0):
            box((0, 0, .45), (.9, .9, 1.0), kit.ROUGH, bev=.06)
            cyl((0, 0, .9), (0, 0, 2.3), .26, IRON, .13, 8), ball((0, 0, 2.48), .19, IRON, 10, 8)
            beam((-.55, 0, 1.9), (.55, 0, 1.9), .09, IRON)
            ring((0, .1, 2.55), .34, .035, GOLD)
            for i in range(5):
                q = -.34 + i * .17
                cyl((q, -.36, .94), (q, -.36, 1.12 + .06 * (i % 2)), .035, PAPER, n=6)
            fire((0, -.42, 1.18), .2, 120)

    for s in (-1, 1):
        for y in (.6, 13.6):
            part(groups, "shrine", shrine, s * 3.75, y)
        with Spot(s * 2.35, 8.2, z=0):
            part(groups, "brazier", kit.firepot, 0, 0)
        part(groups, "pyre", town.pyre, s * 3.4, 25.5, 1.6)

        def gibbet(x=s * 3.9, y=17, q=s):
            beam((x, y, -.2), (x, y, 3.9), .18), beam((x, y, 3.8), (x - q * 1.1, y, 3.8), .14), beam((x, y, 3.1), (x - q * .6, y, 3.8), .1)
            cyl((x - q * 1.0, y, 3.8), (x - q * 1.0, y, 3.45), .03, IRON, n=5)
            town.cage(x - q * 1.0, y, 1.55)

        part(groups, "gibbet", gibbet)
        part(groups, "pyre far", town.pyre, s * 4.6, 30.5, 1.5)
    with Spot(0, 52, z=0):
        part(groups, "temple", town.temple, 2)
    for y, half in ((37, 22), (58, 28)):  # lanes to the houses further off
        box((0, y, -.09), (2 * half, 4, .2), kit.PAVE, bev=0)
        LANES.append(([V((-half, y)), V((half, y))], 4))
    for x, y in ((-18, 43), (19, 43), (-22, 64), (24, 64), (-14, 65), (15, 65)):
        part(groups, "houses far", town.rows, [(x, y, 0, 7, 2, int(abs(x)))])


def crown(town, groups):
    """A street of limewashed houses, guns and iron lamps along it, up to the citadel under its copper domes."""
    box((0, 40, -.15), (110, 160, .2), kit.MUD, bev=0)
    box((0, 24, -.1), (7.4, 70, .2), kit.PAVE, bev=0)

    def row(side, floors):
        for i, f in enumerate(floors):
            town.casa([(side * (WIDE + 4.2), -5.4 + i * 8.4 + (i > 4) * 9.2, -side * 90, 8, 6, f, i * 2 + (1 if (i + (side > 0)) % 2 else 2))])

    part(groups, "row left", row, -1, (2, 2, 2, 2, 2, 2))
    part(groups, "row right", row, 1, (2, 2, 2, 2, 2, 2))

    def gun(turn):
        """A bronze gun on its carriage, a pile of balls beside it."""
        kit.axle(0, .62, .55)
        for s in (-1, 1):
            beam((s * .24, .5, .66), (s * .18, -1.7, .12), .15, kit.FRESH)
        town.barrel_of((0, -.7, .8), (0, 1.5, 1.0), .22)

    def balls():
        for z, k in ((.13, 3), (.33, 2), (.52, 1)):
            for i in range(k):
                for j in range(k):
                    ball(((i - (k - 1) / 2) * .25, (j - (k - 1) / 2) * .25, z), .13, IRON, 12, 8)

    def lantern():
        """An iron post with a lamp of glass and brass."""
        cyl((0, 0, -.2), (0, 0, 3.0), .07, IRON, .05, 10)
        cyl((0, 0, .1), (0, 0, .5), .13, IRON, .09, 10)
        box((0, 0, 3.05), (.34, .34, .06), GOLD, bev=0), cyl((0, 0, 3.07), (0, 0, 3.48), .11, kit.WINDOW, n=8)
        for q in (-1, 1):
            for r in (-1, 1):
                beam((q * .14, r * .14, 3.05), (q * .14, r * .14, 3.5), .035, IRON)
        cyl((0, 0, 3.48), (0, 0, 3.75), .26, GOLD, .03, 4)
        lamp((0, 0, 3.3), 900, kit.GLOW, .2)

    for s in (-1, 1):
        for y in (7.2, 17.2, 24, 32.4):  # between the doors
            with Spot(s * 3.55, y, z=0):
                part(groups, "lantern", lantern)
        with Spot(s * 2.5, 15.8, z=0):
            part(groups, "brazier", kit.firepot, 0, 0)
        with Spot(s * 3.1, 11.6, 180 - s * 22, z=0):
            part(groups, "gun", gun, 0)
        with Spot(s * 2.7, 8.6, z=0):
            part(groups, "balls", balls)
    with Spot(0, 62, k=.8, z=0):
        part(groups, "keep", town.keep, 3)
    for x, y, lv in ((21, 46.5, 0), (-21, 46.5, 1)):  # the works behind the houses smoke over the roofs
        with Spot(x, y, z=0):
            part(groups, "works", town.coal_mine if lv else town.workshop, 2)
    box((0, 37.5, -.09), (46, 4, .2), kit.PAVE, bev=0)  # the lane to them
    for q in (-1, 1):
        box((q * 21, 41, -.09), (4, 4, .2), kit.PAVE, bev=0)
    LANES.append(([V((-21, 42)), V((-21, 37.5)), V((21, 37.5)), V((21, 42))], 4))
