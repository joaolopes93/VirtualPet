import math
from PIL import Image, ImageDraw
OUT="/home/claude/pet_app/assets/pixel"
N=48; INK=(24,20,37,255)
def C(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
def dark(c,f=0.68): return tuple(int(v*f) for v in c[:3])+(255,)
W=C("ffffff"); RED=C("e43b44"); YEL=C("feae34"); BLUE=C("0099db"); BROWN=C("8b5a3c"); GREY=C("8b9bb4"); PINK=C("f6757a")

def layer(canvas, fn):
    """draw a part and give it its own 1px outline"""
    im=Image.new("RGBA",(N,N)); fn(ImageDraw.Draw(im)); a=im.load(); out=im.copy(); o=out.load()
    for x in range(N):
        for y in range(N):
            if a[x,y][3]==0 and any(0<=x+i<N and 0<=y+j<N and a[x+i,y+j][3] for i,j in ((1,0),(-1,0),(0,1),(0,-1))):
                o[x,y]=INK
    canvas.alpha_composite(out)

# body colour, belly, thigh, shin, leg width, torso rx, torso ry, head r, arm width, hip x
F={
 "baby":   ("2ce8c4","d8fff4", 3, 3, 4, 8, 7, 9, 3),
 "walk_1": ("63c74d","f4e6a1", 5, 5, 4, 8, 8, 9, 3),
 "walk_2": ("3e8948","ead4aa", 6, 6, 5,10, 9, 9, 4),
 "run_1":  ("f77622","ffe4b5", 7, 7, 3, 6, 7, 8, 2),
 "run_2":  ("e8432e","ffe4b5", 9, 9, 3, 5, 8, 7, 2),
 "bike_1": ("2ea3e8","e4f6ff", 6, 5, 5, 8, 7, 8, 3),
 "bike_2": ("1d6fd1","e4f6ff", 6, 6, 5, 8, 7, 8, 3),
 "sport_1":("b55088","f6d2bd", 4, 4, 5,10, 9, 8, 5),
 "sport_2":("8b3fb0","f6d2bd", 5, 4, 6,13,11, 8, 7),
 "jack_1": ("5b6ee1","fff1c9", 5, 5, 4, 8, 8, 9, 3),
 "jack_2": ("3b3f8f","fff1c9", 7, 6, 4, 8, 9, 9, 3),
}
POSE={"idle":[(6,-6,0,0,0),(6,-6,0,0,1)],
      # front thigh angle, back thigh angle, front knee bend, back knee bend, bob
      "walk":[(28,-28,0,10,0),(8,-6,0,55,-1),(-28,28,10,0,0),(-6,8,55,0,-1)],
      "run":[(55,-35,15,25,0),(20,-5,20,100,-2),(-35,55,25,15,0),(-5,20,100,20,-2)]}

def sprite(key, pose, i):
    body_h,belly_h,th,sh,lw,rx,ry,hr,aw=F[key]
    body,belly=C(body_h),C(belly_h); far=dark(body)
    line=key.split("_")[0]; stage=int(key[-1]) if "_" in key else 0
    fa,ba,fk,bk,bob=POSE[pose][i]
    biking = key=="bike_2"
    img=Image.new("RGBA",(N,N))
    ground=45; lean={"idle":0,"walk":1,"run":3}[pose]
    hipy=ground-(th+sh)-1+bob; hipx=22
    if biking: hipy=27+(bob if pose=="idle" else 0); hipx=18; lean=4
    ty=hipy-ry+3; tx=hipx+lean//2+1
    hx=tx+lean+4; hy=ty-ry-hr+5
    hy=max(hy,hr+5)
    feet=[]
    def leg(angle,bend,col,dx):
        def f(d):
            x0,y0=hipx+dx,hipy
            a=math.radians(angle); x1,y1=x0+th*math.sin(a), y0+th*math.cos(a)
            b=math.radians(angle-bend); x2,y2=x1+sh*math.sin(b), min(ground-1,y1+sh*math.cos(b))
            d.line([(x0,y0),(x1,y1),(x2,y2)],fill=col,width=lw)
            d.rectangle([x2-lw//2,y2-1,x2+lw//2+3,y2+1],fill=col)
            feet.append((round(x2+1),round(y2)))
        return f
    def pedal(col,dx,k):
        def f(d):
            a=math.radians(k*90+ (180 if dx<0 else 0)) if pose!="idle" else math.radians(90 if dx>0 else 270)
            px,py=23+4*math.cos(a), 38+4*math.sin(a)
            kx,ky=(hipx+px)/2+6,(hipy+py)/2
            d.line([(hipx+dx,hipy),(kx,ky),(px,py)],fill=col,width=4); d.rectangle([px-1,py-1,px+3,py+1],fill=col)
            feet.append((round(px+1),round(py)))
        return f
    swing={"idle":8,"walk":30,"run":55}[pose]
    s=[1,0,-1,0][i] if pose!="idle" else 0
    al=(9 if line=="sport" else 8)+ (1 if stage==2 else 0)
    sy=ty-2
    def arm(sign,col,dx):
        def f(d):
            a=math.radians(sign*s*swing+10)
            if biking: ex,ey=33,29
            else: ex,ey=tx+dx+al*math.sin(a), sy+al*math.cos(a)
            d.line([(tx+dx,sy),(ex,ey)],fill=col,width=aw)
            r=max(1,aw//2)+(1 if line=="sport" else 0)
            d.ellipse([ex-r,ey-r,ex+r,ey+r],fill=RED if line=="sport" else col)
        return f
    # cape / backpack behind
    if key=="jack_2": layer(img,lambda d:d.polygon([(tx-3,sy-2),(tx-14-(2 if pose=="run" else 0),ground-6-(4 if pose=="run" else 0)),(tx-2,ground-9),(tx+3,sy)],fill=RED))
    if line=="walk": layer(img,lambda d:(d.rectangle([tx-rx-5,ty-6,tx-rx+4,ty+5],fill=BROWN),d.rectangle([tx-rx-5,ty-2,tx-rx+4,ty-1],fill=YEL),
                               d.rectangle([tx-rx-4,ty-10,tx-rx+3,ty-7],fill=RED) if stage==2 else None))
    if biking:
        def wheels(d):
            for cx in (10,37):
                d.ellipse([cx-7,31,cx+7,45],outline=INK,width=2); d.ellipse([cx-5,33,cx+5,43],outline=GREY,width=1)
                a=math.radians(i*45)
                d.line([(cx-5*math.cos(a),38-5*math.sin(a)),(cx+5*math.cos(a),38+5*math.sin(a))],fill=GREY)
            d.line([(10,38),(18,29),(32,29),(23,38),(10,38)],fill=RED,width=2); d.line([(37,38),(32,27),(35,26)],fill=RED,width=2)
        layer(img,wheels)
    # far limbs
    layer(img, pedal(far,-1,i) if biking else leg(ba,bk,far,-2))
    layer(img, arm(-1,far,-2))
    # tail
    wag=(i%2)
    def tail(d):
        x=tx-rx+1; y=ty+ry-4
        if line=="run": d.polygon([(x+2,y-2),(x-9,y-8-wag),(x-6,y-3),(x-12,y+wag),(x+2,y+3)],fill=YEL); d.polygon([(x+1,y-1),(x-5,y-3),(x+1,y+2)],fill=RED)
        elif line=="bike": d.polygon([(x+2,y-3),(x-10,y-6+wag),(x-5,y-1),(x-9,y+3),(x+2,y+2)],fill=BLUE)
        elif line=="walk": d.line([(x+2,y),(x-5,y-3-wag)],fill=body,width=3); d.ellipse([x-10,y-9-wag,x-3,y-2-wag],fill=C("a7f070"))
        else: d.line([(x+2,y),(x-4,y+1),(x-7,y-3-wag*2)],fill=body,width=3)
    layer(img,tail)
    def torso(d):
        d.ellipse([tx-rx,ty-ry,tx+rx,ty+ry],fill=body)
        d.ellipse([tx-rx//3,ty-ry//2,tx+rx-1,ty+ry-1],fill=belly)
        if line=="run": d.line([(tx-rx+1,ty-1),(tx+rx-1,ty-1)],fill=W,width=2)          # running vest
        if key=="sport_2": d.line([(tx+2,ty-ry+2),(tx+rx-2,ty-ry+5)],fill=dark(belly),width=1); d.line([(tx-rx+2,ty+ry-4),(tx+rx-2,ty+ry-4)],fill=YEL,width=2)
        if line=="jack":
            cx,cy=tx+rx//2-1,ty+1
            d.polygon([(cx,cy-4),(cx+3,cy),(cx,cy+4),(cx-3,cy)],fill=RED)
    layer(img,torso)
    # things behind the head
    def ears(d):
        if line=="jack":
            d.polygon([(hx-hr+1,hy-3),(hx-hr-7,hy-hr-3+wag),(hx-1,hy-hr+1)],fill=RED)
            d.polygon([(hx-3,hy-hr+2),(hx+1,hy-hr-9-wag),(hx+5,hy-hr+2)],fill=YEL)
            d.polygon([(hx+hr-2,hy-4),(hx+hr+6,hy-hr-2+wag),(hx+1,hy-hr+1)],fill=BLUE)
            for x,y in ((hx-hr-7,hy-hr-3+wag),(hx+1,hy-hr-9-wag),(hx+hr+6,hy-hr-2+wag)): d.rectangle([x-1,y-1,x+1,y+1],fill=W)
        elif line=="walk": d.polygon([(hx-4,hy-hr+3),(hx-13,hy-hr-4),(hx-hr,hy+1)],fill=C("a7f070"))
        elif line=="run": d.polygon([(hx-6,hy-hr+3),(hx-12,hy-hr-6),(hx,hy-hr+1)],fill=body); d.polygon([(hx-hr+2,hy-2),(hx-hr-8,hy-4+wag),(hx-hr+1,hy+3)],fill=YEL)
        elif line=="sport": d.polygon([(hx-4,hy-hr+2),(hx-6,hy-hr-4),(hx+1,hy-hr+1)],fill=C("ead4aa"))
        elif line=="bike": d.polygon([(hx-5,hy-3),(hx-hr-9,hy-6+wag),(hx-hr+1,hy+4)],fill=W)
        else: d.polygon([(hx-6,hy-hr+3),(hx-10,hy-hr-5),(hx,hy-hr+1)],fill=body)
    layer(img,ears)
    def head(d):
        d.ellipse([hx-hr,hy-hr,hx+hr,hy+hr],fill=body)
        d.ellipse([hx+hr-6,hy,hx+hr+3,hy+hr-2],fill=belly)   # muzzle
        ex,ey=hx+2,hy-3
        if pose=="idle" and i==1 and False: pass
        d.rectangle([ex,ey,ex+3,ey+4],fill=W); d.rectangle([ex+2,ey+1,ex+3,ey+4],fill=INK); d.point((ex+2,ey+1),fill=W)
        d.rectangle([hx+hr+1,hy+1,hx+hr+2,hy+2],fill=INK)
        if pose=="run": d.rectangle([hx+hr-4,hy+5,hx+hr,hy+6],fill=INK); d.point((hx+hr-2,hy+6),fill=PINK)
        else: d.line([(hx+hr-4,hy+5),(hx+hr,hy+4)],fill=INK)
        d.rectangle([hx-2,hy+3,hx,hy+4],fill=PINK)
        if line=="run" or key=="sport_1": d.line([(hx-hr+1,hy-5),(hx+hr-2,hy-5)],fill=W if line=="run" else RED,width=2)
        if line=="bike": d.chord([hx-hr-1,hy-hr-2,hx+hr+1,hy+hr-5],180,360,fill=RED); d.line([(hx-4,hy-hr),(hx+3,hy-hr)],fill=W)
        if key=="walk_2": d.rectangle([hx-hr-3,hy-hr+1,hx+hr+3,hy-hr+2],fill=BROWN); d.rectangle([hx-5,hy-hr-4,hx+5,hy-hr+1],fill=BROWN)
        if key=="sport_2": d.rectangle([hx-hr+1,hy-6,hx+hr-1,hy-5],fill=YEL)
    layer(img,head)
    layer(img, pedal(body,1,i) if biking else leg(fa,fk,body,2))
    layer(img, arm(1,body,2))
    if key=="walk_2" and not biking: layer(img,lambda d:d.line([(tx+al+3+s*2,sy-2),(tx+al+5+s*3,ground)],fill=C("c28569"),width=2))
    if key=="sport_2":
        def bell(d):
            a=math.radians(s*swing+10); ex,ey=tx+2+al*math.sin(a), sy+al*math.cos(a)
            d.line([(ex-5,ey+2),(ex+6,ey+2)],fill=GREY,width=2)
            for x in (ex-6,ex+6): d.rectangle([x-1,ey-2,x+1,ey+5],fill=C("3a4466"))
        layer(img,bell)
    if key=="jack_2":
        def card(d):
            a=math.radians(s*swing+10); ex,ey=tx+2+al*math.sin(a), sy+al*math.cos(a)
            d.rectangle([ex+1,ey-8,ex+7,ey+1],fill=W); d.polygon([(ex+4,ey-6),(ex+6,ey-3),(ex+4,ey),(ex+2,ey-3)],fill=RED)
        layer(img,card)
    feet=feet[-2:]
    anchors={"head":(hx,hy-hr),"eye":(hx+4,hy-1),"neck":(hx-1,hy+hr-1),"f0":feet[0],"f1":feet[1]}
    return img,anchors

def item(w,h,fn):
    im=Image.new("RGBA",(w,h)); d=ImageDraw.Draw(im); fn(d); return im
# name: (image, pivot inside image, anchor name)
ITEMS={
 "cap":(item(18,9,lambda d:(d.chord([1,1,12,14],180,360,fill=BLUE,outline=INK),d.rectangle([11,6,16,7],fill=BLUE,outline=INK))),(7,6),"head"),
 "eindhoven":(item(18,9,lambda d:(d.chord([1,1,12,14],180,360,fill=RED,outline=INK),d.rectangle([11,6,16,7],fill=RED,outline=INK),d.rectangle([5,4,8,5],fill=W))),(7,6),"head"),
 "party":(item(11,13,lambda d:(d.polygon([(1,11),(5,2),(9,11)],fill=PINK,outline=INK),d.line([(3,8),(7,8)],fill=YEL),d.rectangle([4,0,6,2],fill=BLUE))),(5,9),"head"),
 "crown":(item(15,9,lambda d:d.polygon([(1,7),(1,1),(4,4),(7,0),(10,4),(13,1),(13,7)],fill=YEL,outline=INK)),(7,6),"head"),
 "glasses":(item(12,6,lambda d:(d.rectangle([3,0,10,4],fill=INK),d.line([(0,1),(3,1)],fill=INK),d.line([(4,1),(6,1)],fill=BLUE))),(6,2),"eye"),
 "scarf":(item(14,10,lambda d:(d.rectangle([2,1,12,4],fill=RED,outline=INK),d.rectangle([2,4,4,9],fill=RED,outline=INK))),(7,2),"neck"),
 "shoe":(item(9,5,lambda d:(d.rectangle([0,0,6,4],fill=RED,outline=INK),d.rectangle([5,2,8,4],fill=RED,outline=INK),d.line([(1,3),(7,3)],fill=W))),(3,3),"feet"),
}

def background(name):
    w,h=128,80; sky,sky2,far,ground,edge={
      "park":("73d0f5","a9e6fb","63c74d","b86f50","3e8948"),
      "beach":("ffb570","ffd9a0","0099db","ead4aa","e4a672"),
      "night":("181425","262b44","3a4466","262b44","b55088")}[name]
    im=Image.new("RGBA",(w,h),C(sky)); d=ImageDraw.Draw(im)
    d.rectangle([0,28,w,h],fill=C(sky2))
    if name=="night":
        for k in range(30): d.point(((k*47)%w,(k*29)%34),fill=W)
        for x in range(0,w,16):
            top=30+(x*7)%17; d.rectangle([x+1,top,x+13,62],fill=C(far))
            for yy in range(top+3,58,5):
                for xx in (x+3,x+8): 
                    if (xx+yy)%3: d.rectangle([xx,yy,xx+1,yy+1],fill=YEL)
    elif name=="park":
        for cx,cy in ((20,12),(84,20)):
            d.rectangle([cx,cy,cx+18,cy+4],fill=W); d.rectangle([cx+4,cy-3,cx+12,cy],fill=W)
        for x in range(-8,w,32): d.ellipse([x,44,x+46,86],fill=C(far))
        for x in (10,58,104): d.rectangle([x,46,x+2,62],fill=BROWN); d.ellipse([x-6,34,x+8,50],fill=C("3e8948"))
    else:
        d.ellipse([92,10,108,26],fill=C("fee761")); d.rectangle([0,48,w,62],fill=C(far))
        for x in range(0,w,16): d.line([(x,53),(x+6,53)],fill=W); d.line([(x+8,58),(x+13,58)],fill=W)
    d.rectangle([0,63,w,h],fill=C(ground)); d.rectangle([0,63,w,65],fill=C(edge))
    for k in range(40): 
        x,y=(k*37)%w,68+(k*13)%11; d.line([(x,y),(x+2,y)],fill=dark(C(ground),0.8))
    return im

anchors={}
for key in F:
    for pose,frames in POSE.items():
        for i in range(len(frames)):
            im,a=sprite(key,pose,i); name=f"{key}_{pose}{i}"; im.save(f"{OUT}/{name}.png"); anchors[name]=a
for k,(im,_,_) in ITEMS.items(): im.save(f"{OUT}/item_{k}.png")
for n in ("park","beach","night"): background(n).save(f"{OUT}/bg_{n}.png")

# Dart metadata so accessories follow the sprite
L=["// GENERATED by tools/pixel.py","","/// head, eye, neck, foot 1, foot 2 as x,y pairs on a 48x48 sprite","const spriteAnchors = <String, List<int>>{"]
for n,a in anchors.items(): L.append(f"  '{n}': [{', '.join(str(v) for k in ('head','eye','neck','f0','f1') for v in a[k])}],")
L+=["};","","/// width, height, pivot x, pivot y","const itemSizes = <String, List<int>>{"]
for k,(im,p,_) in ITEMS.items(): L.append(f"  '{k}': [{im.width}, {im.height}, {p[0]}, {p[1]}],")
L+=["};",""]
open("/home/claude/pet_app/lib/sprites.dart","w").write("\n".join(L))

# preview
def compose(name,wear=()):
    im=Image.open(f"{OUT}/{name}.png").copy(); a=anchors[name]
    for w in wear:
        it,p,at=ITEMS[w]
        pts=[a["f0"],a["f1"]] if at=="feet" else [a[at]]
        for x,y in pts: im.alpha_composite(it,(max(0,x-p[0]),max(0,y-p[1]))) 
    return im
def cell(name,wear=(),bg="park"):
    c=background(bg).crop((40,16,88,64)).copy(); c.alpha_composite(compose(name,wear)); return c.resize((288,288),Image.NEAREST)
keys=list(F)
sheet=Image.new("RGBA",(288*6,288*2))
order=["baby","walk_1","run_1","bike_1","sport_1","jack_1",None,"walk_2","run_2","bike_2","sport_2","jack_2"]
for i,k in enumerate(order):
    sheet.alpha_composite(cell(f"{k}_idle0") if k else cell("baby_idle0",("cap","glasses","scarf","shoe")),((i%6)*288,(i//6)*288))
sheet.convert("RGB").save("/home/claude/art/pixel_sheet.png")
anim=Image.new("RGBA",(288*4,288*3))
for r,k in enumerate(["run_2","bike_2","sport_2"]):
    for i in range(4): anim.alpha_composite(cell(f"{k}_run{i}",("crown",) if k=="sport_2" else ()),(i*288,r*288))
anim.convert("RGB").save("/home/claude/art/pixel_anim.png")
for size in (192,512):
    for kind in ("Icon","Icon-maskable"):
        bg=Image.new("RGBA",(48,48),C("181425")); bg.alpha_composite(compose("jack_1_idle0") if False else compose("baby_idle0"),(-2,-2))
        bg.resize((size,size),Image.NEAREST).save(f"/home/claude/pet_app/web/icons/{kind}-{size}.png")

# pack the 10 frames of each form into one strip: idle0-1, walk0-3, run0-3
import os
for key in F:
    names=[f"{key}_{p}{i}" for p,fr in POSE.items() for i in range(len(fr))]
    strip=Image.new("RGBA",(N*len(names),N))
    for k,n in enumerate(names):
        strip.alpha_composite(Image.open(f"{OUT}/{n}.png"),(k*N,0)); os.remove(f"{OUT}/{n}.png")
    strip.save(f"{OUT}/{key}.png")
