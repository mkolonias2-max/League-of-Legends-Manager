"""Paint the tactical map from the original Unity terrain, in map coordinates."""
from pathlib import Path
from math import sqrt
import gzip, io, struct
from PIL import Image, ImageDraw, ImageFilter

root=Path(__file__).resolve().parents[1]/'Unity/Assets/Resources'
N=1024
def xy(v):
    x,y,z=v
    return ((x+20)*N/40,(20-z)*N/40)
def get(f,fmt):
    return struct.unpack('<'+fmt,f.read(struct.calcsize('<'+fmt)))
def name(f):
    return f.read(get(f,'B')[0]).decode('ascii')
def load():
    with gzip.open(root/'Lowlands.bytes') as f:
        assert f.read(4)==b'LM36'
        for _ in range(get(f,'H')[0]):
            key=name(f)
            for _ in range(get(f,'B')[0]):
                name(f);get(f,'Bfff')
            count,nt=get(f,'ii')
            points=[tuple(x/512 for x in get(f,'hhh')) for _ in range(count)]
            tris=[]
            for _ in range(nt):
                a,b,c,r,g,bb,tag,_=get(f,'HHHBBBBB')
                if key in ('valley','forest'):
                    tris.append((points[a],points[b],points[c],(r,g,bb),tag&127))
            yield from tris
triangles=sorted(load(),key=lambda t:sum(p[1] for p in t[:3]))
canvas=Image.new('RGB',(N,N),(17,26,34))
d=ImageDraw.Draw(canvas)
for a,b,c,col,tag in triangles:
    v=tuple(b[i]-a[i] for i in range(3)); w=tuple(c[i]-a[i] for i in range(3))
    nn=tuple(v[(i+1)%3]*w[(i+2)%3]-v[(i+2)%3]*w[(i+1)%3] for i in range(3))
    length=sqrt(sum(k*k for k in nn))
    if length==0: continue
    sign=1 if nn[1]>=0 else -1
    nx,ny,nz=(k*sign/length for k in nn)
    lighting=.75+.35*max(0,-.52*nx+.78*ny+.35*nz)
    height=(a[1]+b[1]+c[1])/3
    if tag==7:
        col=(28,81,114);lighting=.88+.16*nx
    elif tag in (2,4,6):
        lighting=1.19
    else:
        lighting+=min(.14,max(0,height)*.031)
    rgb=tuple(max(0,min(255,round(k*lighting+(i==2)*8))) for i,k in enumerate(col))
    d.polygon([xy(a),xy(b),xy(c)],fill=rgb)
# A restrained color grade keeps small live markers readable.
canvas=Image.blend(canvas,Image.new('RGB',(N,N),(20,41,52)),.14)
canvas=canvas.filter(ImageFilter.UnsharpMask(radius=1,percent=85,threshold=3))
canvas.quantize(colors=256,method=Image.Quantize.FASTOCTREE).save(root/'LeagueRiftMap.png',optimize=True)
