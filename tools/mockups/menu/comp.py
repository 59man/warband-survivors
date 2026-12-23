import random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
G='/home/_59man/Desktop/SCRIPTS_coding/game_create/'; F=lambda s: ImageFont.truetype(G+'assets/fonts/IMFeENsc28P.ttf',s); W,H=1920,1080
def air(im,seed):
    r=random.Random(seed); im=im.convert('RGB'); ash=Image.new('L',(W,H),0); em=Image.new('RGB',(W,H)); d=ImageDraw.Draw(ash); e=ImageDraw.Draw(em)
    for i in range(420):
        x,y,s=r.random()*W,r.random()*H,r.choice([1,1,1.5,2,3]); d.ellipse((x-s,y-s*.7,x+s,y+s*.7),fill=r.randint(50,120))
    for i in range(130):
        x,y,s=r.gauss(W/2,W*.28),H*(.35+.6*r.random()),r.choice([1,1.4,2]); e.ellipse((x-s,y-s,x+s,y+s),fill=(255,r.randint(110,170),40))
    im.paste((190,180,175),mask=ash.filter(ImageFilter.GaussianBlur(.8)))
    im=ImageChops.screen(im,em.filter(ImageFilter.GaussianBlur(.7))); im=ImageChops.screen(im,em.filter(ImageFilter.GaussianBlur(5)))
    v=Image.radial_gradient('L').resize((W,H)).point(lambda p:int(max(0,p-120)*1.05)); im.paste((4,3,5),mask=v); return im
load=lambda n: Image.open(n).convert('RGBA')
a=load('a_full.png').resize((W,H),Image.LANCZOS); air(a,1).save('mock_a_street.png')
b=air(load('b_full.png').resize((W,H),Image.LANCZOS),2).convert('RGBA'); p=load('panel.png'); b.alpha_composite(p,(W-p.width-70,0))
t=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(t); d.text((110,70),'Ashen Banners',font=F(132),fill=(0,0,0,230)); t=t.filter(ImageFilter.GaussianBlur(9)); b.alpha_composite(t); b.alpha_composite(t); ImageDraw.Draw(b).text((110,66),'Ashen Banners',font=F(132),fill=(232,178,72)); b.convert('RGB').save('mock_b_chain.png')
# buttons on the game's own parchment panel (nine-slice)
def nine(w,h,m=36):
    s=load(G+'assets/ui/panel.png'); o=Image.new('RGBA',(w,h)); sw,sh=s.size; xs=[(0,m,0,m),(m,sw-m,m,w-m),(sw-m,sw,w-m,w)]; ys=[(0,m,0,m),(m,sh-m,m,h-m),(sh-m,sh,h-m,h)]
    for x in xs:
        for y in ys: o.paste(s.crop((x[0],y[0],x[1],y[1])).resize((x[3]-x[2],y[3]-y[2])),(x[2],y[2]))
    return o
s=nine(W,H); d=ImageDraw.Draw(s); ink=(42,28,16); sh=load('sheet.png'); sm=load('small.png')
d.text((W/2,72),'Three button styles, for every screen',font=F(50),fill=ink,anchor='mm')
for i,(n,x) in enumerate((('1  Iron and enamel','the Warcraft III way: a riveted frame with points, dark red inside'),('2  Oak board','the Age of Empires II way: a plank with iron straps'),('3  Carved stone','a slab with a gold line'))):
    y=140+i*225; d.text((90,y),n,font=F(38),fill=(116,18,15)); d.text((100+d.textlength(n,font=F(38))+16,y+10),x,font=F(27),fill=(90,70,48))
    row=sh.crop((0,int(320-(2.05-i*1.95)*100)-55,1640,int(320-(2.05-i*1.95)*100)+55)); s.alpha_composite(row,(140,y+62))
d.text((90,830),'Small buttons',font=F(38),fill=(116,18,15)); s.alpha_composite(sm,(140,790)); 
s.convert('RGB').save('mock_c_buttons.png')
