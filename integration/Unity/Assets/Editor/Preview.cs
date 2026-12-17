using System;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace LeagueManager
{
    public static class Preview
    {
        [MenuItem("League Manager/Check sample")]
        public static void Check()
        {
            var json = Resources.Load<TextAsset>("Fixture").text;
            var p = MatchPacket.Parse(json);
            bool dragon = false, baron = false, fight = false;
            foreach (var f in p.frames)
            {
                dragon |= f.encounter == "dragon";
                baron |= f.encounter == "baron";
                fight |= f.encounter == "fight";
            }
            if (!dragon || !baron || !fight) throw new Exception("Sample must include all three encounters.");
            Debug.Log($"Read {p.frames.Length} frames for {p.teams[0]} versus {p.teams[1]}.");
        }

        // Exercise the real asset loader, all rigs, map and hit timing on the cloud editor.
        // This runs in batch mode as well. Pixel and frame-rate checks require a GPU.
        [MenuItem("League Manager/Test arena and replays")]
        public static void CheckStage()
        {
            var p=MatchPacket.Parse(Resources.Load<TextAsset>("Fixture").text);
            foreach(string name in new[]{"Patina","Regalia","Lens","Embers","Shade"})
            {
                var shader=Resources.Load<Shader>(name);
                if(!shader || ShaderUtil.ShaderHasError(shader))
                    throw new Exception("Match shader unavailable or invalid: "+name);
            }
            var terrainMap=Resources.Load<Texture2D>("LeagueRiftMap");
            if(!terrainMap || terrainMap.width<512 || terrainMap.width!=terrainMap.height)
                throw new Exception("Match broadcast map failed to import.");
            var owner=new GameObject("Temporary match verification");
            var stage=owner.AddComponent<ReplayStage>();
            try
            {
                stage.Prepare(p);
                if (stage.ArtCount!=19) throw new Exception("Unexpected sculpture count " + stage.ArtCount);
                var prev=p.frames[0]; int count=0;
                foreach(var f in p.frames)
                {
                    stage.Draw(f,prev,0,0);
                    if(f.IsFight)
                    {
                        var expected=(int[])f.hp.Clone();
                        for(int i=0;i<f.casts.Length;i++)
                        {
                            var hit=f.casts[i];expected[hit.dst]=hit.after;count++;
                            if(i+1<f.casts.Length && f.casts[i+1].hit==hit.hit) continue;
                            stage.Draw(f,prev,hit.hit,hit.hit/f.seconds);
                            for(int j=0;j<11;j++)if(stage.Health(j)!=expected[j])
                                throw new Exception("Hit mismatch at "+f.time);
                        }
                        stage.Draw(f,prev,0,0);
                        for(int j=0;j<11;j++)if(stage.Health(j)!=f.hp[j])
                            throw new Exception("Replay did not reset health at "+f.time);
                    }
                    stage.Focus(3); stage.Draw(f,prev,f.seconds*.67f,.67f);
                    stage.Orbit(43,7,1.3f); stage.Draw(f,prev,f.seconds,.999f); stage.ToggleView();
                    prev=f;
                }
                var end=prev.AsResult();stage.Draw(end,end,0,1);
                Debug.Log($"League Manager arena verified {stage.ArtCount} sculptures, {p.frames.Length} frames and {count} impacts with seek resets.");
            }
            finally
            {
                stage.ReleaseArt();
                UnityEngine.Object.DestroyImmediate(owner);
            }
        }

        [MenuItem("League Manager/Open match preview")]
        public static void Open()
        {
            if (EditorApplication.isPlaying || !EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            Check();
            const string path = "Assets/LeagueManager/MatchPreview.unity";
            if (!AssetDatabase.LoadAssetAtPath<SceneAsset>(path))
            {
                var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
                new GameObject("League Manager").AddComponent<MatchViewer>();
                if (!EditorSceneManager.SaveScene(scene, path)) throw new Exception("Cannot save preview.");
            }
            else EditorSceneManager.OpenScene(path);
            EditorApplication.isPlaying = true;
        }
    }
}
