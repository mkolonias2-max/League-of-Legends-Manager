using System.Collections.Generic;
using UnityEngine;

namespace LeagueManager
{
    // A real-time architectural scene with animated light bars and a rotating club crest.
    public sealed class NativeAtrium : MonoBehaviour
    {
        readonly List<Material> materials=new List<Material>();
        Transform crest,ring; readonly List<Transform> beams=new List<Transform>();
        Material Surface(Color c,float glow=0)
        {
            var shader=Resources.Load<Shader>("NativeAtrium");
            if(!shader)shader=Shader.Find("Unlit/Color");
            var m=new Material(shader);m.color=c;if(m.HasProperty("_Glow"))m.SetFloat("_Glow",glow);materials.Add(m);return m;
        }
        Transform Shape(PrimitiveType type,Transform parent,Vector3 position,Vector3 scale,Material material,Vector3 euler=default)
        {
            var o=GameObject.CreatePrimitive(type);o.name="Atrium geometry";o.transform.SetParent(parent,false);o.transform.localPosition=position;o.transform.localScale=scale;o.transform.localEulerAngles=euler;
            var col=o.GetComponent<Collider>();if(col)Destroy(col);o.GetComponent<Renderer>().sharedMaterial=material;return o.transform;
        }
        public void Build()
        {
            var navy=Surface(new Color(.035f,.09f,.16f));var gun=Surface(new Color(.12f,.18f,.24f));var brass=Surface(new Color(.43f,.28f,.12f));
            var gold=Surface(new Color(.95f,.61f,.22f),1.25f);var blue=Surface(new Color(.04f,.47f,.71f),1.45f);var dark=Surface(new Color(.022f,.038f,.07f));
            Shape(PrimitiveType.Cube,transform,new Vector3(0,-.35f,6),new Vector3(28,.7f,44),gun);
            Shape(PrimitiveType.Cube,transform,new Vector3(0,7,9),new Vector3(28,.55f,38),dark);
            for(int s=-1;s<=1;s+=2)
            {
                Shape(PrimitiveType.Cube,transform,new Vector3(s*10,3.3f,7),new Vector3(.7f,7,39),navy);
                for(int i=0;i<8;i++)
                {
                    float z=i*3.1f-6;Shape(PrimitiveType.Cube,transform,new Vector3(s*8.6f,3.3f,z),new Vector3(.65f,6.6f,.68f),gun);
                    Shape(PrimitiveType.Cube,transform,new Vector3(s*8.18f,3.3f,z),new Vector3(.07f,5.6f,.1f),i%2==0?blue:gold);
                    Shape(PrimitiveType.Cube,transform,new Vector3(s*5.2f,.035f,z),new Vector3(6.6f,.04f,.035f),blue);
                    Shape(PrimitiveType.Cube,transform,new Vector3(s*5.5f,6.65f,z),new Vector3(5.5f,.09f,.08f),gold);
                }
                Shape(PrimitiveType.Cube,transform,new Vector3(s*3,.035f,5),new Vector3(.045f,.055f,37),gold);
            }
            Shape(PrimitiveType.Cube,transform,new Vector3(0,3.2f,20),new Vector3(20,6.4f,.55f),navy);
            Shape(PrimitiveType.Cylinder,transform,new Vector3(0,.29f,8),new Vector3(5.7f,.28f,5.7f),brass);
            Shape(PrimitiveType.Cylinder,transform,new Vector3(0,.61f,8),new Vector3(5.55f,.08f,5.55f),blue);
            Shape(PrimitiveType.Cylinder,transform,new Vector3(0,.72f,8),new Vector3(5.3f,.11f,5.3f),navy);
            crest=new GameObject("Rotating league crest").transform;crest.SetParent(transform,false);crest.localPosition=new Vector3(0,3.1f,8);
            for(int s=-1;s<=1;s+=2)
            {
                Shape(PrimitiveType.Cube,crest,new Vector3(s*.95f,0,0),new Vector3(.32f,2.9f,.42f),brass,new Vector3(0,0,s*21));
                Shape(PrimitiveType.Cube,crest,new Vector3(s*.41f,-.5f,0),new Vector3(.24f,1.95f,.43f),gold,new Vector3(0,0,-s*36));
            }
            Shape(PrimitiveType.Cube,crest,new Vector3(0,.66f,0),new Vector3(.68f,.68f,.55f),blue,new Vector3(0,0,45));
            ring=new GameObject("Orbiting trophy halo").transform;ring.SetParent(transform,false);ring.localPosition=new Vector3(0,3.1f,8);
            for(int i=0;i<48;i++)
            {
                float a=i*Mathf.PI/24;Shape(PrimitiveType.Cube,ring,new Vector3(Mathf.Cos(a)*2.65f,Mathf.Sin(a)*2.65f,0),new Vector3(.27f,.065f,.12f),i%4==0?gold:blue,new Vector3(0,0,a*Mathf.Rad2Deg+90));
            }
            for(int i=0;i<14;i++){float x=(i-6.5f)*1.23f;beams.Add(Shape(PrimitiveType.Cube,transform,new Vector3(x,6.3f,19.5f),new Vector3(.09f,3,.1f),i%2==0?gold:blue));}
        }
        void Update()
        {
            if(!crest)return;float t=Time.unscaledTime;crest.localRotation=Quaternion.Euler(0,Mathf.Sin(t*.31f)*24,0);crest.localPosition=new Vector3(0,3.1f+.12f*Mathf.Sin(t*.8f),8);
            ring.localRotation=Quaternion.Euler(8*Mathf.Sin(t*.3f),t*4,t*2);
            for(int i=0;i<beams.Count;i++){var b=beams[i];var scale=b.localScale;scale.y=1.6f+1.4f*(.5f+.5f*Mathf.Sin(t*1.6f+i*.65f));b.localScale=scale;}
        }
        void OnDestroy(){foreach(var m in materials)if(m)Destroy(m);}
    }
}
