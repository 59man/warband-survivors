"""Pictures of the main menu and the oak buttons (owner notes 13, 20 and 32).

blender -b -P tools/blender/menu.py -- <humans|dead|beasts|cult|crown> [--percent 100] [--samples 64] [--only street,new,quick]
    assets/ui/menu/<kind>/street.webp  the faction's place (menu_scenes.py) without signs and flames, 2560 x 1440
    assets/ui/menu/<kind>/<sign>.webp  one transparent picture for each sign with the thing under it (no lettering: the game writes it)
    assets/ui/menu/<kind>/places.json  where they go, in pixels of the full picture, and the colours of what moves (game/main_menu.gd)
blender -b -P tools/blender/menu.py -- <kind> --check   (scene_check.py: things in each other, doors, roads, floating parts)
blender -b -P tools/blender/menu.py -- oak [--samples 64]
    assets/ui/oak_<state>.png and oak_tall_<state>.png, 2.5 pixels for one unit (ui/oak_plate.gd)

The six signs hang at the same places in every picture (SIGNS), so one menu layout serves all.
"""
import json
import os
import sys
from math import atan2, cos, pi, radians as rad, sin

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector as V

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:]
WHAT = ARGS[0]


def arg(name, default):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
UI = os.path.join(ROOT, "assets", "ui")
SIZE = (2560, 1440)
SAMPLES = int(arg("--samples", 64))

# Each faction's night: the haze (distance it ends at, how thick, colour), the moon (strength, colour), the light of the sky
# (colour, strength), the sky behind everything (from the land up), and for the game: the tint of the flames, the colour of the
# fire light, of the embers and of the ash.
NIGHTS = {
    "humans": {"haze": (62, .8, (.035, .026, .032)), "moon": (1.6, (.5, .66, 1)), "air": ((.028, .04, .075), 1.4),
               "sky": ((.95, .2, .03), (.4, .06, .018), (.07, .03, .035), (.012, .018, .04)),
               "flame": (1, 1, 1), "light": (1, .45, .14), "lamp": (1, .66, .36), "embers": (1, .55, .18), "ash": (.75, .7, .68, .45)},
    "dead": {"haze": (130, .6, (.022, .05, .046)), "moon": (2.2, (.55, .8, .85)), "air": ((.035, .075, .075), 1.5),
             "sky": ((.14, .34, .2), (.04, .12, .1), (.014, .035, .045), (.006, .01, .024)),
             "flame": (.28, 1.5, 2.6), "light": (.2, 1, .45), "lamp": (.72, 1, .76), "embers": (.35, 1, .55), "ash": (.6, .68, .66, .45)},
    "beasts": {"haze": (120, .55, (.035, .04, .034)), "moon": (2.2, (.55, .7, 1)), "air": ((.035, .055, .08), 1.5),
               "sky": ((.6, .2, .035), (.2, .075, .035), (.035, .04, .055), (.008, .014, .032)),
               "flame": (1, 1, 1), "light": (1, .5, .14), "lamp": (1, .68, .4), "embers": (1, .6, .2), "ash": (.7, .65, .55, .3)},
    "cult": {"haze": (120, .6, (.06, .028, .018)), "moon": (1.5, (.65, .65, .9)), "air": ((.05, .032, .04), 1.4),
             "sky": ((.8, .2, .02), (.3, .05, .012), (.085, .028, .022), (.022, .012, .018)),
             "flame": (1, 1, 1), "light": (1, .38, .1), "lamp": (1, .62, .34), "embers": (1, .45, .12), "ash": (.62, .55, .5, .6)},
    "crown": {"haze": (125, .55, (.045, .04, .036)), "moon": (2.3, (.6, .74, 1)), "air": ((.04, .05, .078), 1.5),
              "sky": ((.85, .40, .08), (.34, .14, .05), (.06, .055, .07), (.012, .02, .045)),
              "flame": (1, 1, 1), "light": (1, .55, .18), "lamp": (1, .72, .42), "embers": (1, .62, .22), "ash": (.6, .58, .56, .4)},
}
if WHAT == "oak":
    S = paint.start(None)
else:
    paint.NIGHT = (9, *NIGHTS[WHAT]["haze"])
    import town_kit as kit  # noqa: E402  (reads the same arguments; it makes the faction's materials)
    S = kit.S
from paint import *  # noqa: E402,F403  (after start: it makes the materials)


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
            render(os.path.join(UI, "oak_%s%s.png" % ("tall_" if tall else "", state)), SAMPLES)


# ---- where things are in the picture ----

def at(u, v, d):
    """The point `d` metres down the way that shows at (u, v) of the picture (0..1 from the top left)."""
    w = 36 / S.camera.data.lens
    p = S.camera.rotation_euler.to_matrix() @ V(((u - .5) * w, (.5 - v) * w * 9 / 16, -1))
    return S.camera.location + p * (d / p.y)


def pixel(p):
    q = world_to_camera_view(S, S.camera, V(p))
    return q.x * SIZE[0], (1 - q.y) * SIZE[1]


# ---- the signs ----

def chain(a, b, r=.035):
    a, b = V(a), V(b)
    n = max(2, round((b - a).length / (r * 3.1)))
    for i in range(n):
        ring(a.lerp(b, (i + .5) / n), r, r * .3, IRON, (pi / 2, 0, 0) if i % 2 else (pi / 2, 0, pi / 2), (1, 1.6, 1))


def board(p, w, h):
    plate(plank(w, h, .012, 16), p, .07, ST["board"])
    for s in (-1, 1):
        box(p + V((s * (w / 2 - .12), -.05, 0)), (.07, .03, h * 1.04), ST["strap"])
        for q in (-1, 1):
            rivet(p + V((s * (w / 2 - .12), -.065, q * h * .32)), .02, ST["stud"])
    ST["crest"](p, w, h)


def sword(a, b, w=.07):
    """Pommel at `a`, point at `b`; a blade with a ridge that tapers to the point."""
    a, b = V(a), V(b)
    d, L = (b - a).normalized(), (b - a).length
    side, g = d.cross(V((0, 1, 0))), a + d * L * .22
    cyl(a, g, w * .36, LEATHER)
    for i in range(6):
        ring(a.lerp(g, (i + 1) / 7), w * .37, w * .06, ST["hilt"], (0, atan2(d.x, d.z), 0))
    tube([g - side * L * .13 - d * .015, g - side * L * .06 + d * .01, g + side * L * .06 + d * .01, g + side * L * .13 - d * .015], w * .3, ST["hilt"], False)
    ball(a, w * .7, ST["hilt"])
    for s in (-1, 1):
        ball(g + s * side * L * .13 - d * .015, w * .4, ST["hilt"])
    rings = [(0, 1), (.72, .74), (.9, .52), (1, .02)]
    q, ridge = b - g, V((0, -w * .3, 0))
    v = [p for t, k in rings for p in (g + q * t - side * w * k, g + q * t + ridge * k, g + q * t + side * w * k, g + q * t - ridge * k)]
    mesh(v, [(i * 4 + j, i * 4 + (j + 1) % 4, i * 4 + 4 + (j + 1) % 4, i * 4 + 4 + j) for i in range(3) for j in range(4)], STEEL, smooth=False)


def heater(c, s):
    """A knight's shield, bent round its upright axis."""
    wide = lambda t: .5 if t < .42 else .5 * max(0, 1 - ((t - .42) / .58) ** 1.9) ** .62
    rows, cols = 26, 10
    bend = lambda x: .42 * x * x
    pt = lambda x, t, y=0: c + V((x * s, bend(x) * s + y, (.56 - t * 1.3 + (.05 * cos(x * pi) if t == 0 else 0)) * s))
    for q, m in ((-1, ST["one"]), (1, ST["two"])):
        v = [pt(q * wide(i / rows) * j / cols, i / rows) for i in range(rows + 1) for j in range(cols + 1)]
        mesh(v, [(i * (cols + 1) + j, i * (cols + 1) + j + 1, (i + 1) * (cols + 1) + j + 1, (i + 1) * (cols + 1) + j) for i in range(rows) for j in range(cols)], m, .05)
    edge = [pt(-.5 + i / 12, 0) for i in range(13)] + [pt(wide(i / rows), i / rows) for i in range(1, rows)] + [pt(0, 1)] + [pt(-wide(i / rows), i / rows) for i in range(rows - 1, 0, -1)]
    tube(edge, .035 * s, ST["hilt"])
    for i in range(0, len(edge), 5):
        rivet(edge[i] + V((0, -.03, 0)), .02, STEEL)
    ST["emblem"](c, s)


def tower_emblem(c, s):
    """A burning tower, gold."""
    g = [(-.16, -.34), (.16, -.34), (.13, .08), (.19, .1), (.19, .24), (.1, .24), (.1, .17), (.045, .17), (.045, .24), (-.045, .24), (-.045, .17), (-.1, .17), (-.1, .24), (-.19, .24), (-.19, .1), (-.13, .08)]
    plate([(x * s, z * s) for x, z in g], c + V((0, -.05, -.02 * s)), .03, GOLD, .008)
    plate([(-.05 * s, -.34 * s), (.05 * s, -.34 * s), (.05 * s, -.18 * s), (0, -.12 * s), (-.05 * s, -.18 * s)], c + V((0, -.075, -.02 * s)), .02, DARK, .002)
    for x, h in ((-.09, .17), (0, .24), (.09, .15)):
        plate([(x * s - .035 * s, .27 * s), (x * s + .035 * s, .27 * s), (x * s + .01 * s, (.27 + h) * s)], c + V((0, -.05, -.02 * s)), .02, GOLD, .006)


def skull_emblem(c, s):
    kit.skull(c + V((0, -.02, .02 * s)), .2 * s)
    for q in (-1, 1):
        beam_between(c + V((-.24 * s * q, -.04, -.22 * s)), c + V((.24 * s * q, -.04, -.44 * s)), .028 * s, kit.BONE)


def horn_emblem(c, s):
    import town_beasts
    town_beasts.beast_skull(tuple(c + V((0, -.02, .06 * s))), .2 * s, (.35, .4 * s, .05 * s))


def flame_emblem(c, s):
    f = [(0, .34), (.07, .16), (.04, .06), (.14, .12), (.2, -.08), (.13, -.25), (0, -.31), (-.13, -.25), (-.2, -.06), (-.11, .04), (-.09, -.04), (-.06, .14)]
    plate([(x * s, z * s) for x, z in f], c + V((0, -.05, 0)), .03, GOLD, .008)
    plate([(x * s * .45, z * s * .45 - .11 * s) for x, z in f], c + V((0, -.075, 0)), .02, ST["one"], .002)


def sun_emblem(c, s):
    """A brass sun with a toothed wheel for its heart."""
    import town_crown
    town_crown.sun(c.x, c.y - .06, c.z, .27 * s, .02)
    ring(c + V((0, -.06 - .045 * s, 0)), .085 * s, .02 * s, IRON, (pi / 2, 0, 0))


def beam_between(a, b, r, m):
    cyl(a, b, r, m, n=8)
    for q in (a, b):
        ball(q, r * 1.5, m, 8, 6)


def o_new(p, s):
    c = p + V((0, 0, -.6 * s))
    for q in (-1, 1):
        sword(c + V((q * .74 * s, .16, .46 * s)), c + V((-q * .6 * s, .16, -.8 * s)), .075)
    heater(c, s * .88)


def o_quick(p, s):
    c = p + V((0, 0, -.55 * s))
    cyl(c + V((0, .03, 0)), c + V((0, -.05, 0)), .5 * s, ST["face"], .47 * s, 40)
    for i in range(-3, 4):
        box(c + V((i * .13 * s, -.052, 0)), (.008, .006, .92 * s * (1 - (i / 4.2) ** 2) ** .5), DARK, bev=0)
    ring(c + V((0, -.03, 0)), .49 * s, .04, IRON)
    cyl(c + V((0, -.05, 0)), c + V((0, -.16, 0)), .15 * s, STEEL, .05 * s, 24)
    ring(c + V((0, -.06, 0)), .16 * s, .015, ST["hilt"])
    for i in range(12):
        rivet(c + V((cos(i * pi / 6) * .43 * s, -.05, sin(i * pi / 6) * .43 * s)), .022, ST["stud"])
    for q in (-1, 1):
        y = -.16 * s - (.032 if q > 0 else 0)  # one lies on the boss, the other on it
        sword(c + V((q * .56 * s, y, -.6 * s)), c + V((-q * .55 * s, y, .64 * s)), .062)


o_quick.drop = .27  # a round shield: its rim lies lower where the chains meet it


def o_continue(p, s):
    c = p + V((0, 0, -.42 * s))
    cyl(p + V((-.3 * s, 0, -.06)), p + V((.3 * s, 0, -.06)), .022 * s, IRON)  # the bar the chains hold, the lantern under its middle
    cyl(c + V((0, 0, .24 * s)), c + V((0, 0, .42 * s)), .21 * s, IRON, .03, 6)
    cyl(c + V((0, 0, -.3 * s)), c + V((0, 0, -.24 * s)), .21 * s, IRON, .21 * s, 6)
    cyl(c + V((0, 0, -.24 * s)), c + V((0, 0, -.08 * s)), .06 * s, PAPER)
    cyl(c + V((0, 0, -.08 * s)), c + V((0, 0, .1 * s)), .045 * s, ST["fire"], .004)
    for i in range(6):
        a = i * pi / 3
        cyl(c + V((cos(a) * .18 * s, sin(a) * .18 * s, -.26 * s)), c + V((cos(a) * .18 * s, sin(a) * .18 * s, .26 * s)), .014, IRON)
    for z in (-.08, .1):
        tube([c + V((cos(i * pi / 3) * .18 * s, sin(i * pi / 3) * .18 * s, z * s)) for i in range(6)], .008, IRON)
    lamp(c + V((0, -.32, 0)), 30, N["lamp"])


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
            box(c + V((q * .55 * s, .0, z * .31 * s)), (.08 * s, .05, .08 * s), ST["hilt"], (0, 0, q * .1))
    box(c + V((.02 * s, -.05, -.16 * s)), (.045 * s, .01, .52 * s), ST["two"])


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
    "options": (.845, .75, 4.6, 1, .9, .235, o_options, .64),
}


def signs():
    """Hang the signs. Returns for each: its objects, the board's rectangle and the point it swings round, in pixels."""
    out = {}
    for key, (u, v, d, side, w, h, thing, s) in SIGNS.items():
        near = ST["depth"](S.camera.location.y + d) - S.camera.location.y
        w, h, s = (k * near / d for k in (w, h, s))  # as large in the picture as at `d`
        p = at(u, v, near)
        top = p + V((0, 0, .42 * s + .12))
        ST["hold"](top, side, w * .5)
        lamp(p + V((0, -1.5, .3)), 27, N["lamp"], .35)
        old = set(bpy.data.objects)
        for q in (-1, 1):
            chain(top + V((q * w * .36, 0, 0)), p + V((q * w * .36, 0, h / 2)))
            chain(p + V((q * w * .2, 0, -h / 2)), p + V((q * w * .2, 0, -h / 2 - getattr(thing, "drop", .16))))
        board(p, w, h)
        thing(p + V((0, 0, -h / 2 - .1)), s)
        out[key] = (set(bpy.data.objects) - old, rect(p, w - .3, h), pixel(top))
    # the signpost out of town
    p = at(.162, .885, 4.4)
    old = set(bpy.data.objects)
    cyl((p.x + .1, p.y + .1, -.2), (p.x + .1, p.y + .1, p.z + .32), .06, ST["pole"])
    cyl((p.x + .1, p.y + .1, p.z + .32), (p.x + .1, p.y + .1, p.z + .42), .075, ST["strap"], .01, 8)
    plate([(-.58, 0), (-.4, .21), (-.38, .14), (.5, .15), (.47, .03), (.52, -.13), (-.38, -.14), (-.4, -.21)], p, .07, ST["board"])
    for q in (-1, 1):
        rivet(p + V((.1 + q * .32, -.05, 0)), .022, ST["stud"])
    lamp(p + V((0, -1.5, .7)), 36, N["lamp"], .35)
    out["quit"] = (set(bpy.data.objects) - old, rect(p + V((.03, 0, 0)), .6, .26), pixel(p + V((.1, .1, -1.2))))
    return out


def rect(p, w, h):
    a, b = pixel(p + V((-w / 2, -.04, h / 2))), pixel(p + V((w / 2, -.04, -h / 2)))
    return [round(a[0]), round(a[1]), round(b[0] - a[0]), round(b[1] - a[1])]


def seen(p, m, hanging):
    """Is the place `p` of a flame `m` wide open to the camera (what hangs on the signs aside)?"""
    dg = bpy.context.evaluated_depsgraph_get()
    way = p - S.camera.location
    far, way = way.length - m, way.normalized()
    start = S.camera.location
    while True:
        hit, loc, _, _, ob, _ = S.ray_cast(dg, start, way, distance=max(0, far - (start - S.camera.location).length))
        if not hit or ob.original.name not in hanging:
            return not hit
        start = loc + way * .01


def banner():
    """The cloth with the title across the way, torn at its lower edge, on a pole that the walls or two posts carry."""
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
    mesh(v, [(i * 9 + k, i * 9 + k + 1, i * 9 + k + 10, i * 9 + k + 9) for i in range(n) for k in range(8)], ST["cloth"], .012)
    z = c.z + h / 2 + .03
    cyl((-4.2, c.y, z), (4.2, c.y, z), .04, ST["pole"])
    for i in range(9):
        ring((c.x - w / 2 + .1 + i * (w - .2) / 8, c.y, c.z + h / 2 + .01), .06, .012, IRON, (0, pi / 2, 0))
    ST["ends"](c.y, z)
    lamp(c + V((0, -1.5, .7)), 40, N["lamp"], .35)
    return rect(c + V((0, 0, .03)), w - .3, .62)


# ---- how a faction holds and dresses its signs ----

def bracket_hold(p, side, reach):
    """An iron arm bolted to a house's post."""
    scenes.bracket(p, side, reach)


def post(x, y, z):
    """A post in the ground with the faction's finial on it."""
    cyl((x, y, -.3), (x, y, z), .1, ST["pole"], .075, 10)
    for h in (.35, z - .25):
        cyl((x, y, h), (x, y, h + .09), .13, ST["strap"], n=10)
    ST["finial"](V((x, y, z)))


def post_hold(p, side, reach):
    """An arm from a post of its own beside the way, with a brace under it."""
    x = side * scenes.POST_X
    post(x, p.y, p.z + .28)
    cyl((x, p.y, p.z), (p.x - side * reach, p.y, p.z), .045, ST["pole"])
    ball((p.x - side * reach, p.y, p.z), .065, ST["strap"])
    cyl((x, p.y, p.z - .9), (x - side * min(.9, abs(x - p.x)), p.y, p.z), .035, ST["pole"])


def skull_finial(p):
    kit.skull(p + V((0, 0, .14)), .17)


def horn_finial(p):
    import town_beasts
    town_beasts.beast_skull(tuple(p + V((0, 0, .16))), .2, (.5, .5, .05), kit.WOOD)


def spike_finial(p):
    ball(p + V((0, 0, .08)), .12, IRON)
    for a, d in (((0, 0, .15), (0, 0, .55)), ((.08, 0, .1), (.32, 0, .3)), ((-.08, 0, .1), (-.32, 0, .3))):
        cyl(p + V(a), p + V(a) + V(d), .045, IRON, .004, 6)


def sun_finial(p):
    """A brass sun on edge over a ball."""
    import town_crown
    ball(p + V((0, 0, .04)), .1, GOLD)
    town_crown.sun(p.x, p.y, p.z + .33, .2, .03)


def plain(p, w, h):
    pass


def skull_crest(p, w, h):
    """Two little skulls on the upper corners."""
    for q in (-1, 1):
        kit.skull(p + V((q * (w / 2 - .03), -.04, h / 2 + .02)), .085)


def horn_crest(p, w, h):
    for q in (-1, 1):
        kit.horn(p + V((q * (w / 2 - .08), -.02, h / 2 - .05)), (q, 0, .75), .4, .05)


def spike_crest(p, w, h):
    for i in range(7):
        x = -w / 2 + (i + .5) * w / 7
        cyl(p + V((x, 0, h / 2 - .02)), p + V((x, 0, h / 2 + (.2 if i % 2 else .12))), .028, IRON, .002, 6)


def sun_crest(p, w, h):
    """Half a brass sun rising over the board."""
    import town_crown
    town_crown.sun(p.x, p.y - .06, p.z + h / 2 + .06, .15, .03, True)


def look():
    """What the signs, the banner and their posts are made of."""
    far = 6.6
    wall = {"hold": bracket_hold, "ends": lambda y, z: None, "depth": scenes.post_near, "finial": None}
    posts = {"hold": post_hold, "depth": lambda y: y, "ends": lambda y, z: [post(s * 4.05, y, z + .1) for s in (-1, 1)]}
    return {
        "humans": lambda: dict(wall, board=BOARD, strap=IRON, stud=GOLD, hilt=GOLD, one=BLUE, two=RED, face=RED, fire=FLAME, cloth=RED, pole=WOOD, emblem=tower_emblem, crest=plain),
        "dead": lambda: dict(posts, board=mat("sign stone", (.075, .09, .095), .85, scale=3, var=.45, bump=.8), strap=kit.BONE, stud=kit.BONE, hilt=kit.BONE,
                             one=kit.CLOTH, two=DARK, face=kit.CLOTH, fire=kit.COALS, cloth=mat("banner shroud", (.012, .04, .032), .95, scale=4, var=.5, bump=.4), pole=kit.BEAM, emblem=skull_emblem, crest=skull_crest, finial=skull_finial),
        "beasts": lambda: dict(posts, board=kit.PLANK, strap=kit.ROPE, stud=kit.BONE, hilt=kit.BONE, one=kit.CLOTH, two=kit.HIDE, face=kit.CLOTH, fire=kit.COALS,
                               cloth=mat("banner hide", (.11, .042, .018), .95, scale=3, var=.55, bump=.6), pole=WOOD, emblem=horn_emblem, crest=horn_crest, finial=horn_finial),
        "cult": lambda: dict(posts, board=mat("sign iron", (.11, .045, .032), .6, .6, scale=5, var=.5, bump=.6), strap=IRON, stud=GOLD, hilt=GOLD, one=kit.CLOTH, two=DARK, face=kit.CLOTH,
                             fire=kit.COALS, cloth=kit.CLOTH, pole=IRON, emblem=flame_emblem, crest=spike_crest, finial=spike_finial),
        "crown": lambda: dict(posts, board=kit.PLANK, strap=GOLD, stud=IRON, hilt=GOLD, one=kit.CLOTH, two=mat("ox blood", (.13, .016, .014), .9, scale=2, var=.35, bump=.4), face=kit.CLOTH,
                              fire=kit.COALS, cloth=mat("banner crimson", (.15, .02, .016), .95, scale=3, var=.45, bump=.4), pole=kit.BEAM, emblem=sun_emblem, crest=sun_crest, finial=sun_finial),
    }[WHAT]()


def picture():
    cam = bpy.data.cameras.new("cam")
    cam.lens = 27
    co = bpy.data.objects.new("cam", cam)
    co.location, co.rotation_euler = (0, -8, 2.35), (rad(94.5), 0, 0)
    S.collection.objects.link(co)
    S.camera = co
    S.render.resolution_x, S.render.resolution_y = SIZE
    bpy.context.view_layer.update()
    groups = []
    scenes.build(WHAT, N, groups)
    old = len(MADE)
    title = banner()
    hung = signs()
    groups.append(("signs", MADE[old:]))
    if kit.A.check:
        scenes.check(WHAT, groups)
        return
    moon = bpy.data.lights.new("moon", "SUN")
    (moon.energy, moon.color), moon.angle = N["moon"], .03
    mo = bpy.data.objects.new("moon", moon)
    mo.rotation_euler = (rad(38), rad(-24), 0)
    S.collection.objects.link(mo)
    world(*N["air"])
    S.view_settings.view_transform, S.view_settings.look, S.view_settings.exposure = "AgX", "AgX - Medium High Contrast", -.3
    S.render.resolution_percentage = int(arg("--percent", 100))
    bpy.context.view_layer.update()

    out = os.path.abspath(kit.A.out) if kit.A.out else os.path.join(UI, "menu", WHAT)  # --out: a draft
    os.makedirs(out, exist_ok=True)
    places = {"size": SIZE, "title": title, "signs": {}, "fires": [], "smoke": [], "flame": N["flame"], "light": N["light"], "embers": N["embers"], "ash": N["ash"]}
    hanging = {o.name for objs, _, _ in hung.values() for o in objs}  # the game lays the signs over the flames
    for key in ("fire", "torch", "smoke"):
        for p, m in kit.MARKS[key]:  # the foot of the flame or the smoke and its width
            if not seen(V(p) + V((0, 0, m * .6)), m, hanging):
                continue  # it would be drawn over what stands in front of it
            a, b = pixel(p), pixel(V(p) + V((m, 0, 0)))
            if 0 < a[0] < SIZE[0] and 0 < a[1] < SIZE[1] and world_to_camera_view(S, S.camera, V(p)).z > 0:
                places["smoke" if key == "smoke" else "fires"].append([round(a[0]), round(a[1]), round(b[0] - a[0])])
    dg = bpy.context.evaluated_depsgraph_get()
    for key, (objs, words, pivot) in hung.items():
        pts = [pixel(o.matrix_world @ v.co) for o in objs if o.type != "LIGHT" for v in o.evaluated_get(dg).to_mesh().vertices]
        x0, y0 = max(0, int(min(p[0] for p in pts)) - 6), max(0, int(min(p[1] for p in pts)) - 6)
        x1, y1 = min(SIZE[0], int(max(p[0] for p in pts)) + 6), min(SIZE[1], int(max(p[1] for p in pts)) + 6)
        places["signs"][key] = {"rect": [x0, y0, x1 - x0, y1 - y0], "words": words, "pivot": [round(pivot[0]), round(pivot[1])]}
    with open(os.path.join(out, "places.json"), "w") as f:
        json.dump(places, f, indent="\t")
        f.write("\n")

    S.render.image_settings.file_format, S.render.image_settings.quality = "WEBP", 92
    only = arg("--only", "street," + ",".join(hung)).split(",")
    every = [o for o in bpy.data.objects if o.type != "CAMERA"]
    if "street" in only:
        for objs, _, _ in hung.values():
            for o in objs:
                o.hide_render = True
        render(os.path.join(out, "street.webp"), SAMPLES)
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
        render(os.path.join(out, key + ".webp"), SAMPLES)


if WHAT != "oak":
    N = NIGHTS[WHAT]
    import menu_scenes as scenes  # noqa: E402
if __name__ == "__main__":  # endings.py takes the places, the signs' looks and the camera maths from here
    if WHAT == "oak":
        oak()
    else:
        ST = look()
        picture()
