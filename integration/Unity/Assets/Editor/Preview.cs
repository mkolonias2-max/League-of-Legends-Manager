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
