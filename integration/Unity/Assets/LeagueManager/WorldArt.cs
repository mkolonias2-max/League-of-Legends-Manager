using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using UnityEngine;
using UnityEngine.Rendering;
using Object = UnityEngine.Object;

namespace LeagueManager
{
    // One immutable mesh per sculpt. Each articulated piece shares its joint's
    // transform with its neighbours, so rigid plates never bend like rubber.
    internal sealed class WorldArt : IDisposable
    {
        sealed class Sculpture
        {
            public Mesh mesh;
            public string[] names;
            public byte[] parent;
            public Vector3[] pivot;
        }

        readonly Dictionary<string,Sculpture> models = new Dictionary<string,Sculpture>();
        readonly List<Object> owned = new List<Object>();
        readonly Material stone, actor;
        readonly MaterialPropertyBlock block = new MaterialPropertyBlock();
        public int Count => models.Count;

        public WorldArt()
        {
            stone = Surface("Patina");
            actor = Surface("Regalia");
            foreach (string file in new [] { "Orders0", "Orders1", "Crown", "Guardians", "Lowlands" })
            {
                var asset = Resources.Load<TextAsset>(file);
                if (!asset) throw new InvalidDataException("Missing " + file);
                using (var stream = new MemoryStream(asset.bytes))
                using (var raw = new GZipStream(stream, CompressionMode.Decompress))
                using (var r = new BinaryReader(raw))
                {
                    if (r.ReadUInt32() != 0x36334D4C) throw new InvalidDataException(file);
                    int n = r.ReadUInt16();
                    for (int i=0; i<n; i++) Read(r);
                    if (raw.ReadByte()!=-1) throw new InvalidDataException("Trailing mesh data");
                }
            }
        }

        public Material Surface(string name)
        {
            Shader shader = Resources.Load<Shader>(name);
            if (!shader) throw new InvalidDataException("Missing shader " + name);
            var m = new Material(shader);
            owned.Add(m);
            return m;
        }

        public Mesh NewMesh(string name)
        {
            var m = new Mesh { name=name };
            owned.Add(m);
            return m;
        }

        void Read(BinaryReader reader)
        {
            string key = reader.ReadString();
            int b = reader.ReadByte();
            if (b < 1 || b>64) throw new InvalidDataException(key);
            var data = new Sculpture { mesh=NewMesh(key), names=new string[b],
                parent = new byte[b], pivot = new Vector3[b] };
            models.Add(key,data);
            var poses = new Matrix4x4[b];
            for (int i=0;i<b;i++)
            {
                data.names[i]=reader.ReadString();
                data.parent[i]=reader.ReadByte();
                if (i>0 && data.parent[i]>=i) throw new InvalidDataException("Cyclic rig");
                data.pivot[i]=new Vector3(reader.ReadSingle(),reader.ReadSingle(),reader.ReadSingle());
                poses[i]=Matrix4x4.Translate(-data.pivot[i]);
            }
            int v=reader.ReadInt32(), n=reader.ReadInt32()*3;
            if (v<=0 || v>65535 || n<=0 || n>300000) throw new InvalidDataException(key);
            var points = new Vector3[v];
            for (int i=0;i<v;i++)
                points[i]=new Vector3(reader.ReadInt16(),reader.ReadInt16(),reader.ReadInt16())*(1f/512);
            var p=new Vector3[n]; var normal=new Vector3[n]; var color=new Color32[n];
            var indices=new int[n]; var skin=b>1?new BoneWeight[n]:null;
            // Crease-separated surfaces stay crisp; curved pieces share normals
            // only along matching joint/material seams in their original bake.
            var weld=new Dictionary<int,Vector3>();
            var smoothing=new int[n];
            for (int i=0;i<n;i+=3)
            {
                int ai=reader.ReadUInt16(), di=reader.ReadUInt16(), ci=reader.ReadUInt16();
                Vector3 a=points[ai], d=points[di], c=points[ci];
                p[i]=a; p[i+1]=d; p[i+2]=c;
                var shade=new Color32(reader.ReadByte(),reader.ReadByte(),reader.ReadByte(),reader.ReadByte());
                int joint=reader.ReadByte();
                if (joint>=b) throw new InvalidDataException("Joint outside skeleton");
                var f=Vector3.Cross(d-a,c-a);
                var dir=f.sqrMagnitude>1e-14f ? f/Mathf.Sqrt(f.sqrMagnitude) : Vector3.up;
                for (int j=i;j<i+3;j++)
                {
                    normal[j]=dir; color[j]=shade; indices[j]=j;
                    if ((shade.a&128)!=0)
                    {
                        int point=j==i?ai:j==i+1?di:ci;
                        int k=1+point+(joint<<16)+((shade.a&127)<<22);
                        smoothing[j]=k;
                        weld.TryGetValue(k,out var sum);
                        weld[k]=sum+dir;
                    }
                    if (skin!=null) skin[j]=new BoneWeight{boneIndex0=joint, weight0=1f};
                }
            }
            for(int i=0;i<n;i++)
            {
                if(smoothing[i]==0)continue;
                var average=weld[smoothing[i]].normalized;
                if(Vector3.Dot(average,normal[i])>.72f)normal[i]=average;
            }
            var mesh=data.mesh;
            if (n>65535) mesh.indexFormat=IndexFormat.UInt32;
            mesh.vertices=p; mesh.normals=normal; mesh.colors32=color; mesh.triangles=indices;
            if (b>1) { mesh.SetUVs(0,new List<Vector3>(p)); mesh.bindposes=poses; mesh.boneWeights=skin; }
            mesh.RecalculateBounds();
            if (b==1) mesh.UploadMeshData(true);
        }

        public static Transform Node(string name,Transform parent)
        {
            var root=new GameObject(name).transform;
            root.SetParent(parent,false);
            return root;
        }

        public Transform Place(string name,Transform parent,Vector3 position,Color team,Color element,
                              Dictionary<string,Transform> joints=null)
        {
            var data=models[name];
            var root=Node(name,parent);
            Renderer surface;
            if (data.parent.Length==1)
            {
                root.gameObject.AddComponent<MeshFilter>().sharedMesh=data.mesh;
                surface=root.gameObject.AddComponent<MeshRenderer>();
                surface.sharedMaterial=stone;
            }
            else
            {
                var bones=new Transform[data.parent.Length]; bones[0]=root;
                for (int j=1;j<bones.Length;j++)
                {
                    int up=data.parent[j];
                    var joint=Node(data.names[j],bones[up]);
                    joint.localPosition=data.pivot[j]-data.pivot[up];
                    bones[j]=joint;
                    joints?.Add(data.names[j],joint);
                }
                var skin=root.gameObject.AddComponent<SkinnedMeshRenderer>();
                skin.quality=SkinQuality.Bone1;
                skin.rootBone=root; skin.bones=bones;
                skin.sharedMesh=data.mesh;
                var bounds=data.mesh.bounds; bounds.Expand(5f); skin.localBounds=bounds;
                skin.updateWhenOffscreen=true;
                surface=skin; surface.sharedMaterial=actor;
            }
            surface.shadowCastingMode=ShadowCastingMode.Off;
            surface.receiveShadows=false;
            surface.lightProbeUsage=LightProbeUsage.Off;
            surface.reflectionProbeUsage=ReflectionProbeUsage.Off;
            Tint(surface,team,element);
            root.localPosition=position;
            return root;
        }

        public void Tint(Renderer renderer,Color team,Color accent)
        {
            block.Clear(); block.SetColor("_Team",team); block.SetColor("_Accent",accent);
            renderer.SetPropertyBlock(block);
        }

        public void Dispose()
        {
            foreach (var o in owned)
                if (o) { if (Application.isPlaying) Object.Destroy(o); else Object.DestroyImmediate(o); }
            owned.Clear();
        }
    }
}
