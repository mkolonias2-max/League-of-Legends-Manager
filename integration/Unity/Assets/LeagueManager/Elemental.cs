using System.Collections.Generic;
using UnityEngine;
using static UnityEngine.Mathf;

namespace LeagueManager
{
    // Geometry is repopulated in two persistent buffers. No particle GameObjects,
    // physics, per-frame materials or coroutines to accumulate on Android.
    internal sealed class LightBatch
    {
        readonly List<Vector3> pos = new List<Vector3>(8192);
        readonly List<Vector2> uv = new List<Vector2>(8192);
        readonly List<Color32> col = new List<Color32>(8192);
        readonly List<int> tris = new List<int>(12288);
        readonly Mesh mesh;
        public LightBatch(WorldArt art,Transform parent,string name)
        {
            var obj=WorldArt.Node(name,parent).gameObject;
            mesh=art.NewMesh(name); mesh.MarkDynamic();
            obj.AddComponent<MeshFilter>().sharedMesh=mesh;
            var rend=obj.AddComponent<MeshRenderer>();
            rend.sharedMaterial=art.Surface(name);
            rend.shadowCastingMode=UnityEngine.Rendering.ShadowCastingMode.Off;
            rend.receiveShadows=false;
        }

        public void Quad(Vector3 a,Vector3 b,Vector3 c,Vector3 d,Color ca, Color cb, bool round=false)
        {
            int n=pos.Count;
            if (n>64000 || (ca.a<=0 && cb.a<=0)) return;
            pos.Add(a);pos.Add(b);pos.Add(c);pos.Add(d);
            col.Add(ca);col.Add(ca);col.Add(cb);col.Add(cb);
            float k=round?1:0;
            uv.Add(new Vector2(-k,-k));uv.Add(new Vector2(k,-k));uv.Add(new Vector2(k,k));uv.Add(new Vector2(-k,k));
            tris.Add(n);tris.Add(n+1);tris.Add(n+2); tris.Add(n);tris.Add(n+2);tris.Add(n+3);
        }

        public void Flush()
        {
            mesh.Clear();
            if (pos.Count==0) return;
            mesh.SetVertices(pos);mesh.SetColors(col);mesh.SetUVs(0,uv);mesh.SetTriangles(tris,0,false);
            mesh.bounds=new Bounds(Vector3.zero,Vector3.one*160);
            pos.Clear();col.Clear();uv.Clear();tris.Clear();
        }
    }

    internal sealed class Elemental
    {
        readonly LightBatch light, shade;
        Vector3 right, up, eye, lens;
        float time, power;
        static readonly Vector3 Y=Vector3.up;
        static readonly Color pearl=new Color(.94f,.99f,1);
        static Color Opacity(Color c,float a) { c.a=Clamp01(a); return c; }
        static Vector3 Orbit(float a,float r) => new Vector3(Cos(a)*r,0,Sin(a)*r);
        static float Noise(int n)
        {
            uint x=unchecked((uint)(n*747796405+2891336453L));
            x=((x >> (int)((x>>28)+4))^x)*277803737u;
            return ((x>>22)^x)%8192/8191f;
        }
        public static Color Hue(string kind)
        {
            switch(kind)
            {
                case "fire": return new Color(1,.242f,.034f);
                case "ice": return new Color(.22f,.874f,1);
                case "beam": return new Color(1,.181f,.493f);
                case "storm": return new Color(.479f,.576f,1);
                case "void": return new Color(.724f,.214f,1);
                case "tide": return new Color(.092f,.467f,1);
                case "heal": return new Color(.24f,1,.62f);
                case "bloom": return new Color(.59f,.959f,.176f);
                case "sun": case "smite": return new Color(1,.678f,.118f);
                case "star": return new Color(.99f,.584f,.943f);
                case "wind": return new Color(.394f,1,.826f);
                case "volley": return new Color(.99f,.487f,.124f);
                case "guard": return new Color(.413f,.774f,1);
                default: return new Color(1,.85f,.533f);
            }
        }

        public Elemental(WorldArt art,Transform host)
        {
            light=new LightBatch(art,host,"Embers"); shade=new LightBatch(art,host,"Shade");
        }
        public void Begin(Transform view,float t,bool clash)
        {
            right=view.right;up=view.up;eye=view.forward;lens=view.position;
            time=t;power=0;
            Shader.SetGlobalFloat("_LMClock",time);
            Shader.SetGlobalFloat("_LMArena",clash?1:0);
            Shader.SetGlobalColor("_LMFlare",Color.black);
        }
        public void End(){ shade.Flush();light.Flush(); }

        public void Shadow(Vector3 p,float r)
        {
            var a=Vector3.right*r; var b=Vector3.forward*r*.85f;
            var ink=new Color(.017f,.012f,.056f,.89f);
            p+=Y*.058f;
            shade.Quad(p-a-b,p+a-b,p+a+b,p-a+b,ink,ink,true);
        }
        public void Glow(Vector3 p,float r, Color c,float value=1,float scale=1)
        {
            Vector3 a=right*r, b=up*r*scale; c=Opacity(c,value);
            light.Quad(p-a-b,p+a-b,p+a+b,p-a+b,c,c,true);
        }
        public void Trail(Vector3 a,Vector3 b,float w,float v,Color c,float from,float to)
        {
            Vector3 n=Vector3.Cross(b-a,eye).normalized;
            light.Quad(a-n*w,a+n*w,b+n*v,b-n*v,Opacity(c,from),Opacity(c,to));
        }
        public void Arc(Vector3 p,float r,float w,float start,float turn,Color c,float fade,int count=32,float lift=0)
        {
            var a=Orbit(start,1);var last=p;
            for (int j=1;j<=count;j++)
            {
                float u=(float)j/count;
                var b=Orbit(start+turn*u,1);
                var next=p+Y*(lift*u);
                var color=Opacity(c,fade*(lift==0?1:Sin(u*PI)));
                light.Quad(last+a*r,last+a*(r+w),next+b*(r+w),next+b*r,color,color);
                a=b;last=next;
            }
        }
        public void Marker(Vector3 p,float r,Color color,float strength)
        {
            Shadow(p,r*1.35f);
            p+=Y*.065f;
            Arc(p,r,.027f,-.41f+time*.65f,PI*1.6f,color,strength,24);
            Arc(p,r,.048f,4.78f+time*.65f,.73f,pearl,strength*.78f,5);
        }
        public void Torch(Vector3 p,Color c,float size,int seed)
        {
            Glow(p,.72f*size,c,.44f+.09f*Sin(seed+time*5),1.25f);
            for (int j=0;j<6;j++)
            {
                float t=Repeat(.47f*j+time*1.84f+seed,.999f);
                Vector3 a=p+Y*(t*.68f*size)+Orbit(5*j+seed+time*3,.091f*size*(.6f+t));
                Glow(a,size*(.21f-.173f*t),Color.Lerp(pearl,c,.18f+t),.75f-.5f*t,1.8f);
            }
        }
        public void Air(int n,float extent)
        {
            for (int j=0;j<n;j++)
            {
                float speed=.22f+.476f*Noise(j+77);
                float y=Repeat(Noise(j+1)*6.8f+time*speed,6.8f);
                var p=Orbit(j*.2513f,extent*Sqrt(Noise(j+541)))+Y*y+
                    Orbit(time*.51f+j,.56f);
                float fade=Sin(PI*y/6.8f)*(.38f+.23f*Sin(3.2f*time+j));
                var c=j%3==0?Hue("ice"):Hue("sun");
                Glow(p,.054f+Noise(j*7)*.047f,c,fade,1.24f);
                if (j%3==0) Glow(p,.21f,c,.28f*fade);
            }
        }
        public void Burst(Vector3 at, Color c,float age,int seed,float force=1f,int n=14)
        {
            if (age<0 || age>1.17f) return;
            for(int j=0;j<n;j++)
            {
                int id=seed*31+j*171;
                float t=age/(.46f+.682f*Noise(id));
                if(t>1) continue;
                Vector3 v=Orbit(j*2.4f+seed,1.05f+1.6f*Noise(id+78))+Y*(.8f+2.493f*Noise(id+3));
                var p=at+force*(v*t-Y*(3.28f*t*t));
                if(p.y<.03f) continue;
                var hue=Color.Lerp(c,pearl,Noise(id+19)*.73f);
                Trail(p-(v-Y*(t*6.56f))*.075f,p,.006f,.03f*(1-t),hue,.04f,1-t);
                Glow(p,.104f*(1-t)+.014f,hue,1-t);
            }
        }
        void Bolt(Vector3 a,Vector3 b,float w,Color hue,float k)
        {
            Trail(a,b,w*3,w*3,hue,k*.14f,k*.14f);
            Trail(a,b,w,w,hue,k*.87f,k*.87f);
            Trail(a,b,w*.3f,w*.3f,pearl,k,k);
        }

        public void Cast(Spell c,Vector3 a,Vector3 b,float clock,int seed)
        {
            float age=clock-c.hit, u=1+age/c.duration;
            if (u<0 || age>1.33f) return;
            var color=Hue(c.fx);
            float charge=Clamp01(u*3.6f);
            float fly=SmoothStep(0,1,(u-.21f)*1.266f);
            Vector3 ground=b;ground.y=.073f;
            bool magic=c.fx=="heal" || c.fx=="guard" || c.fx=="bloom";
            bool frost=c.fx=="ice", flames=c.fx=="fire", night=c.fx=="void";
            bool instant=c.fx=="smite" || c.fx=="sun";
            bool beam=c.fx=="beam";
            float strength=c.ko?1.39f:1;
            var front=Vector3.Lerp(a,b,fly);
            if(age<.12f)
            {
                float fade=Clamp01(1-age*8);
                Glow(a,.617f*charge,color,.59f*fade);
                Glow(a,.188f*charge,pearl,.92f*fade);
                for(int j=0;j<5;j++)
                    Glow(a+Orbit(j*1.257f+5*time,.55f-.383f*charge),.085f,color,fade*charge);
                Arc(ground,.59f+.51f*(1-fly),.025f,time*2,5.3f,color,.5f*charge*fade);
                if(beam || instant)
                {
                    Vector3 origin=instant?b+Y*8:a;
                    Vector3 end=instant?ground:b;
                    Trail(origin,end,.014f,.014f,color,.38f*charge,.32f*charge);
                    if (u>.71f)
                    {
                        float k=Clamp01((u-.71f)*5.5f)*fade;
                        Bolt(origin,end,(instant ? .174f:.09f)*k,color,k);
                        for (int j=1;j<12;j++)
                            Glow(Vector3.Lerp(origin,end,j/12f),.49f*k,color,.34f*k);
                    }
                }
                else if(c.fx=="storm")
                {
                    Vector3 prev=a;
                    for (int i=1;i<=16;i++)
                    {
                        float q=fly*i/16f;
                        int k=seed+17*i+FloorToInt(time*17);
                        var pt=Vector3.Lerp(a,b,q)+(right*(Noise(k)-.5f)+up*(Noise(k+72)-.5f))*(i==16?0:.78f);
                        Bolt(prev,pt,.039f,color,charge*fade);
                        if(i%4==0) Trail(pt,pt+Orbit(q*34,.53f)+Y*.31f,.031f,0,color,charge,0);
                        prev=pt;
                    }
                }
                else if (c.fx=="volley" || frost)
                {
                    for(int i=-2;i<=2;i++)
                    {
                        float factor=Sin(PI*fly);
                        var p=front+(right*(i*.55f)+Y*(1.71f-.194f*i*i))*factor;
                        var dir=(b-a).normalized;
                        Trail(p-dir*1.18f,p,.013f,frost ? .085f:.04f,color,0,fade*charge);
                        Trail(p-dir*.11f,p+dir*.238f,.073f,.003f,pearl,fade,fade);
                        Glow(p,.239f,color,.66f*fade);
                    }
                }
                else if(c.fx=="cut" || c.fx=="wind" || c.fx=="tide")
                {
                    for(int j=0;j<3;j++)
                    {
                        float r=.61f+.193f*j;
                        Arc(front-Y*.76f,r,.11f,3.8f*j+fly*5,3.2f,color,charge*fade,17,1.43f);
                    }
                    Glow(front,.84f,color,.31f*charge*fade);
                }
                else
                {
                    for(int i=0;i<17;i++)
                    {
                        float q=Clamp01(fly-.018f*i);
                        Vector3 p=Vector3.Lerp(a,b,q)+Y*(Sin(PI*q)*(flames ? .83f:1.43f));
                        float heat=1-i/17f;
                        if(i>0) p+=Orbit(time*9+i*2.39f,.154f*(1.26f-heat))+Y*(flames ? .31f*(1-heat):0);
                        Glow(p,(flames ? .363f:.282f)*heat,color,fade*charge*.74f,flames?1.32f:1);
                        if(i==0)
                        {
                            Glow(p,.77f,color,.43f*fade); Glow(p,.163f,pearl,charge*fade);
                            if (night) Arc(p,.39f,.047f,time*5,5.82f,color,charge,23,.29f);
                        }
                    }
                }
            }
            if(age<0) return;
            float hit=Exp(-5.41f*age), tail=Clamp01(1-age*1.31f);
            float value=hit*strength;
            if (value>power)
            {
                power=value;
                Shader.SetGlobalVector("_LMPoint",b-eye*.29f);
                Shader.SetGlobalColor("_LMFlare",color*(1.38f*value));
            }
            Glow(b-eye*.26f,1.63f*strength,color,.87f*hit);
            Glow(b-eye*.39f,.65f*strength,pearl,.883f*hit);
            Glow(b-eye*.46f,2.4f*strength,color,.84f*hit,.033f);
            Arc(ground,(.18f+(1-tail*tail)*1.43f)*strength,.069f*tail,0,6.2832f,color,.886f*tail);
            Burst(b,color,age,seed,strength,c.ko?37:16);
            if(frost || flames || night || magic)
            {
                for (int j=0;j<10;j++)
                {
                    float s=Clamp01((age-.021f*(j%4))*6.63f)*Clamp01(1.65f-age*1.72f);
                    var pos=ground+Orbit(j*2.4f,.55f+.49f*Noise(seed+j));
                    if(frost)
                    {
                        var tip=pos+Y*(.85f+.79f*Noise(j))*s+(pos-ground)*.52f*s;
                        Trail(pos,tip,.189f*s,.008f,color,s,.933f*s);
                        Trail(pos-right*.089f*s,tip,.056f*s,0,pearl,.34f*s,s);
                    }
                    else if (flames && s>.02f) Torch(pos,color,1.74f*s,j);
                    else if (night || magic)
                    {
                        var p=pos+Y*(2.27f*age)+Orbit(time*3+j,.22f);
                        Glow(p,.176f,color,tail,1.38f);
                        if(j<3) Arc(ground,.79f,.054f,2.1f*j+time*5,4.81f,color,tail,21,2.32f);
                    }
                }
            }
            if (c.ko)
            {
                Bolt(ground,ground+Y*9,.162f*tail,pearl,tail*.68f);
                Arc(ground,2.2f*(1-tail),.061f,0,6.2832f,pearl,tail);
            }
        }
    }
}
