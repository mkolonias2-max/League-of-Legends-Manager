using System;
using System.Collections.Generic;
using UnityEngine;
using static UnityEngine.Mathf;

namespace LeagueManager
{
    // A champion's role-specific silhouette is supplemented with individual,
    // hash-stable forged equipment. All geometry is real 3D and follows the rig.
    // These are original interpretations, not imported Riot character models.
    internal sealed class NativeRelics
    {
        readonly List<Vector3> v=new List<Vector3>();
        readonly List<int> triangles=new List<int>();
        readonly List<Color32> colours=new List<Color32>();
        static readonly Color32 Steel=new Color32(178,197,219,1), Gold=new Color32(224,167,79,1),
            Dark=new Color32(38,51,70,1), Team=new Color32(215,228,255,3), Arc=new Color32(218,236,255,6);
        static Vector3 P(float x,float y,float z)=>new Vector3(x,y,z);
        void Face(Vector3 a,Vector3 b,Vector3 c,Color32 tint)
        {int i=v.Count;v.Add(a);v.Add(b);v.Add(c);colours.Add(tint);colours.Add(tint);colours.Add(tint);triangles.Add(i);triangles.Add(i+1);triangles.Add(i+2);}
        void Quad(Vector3 a,Vector3 b,Vector3 c,Vector3 d,Color32 tint){Face(a,b,c,tint);Face(a,c,d,tint);}
        void Lathe(float[] y,float[] r,int n,Color32 colour,Vector3 offset,float aspect=1,float turn=0)
        {
            for(int j=0;j<y.Length-1;j++)for(int i=0;i<n;i++)
            {
                float a=turn+2*PI*i/n,b=turn+2*PI*(i+1)/n;
                Quad(offset+P(r[j]*Cos(a),y[j],r[j]*Sin(a)*aspect),offset+P(r[j]*Cos(b),y[j],r[j]*Sin(b)*aspect),
                     offset+P(r[j+1]*Cos(b),y[j+1],r[j+1]*Sin(b)*aspect),offset+P(r[j+1]*Cos(a),y[j+1],r[j+1]*Sin(a)*aspect),colour);
            }
        }
        void Blade(float length,float width,float curve,Vector3 o,Color32 edge,Color32 core)
        {
            float[] u={0,.09f,.35f,.71f,.91f,1};float[] w={.72f,1,.81f,.57f,.32f,0};
            for(int i=0;i<u.Length-1;i++)
            {
                Vector3 c0=o+P(curve*u[i]*u[i],length*u[i],0),c1=o+P(curve*u[i+1]*u[i+1],length*u[i+1],0);
                float a=width*w[i],b=width*w[i+1],thickness=.052f;
                for(int sign=-1;sign<=1;sign+=2)
                {
                    Vector3 a0=c0+P(sign*a,0,0),a1=c1+P(sign*b,0,0);
                    Vector3 r0=c0+P(0,0,thickness),r1=c1+P(0,0,thickness);
                    Quad(a0,a1,r1,r0,edge);
                    Quad(a1,a0,c0-P(0,0,thickness),c1-P(0,0,thickness),core);
                }
                Quad(c0+P(-a*.07f,0,.053f),c0+P(a*.07f,0,.053f),c1+P(b*.07f,0,.053f),c1+P(-b*.07f,0,.053f),Arc);
            }
        }
        void Torus(float radius,float tube,float start,float turn,Vector3 p,Color32 tint,int steps=36)
        {
            for(int j=0;j<steps;j++)for(int i=0;i<8;i++)
            {
                float a=start+turn*j/steps,b=start+turn*(j+1)/steps,u=2*PI*i/8,w=2*PI*(i+1)/8;
                Vector3 Pt(float z,float q)=>p+P((radius+tube*Cos(q))*Cos(z),(radius+tube*Cos(q))*Sin(z),tube*Sin(q));
                Quad(Pt(a,u),Pt(b,u),Pt(b,w),Pt(a,w),tint);
            }
        }
        void Crystal(Vector3 p,float h,float r,Color32 tint)
        {
            for(int i=0;i<6;i++)
            {
                float a=i*PI/3,b=(i+1)*PI/3;Vector3 aa=p+P(r*Cos(a),0,r*Sin(a)),bb=p+P(r*Cos(b),0,r*Sin(b));
                Face(aa,bb,p+P(0,h,0),tint);Face(bb,aa,p-P(0,h*.57f,0),tint);
            }
        }
        void Mount(WorldArt art,Transform parent,Vector3 at,Vector3 rot,Color team,Color element,string label)
        {
            if(v.Count==0)return;
            var mesh=art.NewMesh(label);mesh.SetVertices(v);mesh.SetTriangles(triangles,0);mesh.SetColors(colours);mesh.RecalculateNormals();mesh.RecalculateBounds();mesh.UploadMeshData(true);
            var obj=WorldArt.Node(label,parent);obj.localPosition=at;obj.localEulerAngles=rot;
            obj.gameObject.AddComponent<MeshFilter>().sharedMesh=mesh;
            var r=obj.gameObject.AddComponent<MeshRenderer>();r.sharedMaterial=art.Surface("Regalia");r.shadowCastingMode=UnityEngine.Rendering.ShadowCastingMode.Off;r.receiveShadows=false;art.Tint(r,team,element);
            v.Clear();triangles.Clear();colours.Clear();
        }
        public static void Equip(WorldArt art,Transform right,Transform left,Transform head,string champion,int style,Color team,Color element)
        {
            int id=NativeCareer.Hash(champion??"");float scale=.91f+(id%9)*.026f;
            float variant=(id%7-3)*.035f;var c=new NativeRelics();
            var hand=P(0,-.303f,.084f);
            switch(style)
            {
                case 0: // Shield and heavy lance
                    c.Lathe(new[]{-.21f,-.17f,.19f,.27f},new[]{.06f,.11f,.11f,.035f},12,Dark,Vector3.zero);
                    c.Blade(.75f*scale,.18f,variant,P(0,.22f,0),Steel,Gold);
                    c.Mount(art,right,hand,P(15,0,17),team,element,champion+" lance");
                    for(int i=0;i<8;i++)
                    {float a=i*PI/4,b=(i+1)*PI/4;Vector3 u=P(.46f*Cos(a),.58f*Sin(a),.01f),w=P(.46f*Cos(b),.58f*Sin(b),.01f);
                     c.Face(P(0,0,.14f),u,w,Team);c.Quad(u,w,w*.89f+P(0,0,.035f),u*.89f+P(0,0,.035f),Gold);}
                    c.Crystal(P(0,0,.17f),.16f,.105f,Arc);c.Mount(art,left,hand,P(0,0,-12),team,element,champion+" shield");break;
                case 1:case 2:case 3:
                    c.Lathe(new[]{-.23f,-.19f,.17f,.23f},new[]{.055f,.09f,.08f,.055f},10,Dark,Vector3.zero);
                    c.Lathe(new[]{.17f,.20f,.23f},new[]{.20f,.24f,.16f},10,Gold,Vector3.zero,.36f);
                    c.Blade((style==3?.62f:1.04f)*scale,style==1?.17f:.11f,variant*3,P(0,.22f,0),Steel,Team);
                    c.Mount(art,right,hand,P(0,0,style==3?-35:8),team,element,champion+" forged weapon");
                    if(style==3){c.Blade(.58f,.09f,-variant,P(0,.08f,0),Gold,Team);c.Mount(art,left,hand,P(0,0,38),team,element,champion+" offhand");}break;
                case 5:case 6: // Bow or repeating arc launcher
                    c.Torus(.58f*scale,.052f,-PI*.52f,PI*1.04f,Vector3.zero,Gold,24);
                    c.Torus(.50f*scale,.026f,-PI*.49f,PI*.98f,Vector3.zero,Arc,24);
                    c.Lathe(new[]{-.23f,.23f},new[]{.07f,.07f},10,Dark,Vector3.zero);
                    c.Blade(.38f,.085f,variant,P(0,.16f,0),Steel,Gold);c.Mount(art,right,hand,P(0,0,-20),team,element,champion+" arc bow");break;
                default: // Rune staff, focusing prism and suspended ornament
                    c.Lathe(new[]{-.38f,-.32f,.58f,.67f},new[]{.025f,.064f,.058f,.035f},12,Gold,Vector3.zero);
                    c.Torus(.24f*scale,.043f,0,2*PI,P(0,.72f,0),Team,28);
                    c.Torus(.17f,.018f,0,2*PI,P(0,.72f,.02f),Arc,28);
                    c.Crystal(P(0,.72f,0),.21f,.09f,Arc);c.Mount(art,right,hand,P(0,0,8),team,element,champion+" rune staff");break;
            }
            int prongs=2+id%3;
            for(int i=0;i<prongs;i++){float x=(i-(prongs-1)*.5f)*.16f;c.Blade(.19f+.05f*((id+i)%3),.062f,variant,P(x,0,0),Gold,Team);}
            c.Mount(art,head,P(0,.35f,.045f),P(0,0,0),team,element,champion+" crest");
        }
    }
}
