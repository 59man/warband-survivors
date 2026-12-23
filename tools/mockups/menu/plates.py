# Throwaway mockup: the chained panel and button plates, seen straight on. blender -b -P plates.py -- <out.png> <panel|sheet> <samples>
import sys
out,what,smp=sys.argv[sys.argv.index('--')+1:]
src=open('scene.py').read(); a=src.index('# camera'); b=src.index('# ground, gate'); c1=src.index('def chain('); c2=src.index('def board('); 
sys.argv=['x','--',out,'0','100',smp]; exec(src[:a]); exec(src[c1:c2])
S.render.film_transparent=True; FOGOFF=[x.node_tree.nodes for x in bpy.data.materials]
for n in FOGOFF:
    for x in n:
        if x.type=='MIX_SHADER': [x.id_data.links.remove(k) for k in list(x.inputs[0].links)]; x.inputs[0].default_value=0
def tint(name,col,e,s=0): 
    m=mat(name,col,.45,scale=5 if name[0]=='o' else 9,stretch=(.8,9,9) if name[0]=='o' else (1,1,1),var=.55 if name[0]=='o' else .4,bump=.6 if name[0]=='o' else .25); p=[x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED'][0]; p.inputs['Emission Color'].default_value=(*col,1); p.inputs['Emission Strength'].default_value=e; p.inputs['Coat Weight'].default_value=.6; p.inputs['Coat Roughness'].default_value=.2
    [m.node_tree.links.remove(k) for k in list([x for x in m.node_tree.nodes if x.type=='MIX_SHADER'][0].inputs[0].links)]; [x for x in m.node_tree.nodes if x.type=='MIX_SHADER'][0].inputs[0].default_value=0; return m
ENAM=tint('e',(.13,.009,.008),.12); ENAMH=tint('eh',(.36,.035,.008),.55); ENAMP=tint('ep',(.05,.004,.004),.05); ENAMD=tint('ed',(.03,.028,.026),.0)
OAK=tint('o',(.14,.075,.036),.05); OAKH=tint('oh',(.27,.14,.055),.1); OAKP=tint('op',(.07,.036,.018),0); OAKD=tint('od',(.07,.062,.055),0)
SLAB=tint('s',(.13,.125,.12),.0); SLABH=tint('sh',(.25,.22,.18),.15); SLABP=tint('sp',(.06,.058,.056),0); SLABD=tint('sd',(.05,.049,.047),0)
def lett(name,col,e): return mat(name,col,emit=e)
LN=lett('ln',(1,.68,.26),1.0); LH=lett('lh',(1,.86,.5),1.9); LP=lett('lp',(.8,.45,.12),.8); LD=lett('ld',(.3,.28,.25),.55)
def oct(w,h,c): return [(-w/2+c,h/2),(w/2-c,h/2),(w/2,h/2-c),(w/2,-h/2+c),(w/2-c,-h/2),(-w/2+c,-h/2),(-w/2,-h/2+c),(-w/2,h/2-c)]
def rim(pts,p,r,m):
    cu=bpy.data.curves.new('r','CURVE'); cu.dimensions='3D'; cu.bevel_depth=r; cu.bevel_resolution=1; sp=cu.splines.new('POLY'); sp.points.add(len(pts)-1)
    for i,(x,z) in enumerate(pts): sp.points[i].co=(p.x+x,p.y,p.z+z,1)
    sp.use_cyclic_u=True; o=bpy.data.objects.new('r',cu); return link(o,m)
def rivet(p,r=.035,m=None): cyl(p,p+V((0,-.045,0)),r,m or STEEL,r*.45,10)
def b_iron(p,w,h,t,st='n',ts=.3,clasp=True):
    p=V(p); en={'n':ENAM,'h':ENAMH,'p':ENAMP,'d':ENAMD}[st]
    plate(oct(w,h,.13),p,.12,IRON,bev=.03); rim(oct(w-.16,h-.16,.1),p+V((0,-.09,0)),.035,GOLD if st=='h' else IRON)
    plate(oct(w-.24,h-.24,.07),p+V((0,-.07 if st!='p' else -.03,0)),.05,en,bev=.012)
    for a in(-1,1):
        for q in(-1,1): rivet(p+V((a*(w/2-.085),-.09,q*(h/2-.085))),.03)
    if clasp:
        for a in(-1,1): plate([(0,.2),(.12,.1),(.34,0),(.12,-.1),(0,-.2),(-.06,0)] if a>0 else [(0,.2),(.06,0),(0,-.2),(-.12,-.1),(-.34,0),(-.12,.1)],p+V((a*w/2,-.04,0)),.09,IRON if st!='h' else GOLD,bev=.02); rivet(p+V((a*(w/2+.05),-.1,0)),.045,GOLD)
    text(t,p+V((0,-.13,-.01)),ts,{'n':LN,'h':LH,'p':LP,'d':LD}[st])
def b_oak(p,w,h,t,st='n',ts=.3):
    p=V(p); k={'n':OAK,'h':OAKH,'p':OAKP,'d':OAKD}[st]; n=22; pts=[(-w/2+w*i/n,h/2+R.uniform(-.018,.018)) for i in range(n+1)]+[(w/2+.05,h*.15),(w/2-.02,-h*.1)]+[(w/2-w*i/n,-h/2+R.uniform(-.018,.018)) for i in range(n+1)]+[(-w/2-.05,-h*.1),(-w/2+.02,h*.15)]
    plate(pts,p,.12,k,bev=.03)
    for a in(-1,1):
        box(p+V((a*(w/2-.3),-.09,0)),(.15,.05,h*1.08),IRON if st!='h' else GOLD); [rivet(p+V((a*(w/2-.3),-.11,q*h*.36)),.035,GOLD) for q in(-1,1)]
    text(t,p+V((0,-.1,-.01)),ts,{'n':LN,'h':LH,'p':LP,'d':LD}[st])
def b_stone(p,w,h,t,st='n',ts=.3):
    p=V(p); k={'n':SLAB,'h':SLABH,'p':SLABP,'d':SLABD}[st]; n=26; e=lambda: R.uniform(-.022,.012)
    pts=[(-w/2+w*i/n,h/2+e()) for i in range(n+1)]+[(w/2+e(),h/2-h*i/5) for i in range(1,5)]+[(w/2-w*i/n,-h/2+e()) for i in range(n+1)]+[(-w/2+e(),-h/2+h*i/5) for i in range(1,5)]
    plate(pts,p,.14,k,bev=.035); rim(oct(w-.26,h-.24,.1),p+V((0,-.1,0)),.018,GOLD if st!='d' else IRON)
    for a in(-1,1): plate([(0,.1),(.1,0),(0,-.1),(-.1,0)],p+V((a*(w/2-.13),-.1,0)),.05,GOLD if st!='d' else IRON,bev=.01)
    text(t,p+V((0,-.12,-.01)),ts,{'n':LN,'h':LH,'p':LP,'d':LD}[st])
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; co=bpy.data.objects.new('c',cam); co.location=(0,-20,0); co.rotation_euler=(rad(90),0,0); S.collection.objects.link(co); S.camera=co
def area(loc,e,col,size,rot):
    d=bpy.data.lights.new('a','AREA'); d.energy=e; d.color=col; d.size=size; o=bpy.data.objects.new('a',d); o.location=loc; o.rotation_euler=rot; S.collection.objects.link(o)
area((-5,-7,7),900,(1,.8,.6),4,(rad(45),0,rad(-35))); area((6,-7,2),130,(.7,.8,1),5,(rad(75),0,rad(40)))
W=bpy.data.worlds.new('w'); S.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.2,.19,.18,1); W.node_tree.nodes['Background'].inputs[1].default_value=.8
if what=='panel':
    cam.ortho_scale=8.6; S.render.resolution_x=640; S.render.resolution_y=1080; w,h=4.3,6.1
    plate(oct(w,h,.22),V((0,.12,-.75)),.1,DARK,bev=.02)
    for f,m,rr in((oct(w,h,.22),IRON,.13),): rim(f,V((0,0,-.75)),rr,m)
    for i in range(-3,4): [rivet(V((i*.62,-.11,-.75+q*h/2)),.05) for q in(-1,1)]
    for i in range(-4,5): [rivet(V((q*w/2,-.11,-.75+i*.62)),.05) for q in(-1,1)]
    for q in(-1,1): box((q*1.2,-.05,-.75+h/2+.08),(.7,.24,.3),IRON); ring((q*1.2,-.05,-.75+h/2+.42),.2,.055,IRON); chain((q*1.2,-.05,-.75+h/2+.55),(q*1.2,-.05,4.6),.13); [rivet(V((q*1.2+z*.24,-.18,-.75+h/2+.08)),.05,GOLD) for z in(-1,1)]
    for i,(t,st) in enumerate((('New campaign','h'),('Continue','n'),('Load','n'),('Quick battle','n'),('Options','n'),('Quit','n'))): b_iron((0,-.1,1.72-i*.98),3.1,.76,t,st,.36)
elif what=='small':
    cam.ortho_scale=16.4; S.render.resolution_x=1640; S.render.resolution_y=300
    for i,fn in enumerate((b_iron,b_oak,b_stone)):
        for j,(t,st) in enumerate((('Back','n'),('Fight','h'))): fn((-6.55+i*5.3+j*2.35,0,0),1.7,.62,t,st,.3,*([True] if fn is b_iron else []))
else:
    cam.ortho_scale=16.4; S.render.resolution_x=1640; S.render.resolution_y=640
    for r,(fn) in enumerate((b_iron,b_oak,b_stone)):
        for i,(t,st) in enumerate((('New campaign','n'),('Pointed at','h'),('Pressed','p'),('Not now','d'))): fn((-6+i*3.98,0,2.05-r*1.95),3.05,.8,t,st,.36)
S.render.engine='CYCLES'; S.cycles.samples=int(smp); S.cycles.use_denoising=True; S.view_settings.view_transform='Standard'; S.view_settings.exposure=-.15
S.render.image_settings.color_mode='RGBA'; S.render.filepath=out; bpy.ops.render.render(write_still=True)
