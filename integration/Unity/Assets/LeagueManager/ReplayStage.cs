using System.Collections.Generic;
using UnityEngine;

namespace LeagueManager
{
    // A tabletop layout for checking the match feed. Positions are illustrative.
    // Nobody here chooses a target, awards a kill or recalculates the result.
    public sealed partial class ReplayStage : MonoBehaviour
    {
        readonly Transform[] pieces = new Transform[11];
        readonly Transform[] towers = new Transform[18];
        readonly Transform[] bases = new Transform[2];
        readonly float[] fractions = new float[11];
        readonly List<Transform> beams = new List<Transform>();
        readonly List<Transform> motes = new List<Transform>();
        readonly Dictionary<Color,Material> materials = new Dictionary<Color,Material>();
        Camera cam;
        GameObject field, pit;
        Shader shader;
        static Vector3 V(float x,float y,float z) => new Vector3(x,y,z);
        static Color C(int rgb) => new Color32((byte)(rgb>>16),(byte)(rgb>>8),(byte)rgb,255);
        public static Color Side(int s) => s == 0 ? C(0x74d9df) : C(0xff8668);
        public float Fraction(int id) => fractions[id];

        Material Ink(Color tint)
        {
            if (materials.TryGetValue(tint, out var m)) return m;
            m = new Material(shader) { color = tint };
            m.EnableKeyword("_EMISSION");
            m.SetColor("_EmissionColor",tint*.32f);
            materials.Add(tint,m);
            return m;
        }

        Transform Shape(Transform root,PrimitiveType type,Vector3 p,Vector3 scale,Color color)
        {
            var obj = GameObject.CreatePrimitive(type);
            obj.transform.SetParent(root,false);
            obj.transform.localPosition=p;
            obj.transform.localScale=scale;
            obj.GetComponent<Renderer>().sharedMaterial=Ink(color);
            Destroy(obj.GetComponent<Collider>());
            return obj.transform;
        }

        Transform Group(Transform root,string label)
        {
            var t = new GameObject(label).transform;
            t.SetParent(root,false);
            return t;
        }

        static Vector3 Along(int lane,float t)
        {
            var a=V(-9,0,-9);
            var b=V(9,0,9);
            if (lane==1) return Vector3.Lerp(a,b,t);
            var corner=lane==0 ? V(-9,0,9) : V(9,0,-9);
            return t<.5f ? Vector3.Lerp(a,corner,t*2) : Vector3.Lerp(corner,b,2*t-1);
        }

        void Awake()
        {
            shader=Shader.Find("Standard");
            cam=Group(transform,"Spectator").gameObject.AddComponent<Camera>();
            cam.orthographic=true;
            cam.clearFlags=CameraClearFlags.SolidColor;
            cam.backgroundColor=C(0x090b14);
            cam.nearClipPlane=.1f;
            cam.farClipPlane=90;
            var sun=Group(transform,"Moon").gameObject.AddComponent<Light>();
            sun.type=LightType.Directional;
            sun.transform.rotation=Quaternion.Euler(54,-35,0);
            sun.color=C(0xffefdc);
            sun.intensity=1.2f;
            field=Group(transform,"Lanes").gameObject;
            pit=Group(transform,"Encounter").gameObject;
            var ground=field.transform;
            Shape(ground,PrimitiveType.Cube,V(0,-.42f,0),V(21,.8f,21),C(0x213436));
            foreach(int s in new[]{-1,1})
            {
                Shape(ground,PrimitiveType.Cube,V(9*s,0,0),V(1.3f,.09f,19),C(0x716757));
                Shape(ground,PrimitiveType.Cube,V(0,0,9*s),V(19,.09f,1.3f),C(0x716757));
            }
            Shape(ground,PrimitiveType.Cube,V(0,0,0),V(1.5f,.1f,26),C(0x716757)).localRotation=Quaternion.Euler(0,45,0);
            Shape(ground,PrimitiveType.Cube,V(0,-.02f,0),V(1.7f,.08f,20),C(0x235773)).localRotation=Quaternion.Euler(0,-45,0);
            for (int s=0; s<2; s++)
            {
                bases[s]=Shape(ground,PrimitiveType.Cube,Along(1,s)+Vector3.up,V(1.4f,1.4f,1.4f),Side(s));
                bases[s].localRotation=Quaternion.Euler(45,0,45);
                for (int l=0;l<3;l++)
                for (int j=0;j<3;j++)
                {
                    float d=.37f-.105f*j;
                    var p=Along(l,s==0?d:1-d);
                    var t=Group(ground,"Tower");
                    t.localPosition=p;
                    Shape(t,PrimitiveType.Cylinder,V(0,.64f,0),V(.7f,.64f,.7f),C(0x485166));
                    Shape(t,PrimitiveType.Cylinder,V(0,1.33f,0),V(.85f,.14f,.85f),Side(s));
                    towers[s*9+l*3+j]=t;
                }
            }
            for (int j=0;j<3;j++)
                Shape(pit.transform,PrimitiveType.Cylinder,V(0,-.36f-j*.25f,0),
                    V(14+j*.7f,.32f,14+j*.7f),C(new[]{0x243241,0x927c58,0x1b2436}[j]));
            for(int j=0;j<10;j++) BuildFigure(j);
            Guardians();
        }

        static Color Element(string fx)
        {
            switch(fx)
            {
                case "fire": return C(0xff6127);
                case "ice": return C(0x7be6ff);
                case "beam": return C(0xff62cd);
                case "smite": return C(0xffed81);
                case "storm": return C(0x939bff);
                case "void": return C(0xb675eb);
                case "tide": return C(0x409de5);
                case "bloom": return C(0x9fdd51);
                case "guard": return C(0x589cd8);
                case "heal": return C(0x41e69e);
                default: return C(0xffdc99);
            }
        }

        Transform Effect(List<Transform> pool,int index,Color tint)
        {
            if(index==pool.Count) pool.Add(Shape(transform,PrimitiveType.Cube,Vector3.zero,Vector3.one,tint));
            var obj=pool[index];
            obj.gameObject.SetActive(true);
            obj.GetComponent<Renderer>().sharedMaterial=Ink(tint);
            return obj;
        }

        void DrawSpells(Snapshot f,float clock)
        {
            int b=0,m=0;
            if(f.IsFight) foreach(var cast in f.casts)
            {
                float age=clock-cast.hit;
                if(age < -cast.duration || age>.38f) continue;
                var start=pieces[cast.src].localPosition+Vector3.up;
                var target=pieces[cast.dst].localPosition+Vector3.up;
                var tint=Element(cast.fx);
                if(cast.fx=="smite") start=target+V(0,6,0);
                float t=Mathf.Clamp01(1+age/cast.duration);
                if(cast.fx=="beam" || cast.fx=="smite" || cast.fx=="storm")
                {
                    Vector3 ray=(target-start)*Mathf.Min(1,t*1.55f);
                    if(ray.sqrMagnitude>.00001f)
                    {
                        var r=Effect(beams,b++,tint);
                        r.localPosition=start+ray*.5f;
                        r.localRotation=Quaternion.LookRotation(ray);
                        float width=(cast.fx == "smite" ? .41f : .17f)*Mathf.Clamp01(1-age/.38f);
                        r.localScale=V(width,width,ray.magnitude);
                    }
                }
                else if (age<0)
                {
                    for(int j=0;j<5;j++)
                    {
                        var mote=Effect(motes,m++,tint);
                        float u=Mathf.Max(0,t-j*.047f);
                        mote.localPosition=Vector3.Lerp(start,target,u)+Vector3.up*(4*u*(1-u)*1.25f);
                        mote.localRotation=Quaternion.Euler(u*450,j*28,u*120);
                        mote.localScale=Vector3.one*(.31f-j*.052f);
                    }
                }
                if(age<0) continue;
                float progress=age/.38f;
                for(int j=0;j<8;j++)
                {
                    var r=Effect(motes,m++,tint);
                    float a=j*Mathf.PI/4;
                    var spread=V(Mathf.Sin(a),0,Mathf.Cos(a));
                    float lift=cast.fx=="fire" ? 2*progress : .4f*Mathf.Sin(progress*Mathf.PI);
                    r.localPosition=target+spread*(.24f+.73f*progress)+Vector3.up*(lift-.55f);
                    r.localScale=V(.18f,cast.fx=="ice"?1.5f:.42f,.18f)*(1-progress);
                    r.localRotation=Quaternion.Euler(0,45*j,cast.fx=="ice"?22:progress*140);
                }
            }
            for(;b<beams.Count;b++) beams[b].gameObject.SetActive(false);
            for(;m<motes.Count;m++) motes[m].gameObject.SetActive(false);
        }

        public void Draw(Snapshot f,Snapshot previous,float clock,float progress)
        {
            bool clash=f.IsFight;
            field.SetActive(!clash);
            pit.SetActive(clash);
            cam.orthographicSize=(clash ? 7.2f : 13.4f)*Mathf.Max(1f,1.72f/cam.aspect);
            cam.transform.localPosition=clash ? V(1.7f*Mathf.Sin(.48f*clock),14,-17) : V(0,29,-17);
            cam.transform.LookAt(transform.position);
            bool arrived=clash && clock>=f.casts[f.casts.Length-1].hit;
            for(int i=0;i<11;i++) fractions[i]=1;
            if (clash) foreach(var cast in f.casts)
            {
                if(cast.hit>clock) break;
                fractions[cast.dst]=(float)cast.after/f.hp[cast.dst];
            }
            for(int s=0;s<2;s++)
            {
                bases[s].gameObject.SetActive(f.kind!="nexus" || s==f.side);
                for(int j=0;j<9;j++)
                    towers[9*s+j].gameObject.SetActive(j%3>=f.laneTowers[3*(1-s)+j/3]);
                for(int role=0;role<5;role++)
                {
                    int i=5*s+role;
                    float sign=s==0?-1:1;
                    var t=pieces[i];
                    t.gameObject.SetActive(fractions[i]>0);
                    if(clash)
                    {
                        float depth=(role==0?1.65f:role==1?2.35f:3.5f)+(f.IsObjective?1.24f:0);
                        float z=(role==0?0:role==1?2:role==2?3.5f:role==3?-1.8f:-3.5f);
                        t.localPosition=V(sign*(depth+.15f*Mathf.Sin(clock*2+i)),0,z);
                    }
                    else
                    {
                        int lane=role==0?0:role<3?1:2;
                        float pressure=Mathf.Lerp(previous.pressure[lane],f.pressure[lane],progress);
                        float depart=Mathf.Clamp01((f.time/60f+progress)/3);
                        float u=Mathf.Lerp(s,.5f+pressure*.29f+.046f*sign,depart);
                        Vector3 offset=role==1?V(2.2f*sign,0,-2.1f*sign):role==4?V(-1.3f,0,1.3f):Vector3.zero;
                        t.localPosition=Along(lane,u)+offset*depart;
                    }
                }
            }
            pieces[10].gameObject.SetActive(f.IsObjective && !arrived);
            Pose(f,clock,progress);
            DrawSpells(f,clock);
        }

        void OnDestroy()
        {
            foreach(var m in materials.Values) Destroy(m);
        }
    }
}
