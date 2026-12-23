# Throwaway mockup: a street of a besieged town at night. blender -b -P scene.py -- <out.png> <signs 0|1> <percent> <samples>
import bpy, sys, random
from math import radians as rad, sin, cos, pi, tan
from mathutils import Vector as V, Euler, Matrix
out, signs, pct, samples = sys.argv[sys.argv.index('--')+1:]; signs=int(signs)
FONT='/home/_59man/Desktop/SCRIPTS_coding/game_create/assets/fonts/IMFeENsc28P.ttf'
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene; R=random.Random(4)
FOG=(.035,.026,.032)
def mat(name,col,rough=.8,metal=0,scale=6,stretch=(1,1,1),var=.45,bump=.3,emit=None,brick=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree.nodes; l=m.node_tree.links; n.clear()
    o=n.new('ShaderNodeOutputMaterial'); cam=n.new('ShaderNodeCameraData'); mr=n.new('ShaderNodeMapRange'); mr.inputs[1].default_value=9; mr.inputs[2].default_value=62; mr.inputs[4].default_value=.8
    l.new(cam.outputs['View Distance'],mr.inputs[0]); fog=n.new('ShaderNodeEmission'); fog.inputs[0].default_value=(*FOG,1); mx=n.new('ShaderNodeMixShader')
    l.new(mr.outputs[0],mx.inputs[0]); l.new(fog.outputs[0],mx.inputs[2]); l.new(mx.outputs[0],o.inputs[0])
    if emit:
        e=n.new('ShaderNodeEmission'); e.inputs[0].default_value=(*col,1); e.inputs[1].default_value=emit; l.new(e.outputs[0],mx.inputs[1]); return m
    b=n.new('ShaderNodeBsdfPrincipled'); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal; l.new(b.outputs[0],mx.inputs[1])
    tc=n.new('ShaderNodeTexCoord'); mp=n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=stretch; l.new(tc.outputs['Object'],mp.inputs[0])
    nz=n.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=scale; nz.inputs['Detail'].default_value=9; nz.inputs['Roughness'].default_value=.65; l.new(mp.outputs[0],nz.inputs['Vector'])
    cr=n.new('ShaderNodeValToRGB'); c=V(col); cr.color_ramp.elements[0].position=.32; cr.color_ramp.elements[1].position=.7
    cr.color_ramp.elements[0].color=(*(c*(1-var)),1); cr.color_ramp.elements[1].color=(*(c*(1+var)),1); l.new(nz.outputs[0],cr.inputs[0])
    h=nz.outputs[0]; colr=cr.outputs[0]
    if brick:
        vo=n.new('ShaderNodeTexVoronoi'); vo.feature='DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value=brick; l.new(mp.outputs[0],vo.inputs['Vector'])
        st=n.new('ShaderNodeMapRange'); st.inputs[2].default_value=.09; l.new(vo.outputs[0],st.inputs[0])
        mu=n.new('ShaderNodeMix'); mu.data_type='RGBA'; mu.blend_type='MULTIPLY'; mu.inputs[0].default_value=.85; l.new(cr.outputs[0],mu.inputs[6]); l.new(st.outputs[0],mu.inputs[7]); colr=mu.outputs[2]
        ad=n.new('ShaderNodeMath'); ad.operation='MULTIPLY_ADD'; ad.inputs[1].default_value=1.6; l.new(st.outputs[0],ad.inputs[0]); l.new(nz.outputs[0],ad.inputs[2]); h=ad.outputs[0]
    l.new(colr,b.inputs['Base Color']); bp=n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=.05; l.new(h,bp.inputs['Height']); l.new(bp.outputs[0],b.inputs['Normal'])
    return m
WOOD=mat('wood',(.085,.05,.03),.75,scale=5,stretch=(9,9,1.2),bump=.6); BOARD=mat('board',(.13,.075,.04),.65,scale=4,stretch=(1.2,9,9),bump=.6)
PLAS=mat('plaster',(.26,.22,.17),.95,scale=3,var=.5,bump=.5); STONE=mat('stone',(.16,.15,.145),.9,scale=7,bump=.8,brick=1.5); COB=mat('cobble',(.12,.11,.105),.42,scale=8,bump=1.0,brick=3.2)
IRON=mat('iron',(.06,.06,.065),.42,1,scale=14,bump=.35); STEEL=mat('steel',(.5,.52,.55),.28,1,scale=10,var=.25,bump=.12); GOLD=mat('gold',(.75,.46,.13),.3,1,scale=12,var=.3,bump=.15)
RED=mat('red',(.20,.018,.014),.85,scale=5,var=.5,bump=.35); BLUE=mat('blue',(.03,.055,.15),.6,scale=6,var=.4,bump=.2); BONE=mat('paper',(.62,.5,.33),.9,scale=5,var=.25,bump=.2); LEATH=mat('leather',(.12,.05,.025),.6,scale=16,bump=.4)
ROOF=mat('roof',(.07,.065,.07),.8,scale=6,bump=.9,brick=4); GLOW=mat('glow',(1,.47,.13),emit=3.2); FLAME=mat('flame',(1,.45,.1),emit=26); DARK=mat('dark',(.01,.01,.013),.3)
INKG=mat('letters',(1,.72,.3),emit=1.15); SKY=mat('fire sky',(1,.25,.05),emit=1.2)
def link(o,m): o.data.materials.append(m); S.collection.objects.link(o); return o
def box(c,s,m,rot=(0,0,0),bev=.012):
    me=bpy.data.meshes.new('b'); x,y,z=(k/2 for k in s); vs=[(a*x,b*y,d*z) for a in(-1,1) for b in(-1,1) for d in(-1,1)]
    me.from_pydata(vs,[],[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]); o=bpy.data.objects.new('b',me); o.location=c; o.rotation_euler=rot
    if bev: b=o.modifiers.new('v','BEVEL'); b.width=min(bev,min(s)*.3); b.segments=2
    return link(o,m)
def cyl(a,b,r,m,r2=None,n=14):
    a,b=V(a),V(b); d=b-a; bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=r,radius2=r if r2 is None else r2,depth=d.length,location=(a+b)/2); o=bpy.context.object
    o.rotation_mode='QUATERNION'; o.rotation_quaternion=d.to_track_quat('Z','Y'); o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth=len(p.vertices)==4
    return o
def ring(c,r,t,m,rot=(pi/2,0,0),sc=(1,1,1)):
    bpy.ops.mesh.primitive_torus_add(location=c,major_radius=r,minor_radius=t,rotation=rot,major_segments=20,minor_segments=8); o=bpy.context.object; o.scale=sc; o.data.materials.append(m); bpy.ops.object.shade_smooth(); return o
def plate(pts,c,th,m,bulge=0,rot=(0,0,0),bev=.015):
    cu=bpy.data.curves.new('p','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'; cu.extrude=th/2; cu.bevel_depth=bev; cu.bevel_resolution=2; sp=cu.splines.new('POLY'); sp.points.add(len(pts)-1)
    for i,(x,z) in enumerate(pts): sp.points[i].co=(x,z,0,1)
    sp.use_cyclic_u=True; o=bpy.data.objects.new('p',cu); o.location=c; o.rotation_euler=Euler((pi/2,0,0)).to_matrix().to_euler() if rot==(0,0,0) else (Euler(rot).to_matrix()@Euler((pi/2,0,0)).to_matrix()).to_euler(); return link(o,m)
def text(t,c,size,m=INKG,ext=.012):
    cu=bpy.data.curves.new('t','FONT'); cu.body=t; cu.size=size; cu.extrude=ext; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.font=bpy.data.fonts.load(FONT,check_existing=True)
    o=bpy.data.objects.new('t',cu); o.location=c; o.rotation_euler=(pi/2,0,0); return link(o,m)
def lamp(c,e,col=(1,.55,.22),r=.12):
    d=bpy.data.lights.new('l','POINT'); d.energy=e; d.color=col; d.shadow_soft_size=r; o=bpy.data.objects.new('l',d); o.location=c; S.collection.objects.link(o); return o
# camera
cam=bpy.data.cameras.new('c'); cam.lens=27; co=bpy.data.objects.new('c',cam); co.location=(0,-8,2.35); co.rotation_euler=(rad(94.5),0,0); S.collection.objects.link(co); S.camera=co
def at(u,v,d):  # screen place (0..1 from the top left), d metres along the street
    w=36/27; x=(u-.5)*w; y=(.5-v)*w*9/16; p=co.rotation_euler.to_matrix()@V((x,y,-1)); return co.location+p*(d/p.y)
# ground, gate, towers, fire behind
box((0,14,-.1),(60,60,.2),COB,bev=0)
def tower(x,y,r,h):
    cyl((x,y,0),(x,y,h),r,STONE,n=20); cyl((x,y,h),(x,y,h+.8),r*1.18,STONE,n=20)
    for i in range(10):
        a=i*2*pi/10; box((x+cos(a)*r*1.12,y+sin(a)*r*1.12,h+1.15),(.6,.6,.8),STONE,(0,0,a))
GY=27
for s in(-1,1): tower(s*4.6,GY,2.1,9.5); box((s*13,GY+.3,3.6),(14,2.2,7.2),STONE)
for x in range(-20,21,2): 
    if abs(x)>6: box((x,GY-.6,7.7),(1.0,.6,1.0),STONE)
box((0,GY+.4,7.1),(6,2.2,3.0),STONE)
for x in(-2,-.7,.7,2): box((x,GY-.6,9.0),(.75,.6,.8),STONE)
for x in [k*.42-2.3 for k in range(12)]: box((x,GY+.2,3.9),(.09,.09,3.6),IRON,bev=0)
for z in(2.6,3.4,4.2,5.0): box((0,GY+.2,z),(4.8,.1,.09),IRON,bev=0)
sm=SKY.node_tree; nn=sm.nodes; em=[x for x in nn if x.type=='EMISSION' and abs(x.inputs[1].default_value-1.2)<.01][0]; tx=nn.new('ShaderNodeTexCoord'); sx=nn.new('ShaderNodeSeparateXYZ'); no=nn.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=.12; no.inputs['Detail'].default_value=8
mm=nn.new('ShaderNodeMath'); mm.operation='MULTIPLY_ADD'; mm.inputs[1].default_value=9; rp=nn.new('ShaderNodeValToRGB'); mr=nn.new('ShaderNodeMapRange'); mr.inputs[1].default_value=-9; mr.inputs[2].default_value=22
sm.links.new(tx.outputs['Object'],sx.inputs[0]); sm.links.new(tx.outputs['Object'],no.inputs['Vector']); sm.links.new(no.outputs[0],mm.inputs[0]); sm.links.new(sx.outputs[2],mm.inputs[2]); sm.links.new(mm.outputs[0],mr.inputs[0]); sm.links.new(mr.outputs[0],rp.inputs[0]); sm.links.new(rp.outputs[0],em.inputs[0])
e=rp.color_ramp.elements; e[0].color=(.95,.2,.03,1); e[1].color=(.012,.018,.04,1); q=e.new(.35); q.color=(.4,.06,.018,1); q=e.new(.62); q.color=(.07,.03,.035,1)
box((0,GY+16,16),(110,.2,46),SKY,bev=0); lamp((0,GY+5,3),5200,(1,.36,.1),1.5); lamp((9,GY+6,10),3000,(1,.36,.1),2)
for s in(-1,1):
    plate([(-.75,0),(.75,0),(.75,-3.6),(.35,-3.1),(0,-4.0),(-.35,-3.2),(-.75,-3.7)],(s*4.6,GY-2.3,8.6),.03,RED); lamp((s*2.7,GY-2.6,4.6),160); box((s*2.6,GY-2.0,4.4),(.12,.12,.7),FLAME)
# houses
def house(side,y0,y1,h1,h2,jut,lit):
    x=side*3.9; L=y1-y0; yc=(y0+y1)/2; f=-side
    box((x+side*2.5,yc,h1/2),(5,L,h1),PLAS,bev=0); ux=x+f*jut; box((ux+side*2.5,yc,h1+h2/2),(5,L,h2),PLAS,bev=0)
    for (bx,z0,h) in ((x,0,h1),(ux,h1,h2)):
        n=max(2,round(L/1.25)); 
        for i in range(n+1):
            y=y0+.1+(L-.2)*i/n; box((bx+f*.05,y,z0+h/2),(.2,.2,h),WOOD)
            if i<n:
                yn=y+(L-.2)/n; k=R.random(); mid=(y+yn)/2
                if k<.5:
                    on=R.random()<lit; zc=z0+h*.55; box((bx+f*.02,mid,zc),(.08,.72,.95),GLOW if on else DARK,bev=0)
                    for q in(-.36,0,.36): box((bx+f*.09,mid+q,zc),(.06,.06,1.0),WOOD)
                    for q in(-.5,0,.5): box((bx+f*.09,mid,zc+q),(.06,.8,.06),WOOD)
                    if on: lamp((bx+f*.7,mid,zc),13)
                elif k<.85: box((bx+f*.05,mid,z0+h/2),(.14,.16,(h**2+(yn-y)**2)**.5*.95),WOOD,(( 1 if R.random()<.5 else -1)*.5,0,0))
        for z in(z0+.1,z0+h-.1,z0+h*.28): box((bx+f*.07,yc,z),(.22,L,.2),WOOD)
    for i in range(int(L/.6)): box((x+f*jut*.5,y0+.3+i*.6,h1-.08),(jut+.5,.18,.2),WOOD)
    top=h1+h2; box((ux+side*1.5,yc,top+1.5),(4.8,L+.5,.18),ROOF,(0,-side*rad(48),0))
    plate([(-2.6,0),(2.6,0),(0,3.1)],(ux+side*2.6,y0-.02,top),.2,PLAS)
    for a,b in(((-2.6,0),(0,3.1)),((2.6,0),(0,3.1)),((-2.6,0),(2.6,0)),((0,0),(0,3.1))): cyl((ux+side*2.6+a[0],y0-.12,top+a[1]),(ux+side*2.6+b[0],y0-.12,top+b[1]),.12,WOOD,n=4)
for a in((-1,-9,-1.2,3.1,3.0,.45,.3),(-1,-1.1,5.2,2.8,2.7,.6,.55),(-1,5.3,12,3.2,3.2,.4,.5),(-1,12.1,20,2.9,3,.5,.5),(1,-9,-2.0,3.0,3.1,.5,.3),(1,-1.9,4.4,3.3,2.8,.5,.55),(1,4.5,11.5,2.8,3,.6,.5),(1,11.6,20,3.1,3.1,.4,.5)): house(*a)
# clutter: barrels, crates, spears, barricade, cart
def barrel(x,y,h=.95,r=.34):
    cyl((x,y,0),(x,y,h/2),r*.86,WOOD,r); cyl((x,y,h/2),(x,y,h),r,WOOD,r*.86)
    for z in(.14,.5,.82): ring((x,y,z*h),r*.97,.018,IRON,(0,0,0))
for x,y in((-3.0,1.2),(-3.1,2.0),(-2.75,1.65),(3.1,3.2),(2.95,4.0),(3.0,-2.3)): barrel(x,y)
for x,y,s,a in((3.05,.4,.8,.2),(3.0,1.3,.62,.6),(-3.0,5.6,.8,.1),(-3.0,4.6,.6,.5)): box((x,y,s/2),(s,s,s),BOARD,(0,0,a)); 
for i in range(5):
    x=-1.9+i*.95; 
    for s in(-1,1): cyl((x-s*.45,15,0),(x+s*.45,15.2,1.7),.07,WOOD,.02)
cyl((-2.4,15.1,.85),(2.4,15.1,.85),.09,WOOD)
for i in range(6): cyl((3.55-.1*i,-3.6+.22*i,0),(3.85,-3.5+.2*i,2.5),.025,WOOD); 
# braziers
for x,y in((-2.35,8.5),(2.35,8.0)):
    cyl((x,y,.75),(x,y,1.1),.2,IRON,.34)
    for a in(0,2.1,4.2): cyl((x+cos(a)*.35,y+sin(a)*.35,0),(x+cos(a)*.18,y+sin(a)*.18,.85),.025,IRON)
    for k in range(5): cyl((x+R.uniform(-.14,.14),y+R.uniform(-.14,.14),1.05),(x+R.uniform(-.1,.1),y,1.35+R.random()*.35),.09,FLAME,.005)
    lamp((x,y,1.7),190,(1,.45,.14),.2)
def chain(a,b,r=.035):
    a,b=V(a),V(b); n=max(2,round((b-a).length/(r*3.1)))
    for i in range(n): ring(a.lerp(b,(i+.5)/n),r,r*.3,IRON,(pi/2,0,0) if i%2 else (pi/2,0,pi/2),(1,1.6,1))
def board(p,w,h,t,ts):
    n=16; pts=[(-w/2+(w)*i/n,h/2+R.uniform(-.012,.012)) for i in range(n+1)]+[(w/2+.03,h*.2),(w/2-.03,-h*.15)]+[(w/2-w*i/n,-h/2+R.uniform(-.012,.012)) for i in range(n+1)]+[(-w/2-.03,-h*.2),(-w/2+.03,h*.15)]
    plate(pts,p,.07,BOARD)
    for s in(-1,1): box(p+V((s*(w/2-.13),-.05,0)),(.07,.03,h*1.04),IRON); [cyl(p+V((s*(w/2-.13),-.06,q*h*.32)),p+V((s*(w/2-.13),-.09,q*h*.32)),.02,GOLD,.012) for q in(-1,1)]
    text(t,p+V((0,-.055,-.01)),ts)
def bracket(p,side,reach):  # an iron arm from the house wall to over the sign
    x=side*4.2; cyl((x,p.y,p.z),(p.x-side*reach,p.y,p.z),.035,IRON); 
    k=[(x,p.y,p.z-.9)]+[(x-side*(abs(x-p.x)*.55)*sin(a*pi/12),p.y,p.z-.9*cos(a*pi/12)) for a in range(1,7)]
    for a,b in zip(k,k[1:]): cyl(a,b,.025,IRON)
def heater(p,s,m1,m2):
    h=[(-.5,.55),(0,.62),(.5,.55),(.5,.1),(.42,-.25),(.25,-.52),(0,-.75)]; pts=h+[(-x,z) for x,z in h[::-1][1:-2]]
    big=[(x*s*1.1,z*s*1.09) for x,z in pts]; plate(big,p+V((0,.05,0)),.05,GOLD); plate([(x*s,z*s) for x,z in pts],p,.09,m1)
    plate([(x*s*.985,z*s*.985) for x,z in pts if x>=0]+[(0,.61*s)],p+V((0,-.012,0)),.09,m2,bev=.004)
def sword(a,b,w=.05):
    a,b=V(a),V(b); d=(b-a).normalized(); side=d.cross(V((0,1,0))); L=(b-a).length; g=a+d*L*.24
    rot=(0,-math_angle(d),0); cyl(a,g,w*.42,LEATH); cyl(g-side*L*.12,g+side*L*.12,w*.4,GOLD); bpy.ops.mesh.primitive_uv_sphere_add(radius=w*.75,location=a,segments=14,ring_count=8); bpy.context.object.data.materials.append(GOLD)
    q=(b-g); o=box(g+q*.46,(w*1.5,w*.32,q.length*.92),STEEL,rot,bev=.012); cyl(g+q*.92,b,w*.75,STEEL,.003,4)
def math_angle(d):
    from math import atan2
    return -atan2(d.x,d.z)
def key(p,e=27): lamp(p+V((0,-1.5,.7)),e,(1,.66,.36),.35)
if signs:
    # title banner across the street
    c=at(.5,.165,6.6); w,h=3.3,.92; n=30; low=[(w/2-w*i/n,-h/2+.05*sin(i*.7)+(R.uniform(-.16,.02) if i%3==1 else 0)) for i in range(n+1)]
    plate([(-w/2,h/2)]+[(-w/2+w*i/n,h/2-.05*sin(pi*i/n)) for i in range(1,n)]+[(w/2,h/2)]+low,c,.02,RED,bev=.006)
    text('Ashen Banners',c+V((0,-.05,.02)),.47,GOLD if 0 else INKG,.02); cyl((-4.2,c.y,c.z+h/2+.03),(4.2,c.y,c.z+h/2+.03),.04,WOOD); key(c,40)
    def sign(u,v,d,side,t,w,ts,obj,s):
        p=at(u,v,d); top=p+V((0,0,.42*s+.1)); bracket(top,side,w*.5); 
        for q in(-1,1): chain(top+V((q*w*.36,0,0)),p+V((q*w*.36,0,.13)))
        board(p,w,.27*(ts/.19),t,ts); o=p+V((0,0,-.27*(ts/.19)/2-.08)); 
        for q in(-1,1): chain(p+V((q*w*.2,0,-.12)),o+V((q*w*.2,0,-.1)))
        obj(o+V((0,0,-.12)),s); key(p-V((0,0,.4)))
    def o_new(p,s): c=p+V((0,0,-.62*s)); [sword(c+V((q*.52*s,.1,.78*s)),c+V((-q*.5*s,.1,-.86*s)),.075) for q in(-1,1)]; heater(c,s*.86,BLUE,RED); plate([(0,.3*s),(.1*s,.05*s),(.06*s,-.15*s),(0,-.3*s),(-.06*s,-.15*s),(-.1*s,.05*s)],c+V((0,-.08,.02)),.04,GOLD)
    def o_battle(p,s):
        c=p+V((0,0,-.55*s)); 
        cyl(c+V((0,.03,0)),c+V((0,-.05,0)),.5*s,WOOD,.47*s,36); ring(c+V((0,-.03,0)),.49*s,.04,IRON); cyl(c+V((0,-.05,0)),c+V((0,-.16,0)),.15*s,STEEL,.05*s,20)
        for i in range(12): a=i*pi/6; cyl(c+V((cos(a)*.43*s,-.05,sin(a)*.43*s)),c+V((cos(a)*.43*s,-.085,sin(a)*.43*s)),.022,GOLD,.012)
        for q in(-1,1): sword(c+V((q*.58*s,-.12-.03*q,-.62*s)),c+V((-q*.55*s,-.12-.03*q,.66*s)),.065)
    def o_lantern(p,s):
        c=p+V((0,0,-.42*s)); cyl(c+V((0,0,.24*s)),c+V((0,0,.42*s)),.2*s,IRON,.03,6); cyl(c+V((0,0,-.3*s)),c+V((0,0,-.24*s)),.2*s,IRON,.2*s,6); cyl(c+V((0,0,-.2*s)),c+V((0,0,.16*s)),.07*s,FLAME,.01)
        for i in range(6): a=i*pi/3; cyl(c+V((cos(a)*.18*s,sin(a)*.18*s,-.26*s)),c+V((cos(a)*.18*s,sin(a)*.18*s,.26*s)),.014,IRON)
        lamp(c+V((0,-.3,0)),45)
    def o_book(p,s):
        c=p+V((0,0,-.38*s))
        for q in(-1,1): box(c+V((q*.27*s,-.02,0)),(.54*s,.07,.62*s),LEATH,(0,0,q*.18)); box(c+V((q*.26*s,-.07,0)),(.48*s,.06,.55*s),BONE,(0,0,q*.18)); [box(c+V((q*.26*s,-.105-.0*k,.2*s-k*.07*s)),(.36*s,.004,.014*s),LEATH,(0,0,q*.18),bev=0) for k in range(7)]
        box(c+V((.02,-.1,-.12*s)),(.05*s,.012,.6*s),RED)
    def o_tools(p,s):
        c=p+V((0,0,-.4*s)); 
        for q in(-1,1): cyl(c+V((q*.32*s,-.05*q,-.38*s)),c+V((-q*.28*s,-.05*q,.3*s)),.03*s,WOOD)
        box(c+V((-.3*s,-.05,.33*s)),(.36*s,.14,.17*s),STEEL,(0,.75,0)); box(c+V((.3*s,.05,.33*s)),(.2*s,.05,.3*s),IRON,(0,-.75,0))
    sign(.155,.29,5.4,-1,'New campaign',1.42,.21,o_new,1.0)
    sign(.835,.27,5.4,1,'Quick battle',1.42,.21,o_battle,.9)
    sign(.335,.47,7.2,-1,'Continue',1.12,.21,o_lantern,1.0)
    sign(.665,.47,7.2,1,'Load',.95,.21,o_book,1.0)
    sign(.69,.735,6.6,1,'Options',1.0,.2,o_tools,.95) if 0 else sign(.90,.755,4.6,1,'Options',.84,.165,o_tools,.6)
    p=at(.12,.875,4.4); cyl((p.x+.1,p.y+.1,0),(p.x+.1,p.y+.1,p.z+.35),.06,WOOD)
    plate([(-.62,0),(-.42,.2),(-.4,.13),(.5,.14),(.47,.02),(.52,-.13),(-.4,-.13),(-.42,-.2)],p,.07,BOARD); text('Quit',p+V((.05,-.055,-.01)),.19); key(p,22)
def man(k,x,y,a,team,sc=1.0):
    old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath='/home/_59man/Desktop/SCRIPTS_coding/game_create/assets/models/%s.glb'%k); new=[o for o in bpy.data.objects if o not in old]
    for o in new:
        if o.type=='MESH':
            for sl in o.material_slots:
                m=sl.material
                if m and m.use_nodes:
                    for nd in m.node_tree.nodes:
                        if nd.type=='BSDF_PRINCIPLED': nd.inputs['Roughness'].default_value=.6
        if o.parent is None: o.matrix_world=Matrix.Translation((x,y,0))@Matrix.Rotation(rad(a),4,'Z')@Matrix.Scale(sc,4)@o.matrix_world
if not signs:
    man('hero',-1.35,.7,30,RED); man('knight',-2.1,6.4,14,RED)
    for i in range(5): man('spearman' if i%2 else 'swordsman',-.7+.8*i,8.2+.4*(i%2),0,RED)
    lamp((-.7,-1.9,2.7),150,(1,.66,.4),.4); lamp((.9,-.6,1.3),60,(1,.5,.22),.4); lamp((.5,4.2,2.6),110,(1,.55,.25),.5)
# light, sky
sun=bpy.data.lights.new('moon','SUN'); sun.energy=1.5; sun.color=(.5,.66,1); sun.angle=.03; so=bpy.data.objects.new('moon',sun); so.rotation_euler=(rad(38),rad(-24),0); S.collection.objects.link(so)
W=bpy.data.worlds.new('w'); S.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.028,.04,.075,1); W.node_tree.nodes['Background'].inputs[1].default_value=1.3
S.render.engine='CYCLES'; S.cycles.samples=int(samples); S.cycles.use_denoising=True; S.cycles.max_bounces=4; S.cycles.sample_clamp_indirect=3
S.render.resolution_x=1920; S.render.resolution_y=1080; S.render.resolution_percentage=int(pct); S.view_settings.view_transform='AgX'; S.view_settings.look='AgX - Medium High Contrast'; S.view_settings.exposure=-.35
S.render.filepath=out; bpy.ops.render.render(write_still=True)
