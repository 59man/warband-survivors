"""Does a built scene make sense as a real place? `blender -b -P tools/blender/town.py -- <kind> --check` runs it.
SCENE lines, one for each fault, and a last line `SCENE <name> faults=N`:
    inside   parts of two different buildings run into each other
    floats   parts that touch nothing and do not stand on the ground
    blocked  something stands in front of a door
    no road  a door further than ROAD_NEAR metres from any road or square, and not in a yard that a road reaches
    ends     a road that ends in the open: not at a road, a square, a yard, a building, nor outside the picture
What it cannot judge (roofs of one building, proportions, sense) is for the eye: .claude/skills/blender-asset-check."""
import bpy
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

ROAD_NEAR = 6.0
GAP = .03


class Part:
    def __init__(self, o, deps):
        e = o.evaluated_get(deps)
        me = e.to_mesh()
        self.co = [o.matrix_world @ v.co for v in me.vertices]
        self.tree = BVHTree.FromPolygons(self.co, [tuple(p.vertices) for p in me.polygons])
        e.to_mesh_clear()
        self.lo = V([min(c[i] for c in self.co) for i in range(3)])
        self.hi = V([max(c[i] for c in self.co) for i in range(3)])

    def near(self, b, gap=0.0):
        return all(self.lo[i] - gap <= b.hi[i] and b.lo[i] - gap <= self.hi[i] for i in range(3))

    def within(self, p):
        """An odd number of walls above the point: it is inside."""
        n, p = 0, p.copy()
        while n < 40:
            hit = self.tree.ray_cast(p, V((0, 0, 1)))[0]
            if hit is None:
                break
            n, p = n + 1, hit + V((0, 0, 1e-4))
        return n % 2 == 1

    def touches(self, b, gap):
        if not self.near(b, gap):
            return False
        return bool(self.tree.overlap(b.tree)) or any(q.tree.find_nearest(c, gap)[0] is not None for a, q in ((self, b), (b, self)) for c in a.co) \
            or b.within(self.co[0]) or self.within(b.co[0])


def to_line(p, line):
    best = 1e9
    for a, b in zip(line, line[1:]):
        d = b - a
        t = max(0, min(1, (p - a).dot(d) / max(d.length_squared, 1e-9)))
        best = min(best, (a + d * t - p).length)
    return best


def check(name, groups, doors, roads, squares, yards, land, seen, joined=()):
    """groups: (name, objects); doors: (foot, a point 1 m in front, width); roads: (points, width); squares: (centre, half width, half depth);
    yards: four corners each, counter-clockwise; seen(p): is the place in the picture; joined: pairs of names that are built into each other on purpose."""
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    parts = [(n, [Part(o, deps) for o in objs if o.type in ("MESH", "CURVE")]) for n, objs in groups]
    out = []
    at = lambda p: "(%.0f, %.0f)" % (p.x, p.y)

    for i, (n, ps) in enumerate(parts):
        for m, qs in parts[i + 1:]:
            if {n.split(" ")[0], m.split(" ")[0]} in [set(j) for j in joined]:
                continue
            hits = [p for p in ps for q in qs if p.near(q) and p.tree.overlap(q.tree)]
            if hits:
                out.append("inside   %s and %s, %d parts at %s" % (n, m, len(hits), at((hits[0].lo + hits[0].hi) / 2)))

    for n, ps in parts:
        todo = [p for p in ps if p.lo.z > land((p.lo.x + p.hi.x) / 2, (p.lo.y + p.hi.y) / 2) + .3]
        held = [p for p in ps if p not in todo]
        while held and todo:
            new = [p for p in todo if any(p.touches(q, GAP) for q in held)]
            todo, held = [p for p in todo if p not in new], new
        alike = {}
        for p in todo:
            alike.setdefault((round((p.hi - p.lo).length), round(p.lo.z / 2)), []).append(p)
        for ps in alike.values():
            out.append("floats   %s, %d of about %.1f m, one at %s, height %.1f" % (n, len(ps), (ps[0].hi - ps[0].lo).length, at(ps[0].lo), ps[0].lo.z))

    every = [p for _, ps in parts for p in ps]
    near_paving = lambda p: min([to_line(p, l) - w / 2 for l, w in roads] + [max(abs(p.x - c[0]) - a, abs(p.y - c[1]) - b, 0) for c, a, b in squares])
    def off(p, yard):
        """How far p lies outside the yard, 0 inside."""
        p, c = V((p.x, p.y)), [V((q.x, q.y)) for q in yard]
        inside = all((b - a).x * (p - a).y - (b - a).y * (p - a).x >= 0 for a, b in zip(c, c[1:] + c[:1]))
        return 0 if inside else to_line(p, c + c[:1])
    reached = [y for y in yards if any(off(p, y) < w / 2 + 2 for l, w in roads for p in l)]
    for foot, front, w in doors:
        f = (front - foot).to_2d().normalized()
        side, f = V((-f.y, f.x, 0)) * w * .4, V((*f, 0))
        lo, hi = foot + f * .5 + V((0, 0, .5)), foot + f * 1.9 + V((0, 0, 1.7))
        c = [p for z in (lo.z, hi.z) for p in (V((*(lo - side).xy, z)), V((*(lo + side).xy, z)), V((*(hi + side).xy, z)), V((*(hi - side).xy, z)))]
        way = BVHTree.FromPolygons(c, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
        n = sum(1 for p in every if p.tree.overlap(way))
        if n:
            out.append("blocked  door at %s, %d parts in front" % (at(foot), n))
        d = near_paving(front.to_2d())
        if d > ROAD_NEAR and not any(off(front, y) == 0 for y in reached):
            out.append("no road  door at %s, %.0f m from the nearest road" % (at(foot), d))

    for k, (l, w) in enumerate(roads):
        others = [r for i, r in enumerate(roads) if i != k]
        for e in (l[0], l[-1]):
            if not seen(e) or any(off(e, y) < 2 for y in yards) or any(to_line(e, m) < v / 2 + 2 for m, v in others) or any(abs(e.x - c[0]) < a + 2 and abs(e.y - c[1]) < b + 2 for c, a, b in squares) \
                    or any(p.lo.x - 3 < e.x < p.hi.x + 3 and p.lo.y - 3 < e.y < p.hi.y + 3 and p.hi.z - p.lo.z > 2 for p in every):
                continue
            out.append("ends     road at %s" % at(e))
    for t in out:
        print("SCENE", name, t)
    print("SCENE", name, "faults=%d" % len(out), flush=True)
