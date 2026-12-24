"""Finds loose parts in the models: parts that touch nothing else of the model and do not stand on its ground (a head
without a neck, a roof over its posts). Run after changing units.py or city.py:
  blender -b -P tools/blender/check_parts.py -- assets/models/archer.glb assets/models/city/keep.glb
One PART line per model: the gap in metres of each loose group, and how many parts are wholly inside another. A gap under
0.05 m is not seen at play distance."""
import bpy, bmesh, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
def loose_parts(bm):
    """(number of parts, a text for each loose group, how many parts are wholly inside another). Doubles already merged."""
    seen=set(); parts=[]
    for f in bm.faces:
        if f in seen: continue
        st=[f]; seen.add(f); comp=[]
        while st:
            g=st.pop(); comp.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen: seen.add(h); st.append(h)
        parts.append(comp)
    P=[]
    for c in parts:
        vs={v for f in c for v in f.verts}; idx={v:i for i,v in enumerate(vs)}
        co=[v.co.copy() for v in vs]; fs=[[idx[v] for v in f.verts] for f in c]
        lo=Vector(map(min,zip(*co))); hi=Vector(map(max,zip(*co)))
        P.append((co,fs,BVHTree.FromPolygons(co,fs),lo,hi,(hi-lo).length))
    n=len(P); par=list(range(n))
    def find(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    def inside(p,t):
        k=0; o=p.copy(); d=Vector((.123,.456,.881)).normalized()
        for _ in range(60):
            hit=t.ray_cast(o,d)
            if hit[0] is None: break
            k+=1; o=hit[0]+d*1e-4
        return k%2==1
    gap=.015; best=[9.]*n; buried=[]
    for a in range(n):
        for b in range(n):
            if a==b: continue
            if any(P[a][3][i]-gap>P[b][4][i] or P[b][3][i]-gap>P[a][4][i] for i in range(3)): continue
            if find(a)!=find(b):
                if P[a][2].overlap(P[b][2]) or min((P[b][2].find_nearest(v)[3] or 9) for v in P[a][0])<gap or inside(P[a][0][0],P[b][2]): par[find(a)]=find(b)
            if P[a][5]<P[b][5] and not P[a][2].overlap(P[b][2]) and all(inside(v,P[b][2]) for v in P[a][0][:8]): buried.append(a)
    groups={}
    for a in range(n): groups.setdefault(find(a),[]).append(a)
    main=max(groups.values(),key=lambda g:sum(P[a][5] for a in g))
    out=[]
    for g in groups.values():
        if g is main: continue
        co=[v for a in g for v in P[a][0]]; c=sum(co,Vector())/len(co)
        if min(v.z for v in co) < max(0., min(v.z for p in P for v in p[0])) + .06: continue  # it stands on the ground (z 0; a building's footing goes below)
        d=min((P[b][2].find_nearest(v)[3] or 9) for b in main for v in co[:12])
        out.append("%d part(s) size %.2f at (%.2f %.2f %.2f) gap %.3f"%(len(g),max(P[a][5] for a in g),*c,d))
    return n, out, len(set(buried))


def main():
    for path in sys.argv[sys.argv.index("--")+1:]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=path)
        bm=bmesh.new()
        for o in bpy.data.objects:
            if o.type=="MESH":
                me=o.data.copy(); me.transform(o.matrix_world); bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5)
        n, out, buried = loose_parts(bm)
        name=path.split("models/")[1].replace("_ss.glb","").replace(".glb","")
        print("PART %-22s parts=%d floating=%d buried=%d %s"%(name,n,len(out),buried," | ".join(out[:5])))


if __name__ == "__main__":
    main()
