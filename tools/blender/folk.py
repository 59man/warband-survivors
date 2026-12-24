"""The people and animals that walk through the painted towns: eight drawings of one walk, side by side, looking right.

blender -b -P tools/blender/folk.py -- [--only guard,dog] [--samples 24]
    assets/ui/town/folk/<name>.webp   8 x 128 px wide, 128 px high; 2.4 m is the whole cell, the feet at 94 % of it
"""
import argparse
import os
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("--only", default="")
ap.add_argument("--samples", type=int, default=24)
A = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
S = paint.start()
from paint import *  # noqa: E402,F403

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "ui", "town", "folk")
C = {k: mat(k, c, .9, scale=9, var=.35, bump=.3) for k, c in {
    "brown": (.16, .09, .045), "green": (.07, .10, .045), "ochre": (.30, .20, .08), "blue": (.045, .08, .20), "grey": (.16, .155, .15), "rust": (.24, .08, .035),
    "black": (.035, .033, .036), "bone": (.50, .45, .34), "skin": (.42, .25, .17), "fur": (.15, .095, .055), "wool": (.46, .42, .35), "hog": (.13, .09, .07), "red": (.26, .03, .02), "ash": (.25, .24, .23), "sack": (.17, .12, .06), "wicker": (.20, .12, .045)}.items()}
TORCH = mat("torch flame", (1, .22, .01), var=.3, emit=1.6)  # FLAME of paint.py is lamp glass: here it read as a white ball
STEPS = 8


def limb(a, b, r, m, r2=None):
    cyl(a, b, r, m, r2, 10)
    ball(b, r2 or r, m, 10, 6)


def skirt_cone(hip, k, length, legs, coat, w):
    """A long coat as rings that stretch fore and aft to where the legs are: the thighs cut through a round cone."""
    top, hem = hip.z + .1 * k, hip.z - length * k
    rings = []
    for f in (0, .34, .67, 1):
        z = top + (hem - top) * f
        xs = []
        for h, knee, foot in legs:  # the x of each leg at this height
            a, b = (h, knee) if z > knee.z else (knee, foot)
            xs.append(a.x + (b.x - a.x) * min(1, max(0, (a.z - z) / (a.z - b.z))))
        lo, hi = min(xs), max(xs)
        base = (.15 + .10 * f) * k
        x0, x1 = min(hip.x - base, lo - .1 * k), max(hip.x + base, hi + .1 * k)
        if f == 1:
            x0, x1 = x0 + .02 * sin(w), x1 + .02 * sin(w)
        sq = lambda v: abs(v) ** .65 * (1 if v > 0 else -1)
        rings.append([((x0 + x1) / 2 + (x1 - x0) / 2 * sq(cos(2 * pi * i / 14)), base * sq(sin(2 * pi * i / 14)), z) for i in range(14)])
    faces = [(j * 14 + i, (j + 1) * 14 + i, (j + 1) * 14 + (i + 1) % 14, j * 14 + (i + 1) % 14) for j in range(len(rings) - 1) for i in range(14)]
    mesh([v for ring_ in rings for v in ring_], faces, C[coat])


def man(t, coat="brown", legs="black", skirt=0.0, hood=None, skin="skin", hold=None, k=1.0, lean=0.0, thin=1.0, horns=False):
    """A walker at `t` (0..1) of his two steps, looking to +x."""
    w = 2 * pi * t
    hip = V((0, 0, .92 * k + .025 * cos(2 * w)))
    neck = hip + V((sin(lean) * .6, 0, .56 * cos(lean))) * k
    walked = []
    for s in (-1, 1):
        q = w + (pi if s > 0 else 0)
        swing, bend = .46 * sin(q), .75 * max(0, cos(q)) ** 1.5
        h = hip + V((0, s * (.07 if skirt > .4 else .1), 0)) * k
        girth = .8 if skirt > .4 else 1.0
        knee = h + V((sin(swing), 0, -cos(swing))) * .45 * k
        foot = knee + V((sin(swing - bend), 0, -cos(swing - bend))) * .45 * k
        walked.append((h, knee, foot))
        limb(h, knee, .085 * girth * thin * k, C[legs], .065 * girth * thin * k)
        limb(knee, foot, .062 * girth * thin * k, C[legs], .045 * thin * k)
        box(foot + V((.05, 0, 0)) * k, (.24 * k, .1 * k, .09 * k), C[legs if legs == "bone" else "black"], (0, 0, 0), .02)  # bare bones wear no shoes
        if s > 0 and hold == "spear":
            hand = neck + V((.26, .2, -.32)) * k
            limb(neck + V((0, .2, -.06)) * k, hand, .055 * k, C[coat], .045 * k)
            cyl((hand.x, hand.y, .1), (hand.x + .05, hand.y, 2.05), .02, WOOD, n=6)
            cyl((hand.x + .05, hand.y, 2.05), (hand.x + .055, hand.y, 2.3), .045, STEEL, .004, 6)
        elif s < 0 and hold == "sack":
            elbow, hand = neck + V((.2, -.24, -.2)) * k, neck + V((.06, -.21, .08)) * k
            limb(neck + V((0, -.2, -.06)) * k, elbow, .058 * k, C[coat], .05 * k)
            limb(elbow, hand, .048 * k, C[coat], .042 * k)
            ball(hand, .05 * k, C[skin], 8, 6)
            ball(neck + V((-.2, -.08, -.02)) * k, .2 * k, C["sack"], 10, 8)
            limb(neck + V((-.14, -.14, .09)) * k, hand, .06 * k, C["sack"], .03 * k)  # its gathered neck, in the hand
        elif s > 0 and hold in ("basket", "torch"):
            hand = neck + V((.26, .14, -.36)) * k
            limb(neck + V((0, .2, -.06)) * k, hand, .055 * k, C[coat], .045 * k)
            if hold == "basket":
                cyl(hand + V((.04, 0, -.14)), hand + V((.04, 0, .03)), .13, C["wicker"], .19, 12)
            else:
                cyl(hand, hand + V((.05, 0, .5)), .025, WOOD, n=6)
                cyl(hand + V((.05, 0, .48)), hand + V((.02, 0, .74)), .07, TORCH, .004, 8)
        else:
            a = .5 * sin(q + pi)
            sh = neck + V((0, s * .2, -.06)) * k
            el = sh + V((sin(a), 0, -cos(a))) * .28 * k
            hand = el + V((sin(a + .5), 0, -cos(a + .5))) * .25 * k
            limb(sh, el, .058 * thin * k, C[coat], .05 * thin * k)
            limb(el, hand, .045 * thin * k, C[skin if thin < 1 else coat], .04 * thin * k)
    cyl(hip + V((0, 0, -.1)) * k, neck, .155 * thin * k, C[coat], .19 * thin * k, 12)
    if skirt:
        skirt_cone(hip, k, skirt, walked, coat, w)
    cyl(hip + V((0, 0, .02)) * k, hip + V((0, 0, .08)) * k, (.19 if skirt else .172) * thin * k, C["black"], n=14)  # the belt lies on the coat
    head = neck + V((.05 + sin(lean) * .1, 0, .17)) * k
    limb(neck + V((0, 0, -.03)) * k, head, .05 * k * thin, C[skin])  # the neck: the head floated over the shoulders
    ball(head, .115 * k, C[skin], 12, 8)
    if hood:
        ball(head + V((-.025, 0, .02)) * k, .14 * k, C[hood], 12, 8)
        cyl(neck + V((0, 0, -.12)) * k, neck + V((0, 0, .1)) * k, .24 * k, C[hood], .12 * k, 12)
        ball(head + V((.06, 0, -.005)) * k, .095 * k, C[skin], 10, 8)
    if horns:
        for s in (-1, 1):
            cyl(head + V((0, s * .08, .07)), head + V((-.14, s * .2, .24)), .035, C["bone"], .006, 7)
        limb(head, head + V((.15, 0, -.05)), .07, C[skin], .05)


def beast(t, l=.6, h=.5, r=.14, coat="fur", head=.1, neck=.18, tail=.3, snout=.13, woolly=False, tusk=False):
    """A four-legged animal, trotting to +x."""
    w = 2 * pi * t
    z = h + .015 * cos(2 * w)
    for x in (-l / 2, l / 2):
        for s in (-1, 1):
            a = .5 * sin(w + (0 if (x > 0) == (s > 0) else pi))
            top = V((x, s * r * .55, z - r * .3))
            knee = top + V((sin(a), 0, -cos(a))) * (top.z * .5)
            foot = V((knee.x + sin(a * .6) * .5 * knee.z, knee.y, max(.02, .06 * max(0, cos(w + (0 if (x > 0) == (s > 0) else pi))))))
            limb(top, knee, r * .36, C["black" if woolly else coat], r * .24)
            limb(knee, foot, r * .22, C["black" if woolly else coat], r * .17)
    n = 5
    for i in range(n):
        ball((-l / 2 + l * i / (n - 1), 0, z + (.02 * sin(i * 2) if woolly else 0)), r * (1.15 if woolly else (1, .95, .9, 1, 1.08)[i]), C[coat], 12, 8)
    cyl((-l / 2, 0, z), (l / 2, 0, z), r * .95, C[coat], r, 12)
    hd = V((l / 2 + neck * .8, 0, z + neck))
    limb((l / 2, 0, z + r * .2), hd, r * .7, C["black" if woolly else coat], head * .85)
    ball(hd, head, C["black" if woolly else coat], 12, 8)
    limb(hd, hd + V((head + snout, 0, -.05)), head * .6, C["black" if woolly else coat], head * .42)
    for s in (-1, 1):
        cyl(hd + V((-.02, s * head * .6, head * .5)), hd + V((-.05, s * head * .9, head * 1.35)), head * .3, C["black" if woolly else coat], .01, 6)
        if tusk:
            cyl(hd + V((head + snout * .7, s * .05, -.06)), hd + V((head + snout * .9, s * .08, .06)), .018, C["bone"], .003, 5)
    if tail:
        limb((-l / 2 - r * .6, 0, z + r * .3), (-l / 2 - r * .6 - tail * .7, .04 * sin(2 * w), z + r * .3 + tail * (.5 if not tusk else -.2)), .03, C[coat], .015)


FOLK = {
    "townsman": lambda t: man(t, "ochre", "brown", .22, "brown", hold="sack"),
    "townswoman": lambda t: man(t, "green", "brown", .78, "wool", hold="basket", k=.94),
    "guard": lambda t: man(t, "blue", "grey", .24, "grey", hold="spear", k=1.04),
    "dog": lambda t: beast(t),
    "sheep": lambda t: beast(t, .62, .52, .2, "wool", .1, .12, .06, .1, woolly=True),
    "bones": lambda t: man(t, "bone", "bone", skin="bone", thin=.55, lean=.12, hold="spear"),
    "shroud": lambda t: man(t, "ash", "black", .82, "black", "bone", lean=.2),
    "gravedigger": lambda t: man(t, "black", "black", .3, "black", "bone", hold="sack", lean=.3),
    "rat": lambda t: beast(t, .34, .16, .09, "grey", .06, .04, .4, .07),
    "penitent": lambda t: man(t, "ash", "black", .8, "ash", lean=.28, hold="torch"),
    "zealot": lambda t: man(t, "red", "black", .5, "red", hold="spear"),
    "pilgrim": lambda t: man(t, "rust", "brown", .7, "black", hold="sack", lean=.2, k=.96),
    "goatman": lambda t: man(t, "fur", "fur", .2, skin="fur", horns=True, hold="spear", k=1.05, lean=.12),
    "goatling": lambda t: man(t, "hog", "fur", .15, skin="hog", horns=True, hold="sack", k=.82, lean=.2),
    "boar": lambda t: beast(t, .8, .52, .26, "hog", .17, .06, .16, .2, tusk=True),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    cam = bpy.data.cameras.new("cam")
    cam.type, cam.ortho_scale = "ORTHO", 2.4 * STEPS
    co = bpy.data.objects.new("cam", cam)
    a = rad(20)  # the towns are seen from above
    co.rotation_euler = (pi / 2 - a, 0, 0)
    up = V((0, sin(a), cos(a)))
    co.location = V((2.4 * STEPS / 2, 0, 0)) + up * 2.4 * .44 - V((0, cos(a), -sin(a))) * 30
    S.collection.objects.link(co)
    S.camera = co
    S.render.resolution_x, S.render.resolution_y = 128 * STEPS, 128
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy, sun.color, sun.angle = 6, (1, .86, .68), .06
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (rad(48), 0, rad(-42))
    S.collection.objects.link(so)
    world((.50, .57, .68), .62)
    S.view_settings.view_transform, S.view_settings.look, S.view_settings.exposure = "AgX", "AgX - Medium High Contrast", .25
    S.render.film_transparent = True
    S.render.image_settings.file_format, S.render.image_settings.quality = "WEBP", 92
    for name, fn in FOLK.items():
        if A.only and name not in A.only.split(","):
            continue
        for i in range(STEPS):
            old = len(MADE)
            fn(i / STEPS)
            for o in MADE[old:]:
                o.location.x += 2.4 * (i + .5)
        render(os.path.join(OUT, name + ".webp"), A.samples)
        for o in MADE:
            bpy.data.objects.remove(o)
        MADE.clear()
        print("FOLK", name)


main()
