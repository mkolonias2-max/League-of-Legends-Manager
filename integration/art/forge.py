"""Rebuild League Manager's original meshes. Python 3, no dependencies.

Coordinates are Unity metres (+Y up, +Z forward). Bone pivots are in bind space.
One packed resource per scene group keeps mobile startup independent of FBX tools.
"""
from pathlib import Path
from math import sin,cos,tau,pi,sqrt,hypot,atan2
import struct,gzip,random
out=Path(__file__).resolve().parents[1]/'Unity/Assets/Resources'
rng=random.Random(3107)
U=rng.uniform
models=[]
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def mul(a,t):return tuple(x*t for x in a)
def length(a):return sqrt(sum(x*x for x in a))
def unit(a):return mul(a,1/max(1e-8,length(a)))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def mix(a,b,t):return add(a,mul(sub(b,a),t))
def rgb(c,v=1,tag=None):
    if isinstance(c,int):c=(c>>16,(c>>8)&255,c&255,0)
    return tuple(min(255,max(0,round(x*v))) for x in c[:3])+(c[3] if tag is None else tag,)
def glow(c):return rgb(c,1,2)
def metal(c):return rgb(c,1,1)
def dye(v=1):return rgb(0xffffff,v,3)
def light(v=1):return rgb(0xffffff,v,4)
def silk(v=1):return rgb(0xffffff,v,5)
def soul(v=1):return rgb(0xffffff,v,6)
gold=metal(0xe4b875); brass=metal(0xa56937);steel=metal(0x86a1b3)
black=0x141825;midnight=metal(0x293449);jet=metal(0x151827)
ivory=0xffe6bc
def model(name):
    global bones,pts,triangles,idx
    bones=[('root',0,(0,0,0))]
    pts={};triangles=[];idx=0
    models.append((name,bones,pts,triangles))
def bone(name,parent,p):
    global idx
    assert name not in [b[0] for b in bones]
    idx=len(bones); bones.append((name,[b[0] for b in bones].index(parent),p))
def use(name):
    global idx
    idx=[b[0] for b in bones].index(name)
def pt(v):
    p=tuple(round(k*512) for k in v)
    assert max(map(abs,p))<32768,p
    return pts.setdefault(p,len(pts))
def tri(a,b,c,col):
    if length(cross(sub(a,b),sub(c,b)))<.000005:return
    ijk=pt(a),pt(b),pt(c)
    if len(set(ijk))==3:triangles.append((*ijk,*rgb(col),idx))
def quad(a,b,c,d,col):
    tri(a,b,c,col);tri(a,c,d,col)
def circle(x,y,z,r,a):return (x+r*sin(a),y,z+r*cos(a))
def disk(p,r,h,n,angle=0):
    return [(p[0]+sin(i*tau/n+angle)*r,p[1],p[2]+cos(i*tau/n+angle)*h) for i in range(n)]
def strip(a,b,c):
    for i in range(len(a)):quad(a[i-1],a[i],b[i],b[i-1],c)
def close(ring,c):
    for i in range(2,len(ring)):tri(ring[0],ring[i-1],ring[i],c)
def curved(c,n):
    # Mark curved skin/armour polygons for crease-aware normal welding in Unity.
    if models[-1][0].startswith('herald') or models[-1][0] in ('dragon','abyss','tower','sanctuary','wisp'):
        color=rgb(c)
        return color[:3]+(color[3]|128,),max(n, min(32,n*2))
    return c,n

def lathe(p,rings,c,n=8,angle=0):
    # y, x radius, depth radius, x shift, z shift
    c,n=curved(c,n)
    last=None
    for j,row in enumerate(rings):
        y,r,*rest=row
        d,x,z=(rest+[0,0,0])[:3]
        rim=disk(add(p,(x,y,z)),r,d if rest else r,n,angle)
        if last is None:close(rim,c)
        else:strip(last,rim,rgb(c,.77+.23*j/(len(rings)-1)))
        last=rim
    close(rim,c)
def ell(p,r,c,n=8,k=5):
    if models[-1][0].startswith('herald') or models[-1][0] in ('dragon','abyss'):k=min(20,k*2)
    x,y,z=r
    lathe(p,[(y*sin(a),x*cos(a),z*cos(a)) for a in ((i/k-.5)*pi for i in range(k+1))],c,n)
def tube(path,rs,c,n=6,squash=1):
    c,n=curved(c,n)
    last=None;right=None
    for j,p in enumerate(path):
        axis=unit(sub(path[min(len(path)-1,j+1)],path[max(0,j-1)]))
        if right is None or abs(sum(x*y for x,y in zip(axis,right)))>.95:
            right=unit(cross(axis,(0,1,0) if abs(axis[1])<.98 else (0,0,1)))
        up=unit(cross(axis,right));right=cross(up,axis)
        rim=[add(p,add(mul(right,rs[j]*cos(i*tau/n)),mul(up,rs[j]*sin(i*tau/n)*squash))) for i in range(n)]
        if last is None:close(rim,c)
        else:strip(last,rim,c)
        last=rim
    close(rim,c)
def rod(a,b,r,c,n=6,r2=None):tube([a,b],[r,r if r2 is None else r2],c,n)
def spike(a,b,r,c,n=5):rod(a,b,r,c,n,0)
def ring(p,r,w,c,n=30,vertical=False):
    a=[];b=[]
    for i in range(n):
        co=cos(tau*i/n);si=sin(tau*i/n)
        for row,d in ((a,r-w*.5),(b,r+w*.5)):
            row.append(add(p,(co*d,si*d,0) if vertical else (co*d,0,si*d)))
    strip(a,b,c)
def prism(p,s,c,angle=0,b=.1):
    x,y,z=p;w,h,d=s
    def corners(t,k):
        return [(x+u*w*.5*k*cos(angle)+v*d*.5*k*sin(angle),y+h*t,z+v*d*.5*k*cos(angle)-u*w*.5*k*sin(angle)) for u,v in [(-1,1),(1,1),(1,-1),(-1,-1)]]
    lo=corners(-.5,1);a=corners(.3,1);up=corners(.5,1-b)
    strip(lo,a,rgb(c,.72));strip(a,up,rgb(c,1.08));close(up,c);close(lo,c)
def gem(p,r,c,n=5):
    x,y,z=r
    lathe(p,[(-y,0,0),(-y*.15,x,z),(y*.28,.83*x,.83*z),(y,0,0)],c,n)
def blade(a,b,d,width,c,thickness=.024):
    # a fluted leaf or armour plate, four planes with a raised ridge
    o=mul(unit(d),width);m=mix(a,b,.36);rim=mul(unit(cross(sub(b,a),d)),thickness)
    for sign in (-1,1):
        for v in (-1,1):
            t=add(m,mul(o,sign));k=add(m,mul(rim,v))
            tri(a,t,k,rgb(c,.77));tri(t,b,k,c)
def write(pack):
    buf=bytearray(b'LM36')
    def put(fmt,*v):buf.extend(struct.pack('<'+fmt,*v))
    def label(t):put('B',len(t));buf.extend(t.encode('ascii'))
    put('H',len(models));total=0
    for name,bones,pts,tris in models:
        print(name,len(pts),len(tris),len(bones))
        total+=len(tris)
        assert len(pts)<65536 and len(bones)<64
        label(name);put('B',len(bones))
        for key,parent,p in bones:
            label(key);put('Bfff',parent,*p)
        put('ii',len(pts),len(tris))
        for v in pts:put('hhh',*v)
        for t in tris:put('HHHBBBBB',*t)
    data=gzip.compress(buf,compresslevel=7,mtime=0)
    (out/(pack+'.bytes')).write_bytes(data)
    print(pack,total,'triangles',len(data),'bytes')
    models.clear()

def knight(role,alt):
    model('herald'+str(role+alt*5))
    heavy=role==0; mage=role in (2,4)
    w=[.354,.276,.24,.254,.268][role]
    trim=gold if not alt else metal(0xc9dce6)
    cloth=silk(.67); fabric=dye(.76)
    # Body follows hips. Every joint is placed in the same bind space.
    bone('hips','root',(0,.88,0))
    lathe((0,0,0),[(.77,w*.75,.149),(.94,w*.69,.135),(1.04,w*.71,.14)],black)
    for k in range(3):
        y=.96+.057*k
        lathe((0,y,0),[(0,w*.74,.157),(.047,w*.69,.15)],trim if k==1 else jet,10)
    gem((0,1.02,.16),(.087,.084,.05),brass)
    gem((0,1.02,.199),(.043,.056,.03),light())
    bone('chest','hips',(0,1.08,0))
    lathe((0,0,0),[(1.05,w*.68,.138),(1.26,w*.9,.192),(1.43,w*1.04,.189),(1.49,w*.72,.143),(1.58,.116,.119)],midnight,10)
    for j in range(3):
        y=1.09+j*.106
        lathe((0,y,0),[(0,w*(.73+.11*j),.16+j*.016),(.025,w*(.79+.1*j),.177+j*.016),(.11,w*(.86+.11*j),.18+j*.017)],steel if (heavy and alt) else fabric)
    for s in [-1,1]:
        tube([(0,1.22,.215),(w*.76*s,1.42,.16),(w*s,1.49,0)],[.018,.046,.026],trim,5)
        for k in range(3):blade((w*.13*s,1.315+k*.065,.219),(s*(.18+.04*k),1.37+k*.07,.156),(0,1,0),.028,trim)
    gem((0,1.39,.222),(.097,.15,.046),trim)
    gem((0,1.39,.255),(.062,.102,.049),soul())
    lathe((0,1.48,0),[(0,.195,.181),(.11,.246,.191),(.152,.192,.148)],cloth,9)
    lathe((0,1.57,0),[(0,.245,.201),(.028,.231,.187)],trim,9)
    # Layered embossed cuirass, paired buckles, and a distinct chased crest for each order.
    for side in (-1,1):
        for j in range(5):
            xx=side*(.064+j*.032)
            if abs(xx)>.90*w:continue
            y=1.214+.021*j
            tube([(xx,y,.211),(xx,y+.059,.218),(xx*1.14,y+.113,.203)],
                 [.008,.011,.007],brass,5)
        for j in range(3):
            xx=side*(.069+.052*j)
            ell((xx,1.103,.174-.011*j),(.012,.012,.014),trim,8,4)
        clasp=(side*w*.67,1.511,.152)
        gem(clasp,(.034,.046,.023),trim,9)
        gem(add(clasp,(0,0,.020)),(.017,.024,.012),light(),8)
    for j in range(5):
        a=(j/5)*tau+role*.21+alt*.37
        jewel=(.118*cos(a),1.39+.159*sin(a),.228)
        p0=(.086*cos(a),1.39+.122*sin(a),.253)
        rod(p0,jewel,.009,steel,5)
        ell(jewel,(.012,.013,.012),soul(),6,3)
    # Swept cloak with a two-colour hem, pleats and a raised collar.
    bone('cape','chest',(0,1.49,-.13))
    steps=24;rows=[]
    for j,(y,depth,r) in enumerate([(1.56,.135,.19),(1.26,.23,.29),(.83,.372,.335),(.33 if mage else .58,.53,.42),(.28 if mage else .53,.55,.42)]):
        row=[]
        for i in range(steps+1):
            t=(i/steps)*2-1
            row.append((r*t,y+(.107*t*t+.036*cos(tau*2.7*t) if j>=3 else 0),-depth+.115*t*t-.021*cos(tau*2.7*t)))
        if rows:
            for i in range(steps):
                quad(rows[-1][i],rows[-1][i+1],row[i+1],row[i],trim if j==4 or i in (0,steps-1) else (cloth if i in (11,12) else dye(.59)))
        rows.append(row)
    for s in [-1,1]:
        blade((s*.105,1.48,-.223),(s*.058,.755,-.455),(1,.1,0),.055,trim)
    bone('head','chest',(0,1.57,0))
    # Recessed segmented visor, brass hinge caps and collar tubing.
    for side in (-1,1):
        for i in range(4):
            x=side*(.065+.022*i);z=.189-.013*i
            rod((x,1.646+i*.014,z),(x,1.681+i*.014,z-.013),.006,jet,6)
            ell((x,1.682+i*.014,z-.013),(.008,.010,.008),trim,5,3)
        tube([(side*.101,1.562,.04),(side*.172,1.654,.072),(side*.189,1.775,.049)],
             [.019,.016,.018],steel,9)
        ell((side*.179,1.753,.095),(.028,.033,.026),brass,10,5)
    # A recessed luminous visor between beveled cheek plates.
    ell((0,1.762,.012),(.185,.222,.189),jet,10,7)
    lathe((0,1.755,0),[(.022,.19,.207),(.098,.191,.19),(.204,.116,.102),(.25,0,0)],trim if heavy else midnight,10)
    for s in (-1,1):
        blade((s*.014,1.752,.203),(s*.155,1.797,.138),(0,1,0),.021,light(),.012)
        blade((s*.009,1.804,.224),(s*.212,1.871,.07),(0,1,0),.029,trim)
        blade((s*.167,1.817,.133),(s*.10,1.535,.122),(1,0,-s*.55),.061,trim,.035)
        blade((s*.172,1.765,.138),(s*.077,1.605,.172),(1,0,0),.038,midnight)
        if role==0:
            tube([(s*.137,1.832,.006),(s*.274,1.9,-.045),(s*.329,2.067,-.092),(s*(.31 if alt else .417),2.21,-.205)],[.091,.084,.048,0],trim,7)
        if role==1:
            for j in range(3):
                blade((s*.142,1.757+j*.068,-.052),(s*(.25+.026*j),1.838+j*.119,-.503+.033*j),(0,1,0),.091,silk(1-.17*j),.037)
        if role==2:
            for j in range(3):
                blade((s*.092,1.82,-.10),(s*(.095+j*.136),2.23-j*.094,-.158),(1,0,0),.066,trim if j!=1 else soul())
        if role==3:
            blade((s*.136,1.785,.083),(s*.268,2.074,-.261),(0,1,0),.072,fabric)
        if role==4:
            for j in range(3):
                blade((s*.11,1.73+.073*j,-.107),(s*(.356+.067*j),1.75+j*.116,-.148),(0,1,0),.072,ivory)
    blade((0,1.746,.216),(0,2.075,.078),(1,0,0),.062,trim)
    gem((0,1.881,.2),(.045,.07,.027),soul())
    if (role in [0,1,3]) != bool(alt):
        for i in (-1,0,1):
            tube([(0,1.929,0),(i*.054,2.128,-.116),(i*.081,2.159,-.317),(i*.108,2.04,-.535),(i*.135,1.84,-.64)],[.054,.064,.08,.056,0],silk(1-.16*abs(i)),6)
    else:
        ring((0,1.89,-.298),.411,.033,trim,28,True)
        for i in range(-4,5):
            a=i*.334;d=sin(a);h=cos(a)
            spike((d*.387,1.89+.387*h,-.3),(d*.516,1.89+.516*h,-.3),.038,soul(.97))
    for k,s in enumerate((-1,1)):
        sx=w*1.03*s
        # articulated arms and overlapping pauldrons
        bone('arm'+str(k),'chest',(sx,1.443,0))
        shoulder=.198 if heavy else (.155 if role==1 else .131)
        rod((sx,1.46,0),(sx*1.15,1.10,.026),.109 if heavy else .08,jet,7,.073)
        for j in range(2 if not heavy else 3):
            r=shoulder*(1-.12*j)
            y=1.448-.078*j
            lathe((sx*(1.12-.04*j),y,0),[(-.052,r,r),(-.025,r*1.05,r*1.02),(.072,.87*r,r*.82),(.149,.39*r,.46*r)],midnight if j else fabric,7)
            lathe((sx*(1.12-.04*j),y,0),[(-.058,r+.009,r+.008),(-.029,1.07*r,r*1.03)],trim,7)
        for j in range(3 if heavy or mage else 2):
            blade((sx*1.05,1.416,-j*.047),(sx+s*(.162+j*.047),1.587+j*.064,-.074-j*.087),(0,0,1),.093,trim if j==0 else silk(.94-j*.09),.056)
        bone('hand'+str(k),'arm'+str(k),(sx*1.15,1.10,.026))
        a=(sx*1.15,1.10,.026);b=(sx*1.07,.845,.211)
        rod(a,b,.116,midnight,7,.077)
        for j in (0,.29,.8):rod(mix(a,b,j),mix(a,b,j+.087),.12-.032*j,trim,7)
        ell(b,(.089,.101,.101),jet,7,4)
        for j in range(3):rod(add(b,(-s*.051,.023,.052-.047*j)),add(b,(-s*.022,-.073,.089-.045*j)),.027,steel,4)
        gem(add(b,(s*.078,-.01,0)),(.029,.063,.051),light())
        if k==1 and role==0:
            # layered kite-shaped ward
            for z,c,t in [(.287,trim,1),(.307,fabric,.88),(.322,midnight,.64)]:
                blade((b[0],1.27,z),(b[0],.384,z),(1,0,0),.34*t,c,.106)
            gem((b[0],.93,.428),(.096,.196,.059),soul())
        elif k==1 and role in (2,4):
            q=add(b,(0,0,.25));ring(q,.203,.022,trim,18,True);gem(q,(.095,.148,.098),soul())
            for j in range(6):
                a0=j*tau/6;gem(add(q,(.214*sin(a0),.214*cos(a0),0)),(.029,.054,.03),light())
        elif role in (1,3):
            for j in range(2+alt):
                blade(add(b,(s*.04,.07*j,0)),add(b,(s*(.121+j*.061),-.086+.064*j,.366+.061*j)),(0,1,0),.041,trim if j==0 else soul())
        # tassets, articulated knees, sabatons
        x=.144*s
        bone('thigh'+str(k),'hips',(x,.866,0))
        rod((x,.881,0),(x*1.19,.483,.068),.132,black,8,.089)
        for j in range(3):
            y=.771-j*.088
            lathe((x*1.14,y,0),[(0,.139,.149),(.041,.136,.154),(.126,.118,.141)],fabric if j%2==0 else midnight)
            lathe((x*1.14,y,0),[(0,.142,.154),(.018,.144,.157)],trim)
        bone('shin'+str(k),'thigh'+str(k),(x*1.19,.483,.068))
        lathe((x*1.21,0,0),[(.096,.098,.116),(.25,.095,.102),(.412,.124,.143),(.49,.099,.098)],midnight,7)
        gem((x*1.2,.46,.13),(.103,.13,.073),trim)
        blade((x*1.2,.431,.153),(x*1.2,.1,.132),(1,0,0),.055,steel)
        lathe((x*1.22,0,.078),[(.02,.126,.188),(.088,.13,.194),(.183,.091,.114,0,-.05)],jet,8)
        lathe((x*1.22,.05,.08),[(0,.129,.19),(.023,.132,.197)],brass,8)
    bone('sigil','chest',(0,1.613,-.27))
    if mage or role==3:
        for i in range(4):
            a=i*pi/2
            gem((.47*sin(a),1.613+.47*cos(a),-.271),(.057,.101,.051),soul())
    else:
        gem((0,1.613,-.27),(.082,.097,.06),soul())

for alt in (0,1):
    for role in range(5):knight(role,alt)
    write('Orders'+str(alt))

def dragon():
    model('dragon')
    ruby=0x9b3631;shade=0x512638;scale=metal(0x612c39);copper=metal(0xcd6936)
    fire=glow(0xff7c18);hot=glow(0xffe6a1)
    bone('body','root',(0,1.15,0))
    tube([(0,1,-1.47),(0,1.35,-.84),(0,1.45,-.06),(0,1.63,.43),(0,1.98,.65)],[.31,.682,.85,.67,.462],ruby,13)
    for i in range(7):
        y=1.19+i*.142;z=.395+.72*sin(.36+i*.215)
        blade((0,y+.275,z-.068),(0,y-.212,z+.061),(1,0,0),.49-i*.027,copper if i%2 else brass,.121)
        for s in (-1,1):
            blade((s*.41,y+.221,z-.23),(s*.039,y-.105,z+.063),(0,1,0),.115,copper,.086)
    # Raised overlapping scales along the dorsal ridge and outer flanks.
    for side in (-1,1):
        for row in range(5):
            for col in range(8):
                t=(col+.20*(row%2))/8
                z=-1.24+1.79*t
                x=side*(.246+.092*row)*(.59+.41*sin(pi*t*.8))
                y=1.30+.68*sin(t*pi*.74)-row*.096
                a=(x,y,z+.124);b=(x+side*.046,y-.084,z-.126)
                blade(a,b,(1,.12,0),.065+.008*sin(col),copper if row==1 and col%3==0 else scale,.034)
    for j in range(9):
        x=j/8
        spike((0,1.43+.64*sin(x*pi*.79),-1.11+1.57*x),(0,1.87+.975*sin(x*pi*.816),-1.565+1.57*x),.122+x*.061,brass)
    bone('neck','body',(0,1.92,.56))
    tube([(0,1.73,.65),(0,2.21,.677),(0,2.65,.62),(0,2.971,1.074)],[.535,.466,.39,.39],scale,11)
    for j in range(5):
        h=2.06+j*.155
        blade((0,h+.179,1.134),(0,h-.136,1.176),(1,0,0),.326-j*.017,copper,.079)
        for s in (-1,1):
            blade((s*.19,h+.13,.93),(s*.642,h+.338,.097),(0,1,0),.202,ruby if j%2 else brass,.095)
    bone('head','neck',(0,2.867,.916))
    tube([(0,2.947,.744),(0,3.019,1.216),(0,2.917,1.569),(0,2.847,2.035),(0,2.872,2.182)],[.342,.516,.346,.281,.197],ruby,10,.68)
    for s in (-1,1):
        tube([(s*.204,3.159,1.295),(s*.377,3.421,.935),(s*.529,3.495,.428),(s*.68,3.771,-.013),(s*.73,4,.012)],[.182,.16,.086,.061,0],gold,8)
        blade((s*.12,3.053,1.727),(s*.743,3.293,.76),(0,1,0),.151,copper,.114)
        blade((s*.209,2.988,1.697),(s*.509,3.087,1.346),(0,1,0),.079,hot,.065)
        gem((s*.329,3.047,1.566),(.029,.073,.021),black)
        ell((s*.154,2.968,2.068),(.074,.042,.084),shade,6,3)
        for j in range(4):
            blade((s*.206,2.97-j*.067,1.539),(s*(.87-j*.048),3.141-j*.157,.674),(0,1,0),.157,scale if j%2 else ruby,.119)
        for j in range(6):
            spike((s*(.279-j*.017),2.774,1.516+j*.115),(s*(.298-j*.022),2.611+(j%3)*.039,1.56+j*.115),.052,ivory)
    blade((0,2.937,2.14),(0,3.473,1.005),(1,0,0),.133,copper,.093)
    gem((0,3.259,1.469),(.069,.082,.046),fire)
    bone('jaw','head',(0,2.675,1.163))
    tube([(0,2.713,1.215),(0,2.536,1.642),(0,2.607,2.119)],[.294,.282,.18],brass,8,.411)
    tube([(0,2.776,1.231),(0,2.643,1.617),(0,2.693,2.037)],[.227,.219,.124],fire,7,.31)
    for s in (-1,1):
        for j in range(5):spike((s*(.227-j*.013),2.589,1.614+j*.098),(s*.228,2.692+j*.019,1.651+j*.117),.036,ivory)
    for k,s in enumerate((-1,1)):
        use('body')
        for j in range(4):
            z=-1.05+j*.391
            blade((s*.619,1.65,z+.406),(s*.935,1.183,z-.096),(0,.1,1),.333,scale,.123)
        for j,z in enumerate([-.657,.486]):
            p=(s*(.432+.102*j),1.422,z)
            bone('leg'+str(k*2+j),'body',p)
            tube([p,(s*(1.027-.188*j),.842,z+.266),(s*(.82+.066*j),.351,z-.028),(s*.91,.184,z+.372)],[.369,.305,.137,.194],scale,9)
            ell((s*.91,.177,z+.407),(.285,.147,.326),ruby,9,4)
            for i in range(3):
                x=s*.91+.152*(i-1)
                tube([(x,.22,z+.491),(x,.174,z+.717),(x+.046*(i-1),.047,z+.908)],[.1,.064,0],ivory)
        # Wing membrane fans between articulated fingers. Each panel is cambered.
        arm=(s*.516,1.972,-.24)
        wrist=(s*1.697,3.236,-.424)
        bone('wing'+str(k),'body',arm)
        tube([arm,(s*.968,2.334,-.966),wrist],[.216,.168,.12],copper,9)
        spike(wrist,(s*1.734,3.82,-.342),.096,gold)
        fingers=[(s*3.913,3.94,-1.247),(s*3.767,2.817,-1.962),(s*3.177,1.954,-2.496),(s*2.081,1.224,-2.739),(s*.534,.914,-1.314)]
        for j,tip in enumerate(fingers):
            mid=add(mix(wrist,tip,.53),(s*.241,.186,.06))
            tube([wrist,mid,tip],[.118 if j==0 else .069,.078 if j==0 else .044,.017],copper if j==0 else brass,6)
            if j<4:
                nextTip=fingers[j+1]
                for k in range(1,4):
                    f=k*.205
                    anchor=add(mix(wrist,mid,f*1.67),(0,.047,-.012))
                    point=add(mix(wrist,mix(tip,nextTip,.53),f+.20),(s*.14,.143,.05))
                    end=add(mix(wrist,nextTip,f+.06),(s*.13,.141,.04))
                    tube([anchor,point,end],[.015,.014,.006],rgb(0x9b4838),7)
            spike(tip,add(tip,(s*.244,.14 if not j else -.211,-.157)),.047,gold)
        for j,(a,b) in enumerate(zip(fingers,fingers[1:])):
            prev=None
            for u in range(7):
                t=u/6
                edge=mix(mix(a,b,t),wrist,.14*sin(pi*t))
                row=[]
                for v in range(6):
                    r=v/5
                    row.append(add(mix(wrist,edge,r),(s*.235*sin(pi*r),.182*sin(pi*r),(.065+.13*sin(pi*t))*sin(pi*r))))
                if prev:
                    for m in range(5):
                        quad(prev[m],row[m],row[m+1],prev[m+1],rgb(0xd84427 if m<4 else 0xff8437,1-.48*m/5+.12*sin(pi*t),2 if m==4 and j<2 and u in (2,3,4) else 0))
                prev=row
        tri(arm,wrist,fingers[-1],shade)
    path=[(0,1.21,-.974),(-.231,.884,-1.73),(-.294,.662,-2.455),(.334,.426,-3.117),(1.344,.307,-3.471),(2.393,.36,-3.226),(3.036,.478,-2.74),(3.258,.932,-2.134)]
    for j,(a,b) in enumerate(zip(path,path[1:])):
        bone('tail'+str(j),'body' if j==0 else 'tail'+str(j-1),a)
        r=.401-j*.046
        rod(a,b,r,ruby,8,r-.042)
        spike(add(a,(0,.56*r,0)),add(a,(0,r*2,-.234)),r*.48,gold)
        if j==6:gem(b,(.145,.322,.127),fire)
dragon()
def deep():
    model('abyss')
    armor=metal(0x563981);val=0x2a2049;flesh=0x70416f;bonecol=metal(0xc29bdc)
    core=glow(0xef78ff);eye=glow(0xffdd85)
    bone('body','root',(0,.533,0))
    tube([(0,.08,0),(0,.69,-.21),(-.217,1.528,-.26),(.087,2.322,-.031),(0,2.735,.223)],[1.37,1.064,.764,.89,.788],val,15)
    for s in (-1,1):
        for j in range(6):
            y=.24+j*.329
            blade((s*.079,y+.12,.848),(s*(1.026+.087*j),y+.591,-.311),(0,1,0),.367,armor,.143)
            blade((s*.109,y+.16,.897),(s*(.941+.081*j),y+.562,-.224),(0,1,0),.052,core,.036)
            spike((s*.861,y+.1,.061),(s*(1.521+.124*j),y+.612,-.616),.153,bonecol)
    bone('head','body',(0,2.513,.147))
    ell((0,2.88,.275),(1.015,.989,.889),armor,13,9)
    for s in (-1,1):
        for j in range(4):
            tube([(s*(.21+j*.182),3.082,.514),(s*(.422+j*.263),3.644,.182),(s*(.339+j*.39),4.56-j*.352,-.039),(s*(.143+j*.552),4.991-j*.429,-.375)],[.206,.142,.072,0],bonecol if j%2 else armor,7)
            blade((s*.131,3.341,.73),(s*(.43+.4*j),4.616-j*.415,-.071),(0,0,1),.113,core)
        for j in range(3):
            p=(s*(.481+j*.158),3.263-.208*j,1.046-.136*j)
            ell(p,(.152,.174,.129),val,8)
            ell(add(p,(0,.014,.078)),(.122,.09,.071),eye,7)
            gem(add(p,(0,.013,.147)),(.031,.076,.02),black)
        blade((s*.114,3.38,.979),(s*1.292,3.037,.739),(0,1,0),.155,armor,.145)
        tube([(s*.55,2.707,.786),(s*.746,2.379,1.435),(s*.893,1.923,1.587),(s*.773,1.195,1.414)],[.231,.174,.128,0],bonecol,7)
    for r,m in [(.569,val),(.478,core),(.389,val)]:
        ell((0,2.562,1.147+.28*(.57-r)),(r,r*1.165,.094),m,16,5)
    for j in range(16):
        a=j*tau/16
        spike((.46*sin(a),2.562+.569*cos(a),1.249),(.342*sin(a),2.562+.254*cos(a),1.512),.077,ivory,6)
    gem((0,2.562,1.277),(.195,.307,.194),core)
    gem((0,3.527,.962),(.136,.316,.114),eye)
    for j in range(8):
        a=(j+.5)*tau/8
        r=[.641,1.416,2.085,2.577,2.687,2.337,1.94]
        h=[.39,.364,.191,.431,1.209,1.612,1.393]
        points=[circle(0,h[k]*(1.06+.317*cos(a+.77)),0,r[k],a+.119*k) for k in range(len(r))]
        for k in range(3):
            bone('arm'+str(j)+'_'+str(k),'body' if k==0 else 'arm'+str(j)+'_'+str(k-1),points[k*2])
            p=points[k*2:k*2+3];size=.369-.099*k
            tube(p,[size,size-.041,size-.087 if k<2 else 0],armor,8)
            for m in range(2):
                q=mix(p[m],p[m+1],.32)
                ell(add(q,(0,size*.807,0)),(size*.331,size*.201,size*.474),core,6,3)
            if k==2:spike(p[1],add(p[2],(-.26*sin(a),.31,-.26*cos(a))),.092,bonecol)
deep()
write('Guardians')

# Basalt ruins, luminous water, painted highland vegetation and stone inlay.
slate=0x465269;granite=0x3e4255;deepgrey=0x1d263a;marble=0x818994
ocean=rgb(0x23506b,1,7)
def pine(p,h,style=0):
    x,y,z=p
    trunk=U(.066,.121)*h
    peak=(x+U(-.117,.117)*h,y+h,z+U(-.097,.097)*h)
    rod(p,peak,trunk,0x382e3b,5,.018)
    shade=[0x246362,0x204843,0x416967,0x663344,0x304366][style]
    for j in range(3):
        at=mix(p,peak,.195+.196*j)
        h1=h*(.41-.037*j)
        r=h*(.298-.047*j)
        rim=disk(at,r,r*.81,6,j*.798)
        rim=[add(q,(0,U(-.075,.096)*h,0)) for q in rim]
        for i in range(len(rim)):
            tri(rim[i-1],rim[i],mix(p,peak,.692+.149*j),rgb(shade,(.736+.227*j)*U(.78,1.235),8))
            tri(rim[i],rim[i-1],add(at,(0,-.021*h,0)),rgb(shade,.506,8))
def crag(p,w,h,c=slate,steps=6):
    a=U(0,pi)
    dx=w*U(-.441,.441);dz=w*U(-.381,.381)
    r=U(.52,1.03)
    lathe(p,[(0,w,w*r),(.72*h,w*.916,.821*w*r,.44*dx,.465*dz),(.906*h,w*.71,w*.672*r,dx,dz),(h,w*.42,w*.377*r,dx,dz)],rgb(c,U(.78,1.19)),steps,a)
def tuft(p,h,c):
    for k in range(5):
        a=k*tau/5+U(-.25,.25)
        tip=add(p,(sin(a)*.577*h,h*U(.45,1.13),cos(a)*.577*h))
        tri(circle(p[0],p[1],p[2],.17*h,a+.88),circle(*p,.17*h,a-.88),tip,rgb(c,U(.72,1.25),8))
def paving(r1,r2,a1,a2,y,c,x=0,z=0,depth=.104):
    mid=(a1+a2)*.5
    rim=[]
    for r,a in [(r1,a1),(r2,a1),(r2,a2),(r1,a2)]:
        rim.append(circle(x,y,z,r,a))
    center=circle(x,y,z,(r1+r2)*.5,mid)
    base=[add(t,(0,-depth,0)) for t in rim]
    lip=[add(t,(0,-.038,0)) for t in rim]
    surface=[mix(t,center,.068) for t in rim]
    strip(base,lip,rgb(c,.45));strip(lip,surface,rgb(c,.78));close(surface,c)
def sconce(p,h,v,c):
    x,y,z=p
    lathe(p,[(0,.45*v),(.137*h,.467*v),(.201*h,.255*v),(.8*h,.186*v),(.895*h,.401*v),(h,.469*v)],deepgrey,7)
    for k in (.138,.867):lathe((x,y+h*k,z),[(0,.361*v),(.072*h,.413*v)],gold,7)
    for i in range(4):
        a=(i+.5)*pi*.5
        spike(circle(x,y+.92*h,z,.364*v,a),circle(x,y+h+.562*v,z,.518*v,a),.077*v,brass)
    gem((x,y+h+.32*v,z),(.177*v,.47*v,.173*v),c,6)
def spire(p,r,h):
    x,y,z=p
    n=7
    lathe(p,[(0,r),(.092*h,r),(.13*h,.69*r),(.594*h,.566*r),(.66*h,.925*r),(.71*h,.886*r),(.79*h,.423*r),(h,0)],deepgrey,n)
    for i in range(n):
        a=i*tau/n
        rod(circle(x,y+.062*h,z,.817*r,a),circle(x,y+.688*h,z,.697*r,a),.153*r,granite,5)
        blade(circle(x,y+.225*h,z,.621*r,a+.41),circle(x,y+.572*h,z,.596*r,a+.41),(cos(a),0,-sin(a)),.135*r,glow(0xf9964d))
        spike(circle(x,y+.684*h,z,.727*r,a),circle(x,y+.892*h,z,.727*r,a),.131*r,brass)
    for t in [.63,.711,.846]:
        ring((x,y+t*h,z),r*(.936 if t<.8 else .389),.153*r,gold,14)
    gem((x,y+h,z),(.12*r,.37*r,.12*r),gold)
def crest(p,r,em):
    x,y,z=p
    for radius,w,c in [(.998,.013,brass),(.934,.009,em),(.746,.01,gold),(.485,.021,brass),(.39,.012,em)]:
        ring(p,r*radius,r*w,c,60)
    for i in range(16):
        a=tau*i/16
        end=.712 if i%2 else .884
        def at(d,u=0):return circle(x,y+.005,z,r*d,a+u)
        tri(at(.483,-.19),at(end),at(.483,.19),brass if i%2 else gold)
        tri(at(.496,-.112),at(end-.065),at(.496,.112),slate)
        tri(at(.994,-.038),at(.908),at(.994,.038),gold)
        if i%2==0:
            tri(at(.112,-.33),at(.387),at(.112,.33),em)
            tri(at(.739,-.031),at(.807),at(.739,.031),em)
        for z1 in (-.033,.056):
            quad(at(.78,.113+z1),at(.826,.118+z1),at(.838,.141+z1),at(.775,.139+z1),gold)
def bridge(p,yaw=pi/4):
    x,y,z=p
    for i in range(7):
        a=(i-3)*.755
        pos=add(p,(sin(yaw)*a,.14-.032*abs(i-3),cos(yaw)*a))
        prism(pos,(3.26,.347,.738),rgb(0x88776c,U(.85,1.09)),yaw,.037)
        for k in (-1,1):
            at=add(pos,(k*1.63*cos(yaw),.246,-k*1.63*sin(yaw)))
            prism(at,(.29,.57,.729),slate,yaw)
            if i in (0,6):sconce(at,.761,.58,glow(0xff9254))
def stadium():
    model('floor')
    # Ring of broken tiles above a deep moving basin
    lathe((0,0,0),[(-1.6,8.52),(-.376,8.031),(-.083,7.53)],deepgrey,64)
    for i in range(9):
        n=(i+1)*6
        for j in range(n):
            a=tau*(j+.41*(i%2))/n
            paving(.027+.854*i,.865+.854*i,a+.001,a+tau/n-.001,U(-.039,-.012),rgb(0x44566b if i not in (2,6) else 0x495768,U(.82,1.081)))
    crest((0,.002,0),3.124,soul(.72))
    for k in (3.381,5.863,6.392,7.181,7.263):
        ring((0,.012,0),k,.049 if k>6 else .032,brass if k!=7.263 else soul(.741),96)
    for i in range(72):
        a=tau*i/72
        tri(circle(0,.011,0,6.317,a-.018),circle(0,.011,0,6.001,a),circle(0,.011,0,6.317,a+.018),rgb(gold,.68))
        if i%6==0:
            for j in (-1,1):
                tri(circle(0,.017,0,6.33,a),circle(0,.017,0,6.675,a+j*.046),circle(0,.017,0,7.088,a),soul())
            tri(circle(0,.014,0,5.881,a-.035),circle(0,.014,0,5.326,a),circle(0,.014,0,5.881,a+.035),gold)
    for i in range(54):
        a=i*tau/54
        paving(7.655,8.51,a+.005,a+tau/54-.005,U(.044,.211),rgb(slate,U(.77,1.175)),depth=1.07)
        if i%3==0:
            sconce(circle(0,.055,0,8.011,a),.94,.76,soul() if i%2 else glow(0xffae5c))
        else:
            for j in range(4):
                t=a+U(-.081,.161)
                tuft(circle(0,.044,0,U(7.25,8.55),t),U(.31,.77),0x298572)
    lathe((0,-.701,0),[(-.21,26),(0,26)],ocean,48)
    model('sanctum')
    for s in (-1,1):
        for j in range(9):
            prism((s*(6.22+.666*j),-.247-.095*j,0),(1.2,.53,2.528),slate,0,.043)
        for j in range(7):
            prism((s*2.319,-.45+j*.25,8.94+.56*j),(3.621,.677,.571),rgb(granite,1+j*.061),0,.054)
    # Freestanding concentric astrolabe behind the dais
    for r,w,c in [(4.041,.411,granite),(3.79,.139,gold),(3.59,.055,soul()),(3.21,.107,brass),(2.825,.043,gold),(2.71,.066,soul(.54))]:
        ring((0,3.669,11.353),r,w,c,84,True)
    for i in range(24):
        a=tau*i/24
        def at(d):return (sin(a)*d,3.669+cos(a)*d,11.24)
        blade(at(3.265),at(4.451 if i%3 else 5.363),(cos(a),-sin(a),0),.154 if i%3 else .268,gold,.128)
        gem(at(3.605),(.102,.123,.123),soul())
    for s in (-1,1):
        spire((s*4.952,-1.144,10.91),.968,8.774)
        for j in range(7):
            p=(s*(6.3+1.336*j),-1.583,9.886-.156*j)
            h=U(4.592,7.983)
            spire(p,.671,h)
            if j<6:
                xx=p[0]
                tube([(xx,p[1]+h*.54,p[2]),(xx+s*.679,p[1]+h*.7,p[2]),(xx+1.333*s,p[1]+h*.529,p[2])],[.225,.158,.225],granite,5)
        for i in range(5):
            p=(s*(9.838+.7*i),-1,4.145-1.738*i)
            crag(p,1.494,U(2.64,4.235),granite)
            pine(add(p,(0,1.928,.4)),U(2.44,4.5),4 if i%2 else 1)
    for j in range(172):
        a=U(0,tau);r=U(11.98,25.17)
        if cos(a)<-.18:continue
        pos=circle(0,-1.6,0,r,a)
        crag(pos,U(.83,2.417),U(1.7,4.572),0x293449)
        pine(add(pos,(0,1.718,0)),U(2.41,7.744),rng.choice([0,2,4,1]))
    for j in range(40):
        a=U(-1.86,1.86)
        crag(circle(0,-3,0,U(27,39),a),U(3,8.0),U(7,19),0x303955)
    for j in range(32):
        a=U(-1.783,1.783)
        p=circle(0,-.62,0,U(8.871,10.07),a)
        height=U(.67,2.738)
        for i in range(4):
            q=add(p,(U(-.33,.33),0,U(-.42,.42)))
            t=add(q,(U(-.42,.42),U(.414,1.072)*height,U(-.32,.32)))
            tube([q,mix(q,t,.74),t],[.163,.153,0],silk(U(.62,1.045)) if i else soul(.816),5)
stadium()
write('Crown')

# These control points are shared by the march routes in the player.
paths=[
[(-16,-16),(-18,-12),(-18,10),(-17,14),(-14,17),(-10,18),(12,18),(16,16)],
[(-16,-16),(16,16)],
[(-16,-16),(-12,-18),(10,-18),(14,-17),(17,-14),(18,-10),(18,12),(16,16)]]
def river(t):return -t+sin(t*.342)*1.238
def valley():
    model('valley')
    prism((0,-1.7,0),(46,2.4,46),0x2d4551,b=.02)
    # river banks, channels, headlands
    for s in (-1,1):
        for j in range(48):
            x=j-24
            a=river(x)+s*2.7;b=river(x+1)+s*2.7
            t=24*s
            quad((x,-.074,a),(x+1,-.074,b),(x+1,-.074,t),(x,-.074,t),0x243f43)
            quad((x,-.074,a),(x+1,-.074,b),(x+1,-.551,b-s*.22),(x,-.551,a-s*.22),0x233349)
            if abs(x)>2 and abs(x)<15:
                crag((x,-.529,a),U(.375,.897),U(.481,.887),slate)
                tuft((x,-.25,a-s*.56),.816,0x459788)
    for j in range(60):
        x=j-30
        def p(x,t):return (x,-.269,river(x)+t)
        quad(p(x,-2.824),p(x+1,-2.824),p(x+1,2.824),p(x,2.824),ocean)
    for path in paths:
        for (x,z),(u,v) in zip(path,path[1:]):
            a=atan2(u-x,v-z);l=hypot(u-x,v-z)
            n=round(l/.96)
            for i in range(n):
                base=mix((x,-.142,z),(u,-.142,v),(i+.5)/n)
                if abs(base[2]-river(base[0]))<2.86:continue
                for j in (-1,0,1):
                    q=add(base,(cos(a)*j*.951,.007*abs(j),-sin(a)*j*.951))
                    prism(q,(.965,.253,l/n+.017),rgb(0x7d8074 if j else 0x9c917b,U(.78,1.121)),a,.044)
                for s in (-1,1):
                    q=add(base,(cos(a)*1.579*s,.043,-sin(a)*1.579*s))
                    prism(q,(.308,.29,l/n+.021),rgb(0x68675d,U(.73,1.189)),a)
                    if i%4==0:tuft(add(q,(0,.153,0)),U(.35,.52),0x74a971)
    bridge((0,0,0))
    bridge((-15.64,0,15.64),pi*.25)
    bridge((15.64,0,-15.64),pi*.25)
    for s in (-1,1):
        base=(s*16,-.12,s*16)
        lathe(base,[(-.473,4.36),(.142,4.217),(.345,3.717)],slate,32)
        crest((base[0],.235,base[2]),3.568,glow(0xfe7759 if s>0 else 0x4feeff))
        for j in range(3):
            a=s*pi*.5+pi*.25*(j*s)+(pi*.91 if s==-1 else 0)
            q=circle(base[0],0,base[2],3.934,pi*.25+(j-1)*.551+(pi if s<0 else 0))
            spire(q,.64,3.598-j*.335)
        x,z=7.433*s,-7.433*s
        lathe((x,0,z),[(-.5,2.423),(.08,2.408),(.178,2.076)],slate,30)
        ring((x,.197,z),1.811,.11,glow(0xff9a42 if s>0 else 0xbd71f3),32)
        crest((x,.191,z),1.698,gold)
        for i in range(9):
            a=pi*.75+.348*(i-4)+(pi if s<0 else 0)
            q=circle(x,-.34,z,2.453,a)
            crag(q,.626,U(.875,1.838),granite)
        for j in range(7):
            a=(j-3)*.131
            p=circle(base[0],-.531,base[2],5.864,pi*.28+a+(pi if s<0 else 0))
            crag(p,.976,U(1.896,3.141),granite)
    model('forest')
    for s in (-1,1):
        for mult in (-1,1):
            # Curved groves with clear traversable channels in between
            for x0,z0,L,dx,dz in [(-12,-7,7,.21,1.115),(-13,6,6,.22,1.109),(-7,1,5,1.037,.596),(-7,-12.5,8,1.065,.205),(6,-13,6,1.246,.048),(0,-7,5,.754,.961)]:
                if mult==1:continue
                for j in range(L):
                    x=(x0+dx*j)*s;z=(z0+dz*j)*s
                    if abs(x-z)<3.5 or abs(z-river(x))<3.36 or min(hypot(x-k*7.433,z+k*7.433) for k in (-1,1))<3.317:continue
                    h=U(.779,1.441)
                    crag((x,-.237,z),U(.998,1.491),h,0x414953)
                    for n in range(3):
                        q=(x+U(-.747,.747),h*.61,z+U(-.704,.704))
                        pine(q,U(1.348,3.181),rng.choice([0,1,2,4,0]))
                    for n in range(4):tuft((x+U(-1.3,1.3),.19,z+U(-1.29,1.29)),U(.39,.96),0x468766)
    for i in range(355):
        x,z=U(-16,16),U(-16,16)
        if abs(x-z)<2.887 or abs(z-river(x))<2.99 or min(hypot(x-k*7.433,z+k*7.433) for k in (-1,1))<3:continue
        tuft((x,-.08,z),U(.164,.689),rng.choice([0x627445,0x418572,0x8b7b47]))
        if i%6==0:gem((x,.22,z),(.089,.197,.082),glow(0xfcaf53 if i%2 else 0x46dfeb))
    for k in range(4):
        for i in range(25):
            a=k*.5*pi
            q=(sin(a)*22.5+cos(a)*(i-12)*1.85,-.982,cos(a)*22.5-sin(a)*(i-12)*1.85)
            h=U(1.253,3.008);crag(q,U(1.225,2.14),h,granite)
            for j in range(3):
                pine(add(q,(U(-1.209,1.209),h*.61,U(-1.255,1.255))),U(1.63,4.032),rng.choice([1,4,0,2]))
            if i%5==1:spire(q,1,U(3.2,6.1))
    model('tower')
    lathe((0,0,0),[(-.21,.974),(.19,.984),(.288,.677),(.463,.734),(.681,.468),(1.859,.389),(2.07,.749),(2.335,.747)],slate,8)
    for y,r in [(.29,.773),(.65,.537),(1.852,.524),(2.178,.827)]:
        lathe((0,y,0),[(0,r),(.092,r)],gold,8)
    for i in range(6):
        a=tau*i/6
        blade(circle(0,.271,0,.597,a),circle(0,1.966,0,.513,a),(cos(a),0,-sin(a)),.221,midnight,.136)
        blade(circle(0,.731,0,.68,a),circle(0,1.766,0,.603,a),(cos(a),0,-sin(a)),.064,light(),.031)
        spike(circle(0,2.138,0,.659,a),circle(0,3.284,0,.631,a+.42),.182,gold)
    gem((0,2.875,0),(.422,.855,.422),light(),6)
    model('sanctuary')
    lathe((0,0,0),[(.174,2),(.441,1.86),(.563,1.273),(.796,1.217)],granite,12)
    for i in range(8):
        a=tau*i/8
        blade(circle(0,.442,0,1.426,a),circle(0,2.186,0,1.308,a+.417),(cos(a),0,-sin(a)),.35,gold,.188)
    gem((0,2.4,0),(.826,1.77,.826),light(),8)
    for y in (1,1.206,2.689):ring((0,y,0),1.122,.086,gold,32)
    model('wisp')
    lathe((0,0,0),[(0,.261),(.156,.205),(.476,.165),(.61,0)],dye(.83),6)
    gem((0,.55,.055),(.172,.198,.184),gold,5)
    gem((0,.581,.201),(.1,.085,.054),light())
    for s in (-1,1):blade((.12*s,.13,0),(.299*s,.514,-.27),(0,1,0),.105,steel)
valley()
write('Lowlands')
