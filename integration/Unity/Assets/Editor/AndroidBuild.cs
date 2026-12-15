#if UNITY_ANDROID
using System;
using System.IO;
using UnityEditor;
using UnityEditor.Android;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace LeagueManager
{
    // Unity supplies the player, Gradle and the signing configuration. The added
    // launcher activity owns Godot. Both engines live in the same Android package.
    public sealed class AddAndroidHost : IPostGenerateGradleAndroidProject
    {
        public int callbackOrder => 900;
        public void OnPostGenerateGradleAndroidProject(string path)
        {
            HostInstaller.Install(path, Directory.GetParent(Application.dataPath).FullName);
        }
    }

    // Both Build Automation and the command-line export must produce one complete APK.
    public sealed class CheckLeaguePackage : IPostprocessBuildWithReport
    {
        public int callbackOrder => 910;
        public void OnPostprocessBuild(BuildReport report)
        {
            if (report.summary.platform != BuildTarget.Android) return;
            string path = report.summary.outputPath;
            if (EditorUserBuildSettings.exportAsGoogleAndroidProject) return;
            try
            {
                string hash = HostInstaller.VerifyPackage(path);
                Debug.Log($"League Manager APK verified both ARM64 engines and career data, {new FileInfo(path).Length} bytes, SHA-256 {hash}");
            }
            catch (Exception e)
            {
                throw new BuildFailedException("Incomplete League Manager APK. " + e.Message);
            }
        }
    }

    public static class AndroidBuild
    {
        const string ScenePath = "Assets/LeagueManager/Match.unity";

        // Also used as the Unity Build Automation pre-export entry point.
        public static void Configure()
        {
            string root = Directory.GetParent(Application.dataPath).FullName;
            if (ManagementExport.Ensure(root, message => Debug.Log(message)))
                AssetDatabase.ImportAsset("Assets/LeagueIcon.png", ImportAssetOptions.ForceSynchronousImport | ImportAssetOptions.ForceUpdate);
            Preview.Check();
            PlayerSettings.productName = "League Manager";
            var icon = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/LeagueIcon.png");
            if (icon == null) throw new BuildFailedException("Missing League Manager icon.");
            PlayerSettings.SetIconsForTargetGroup(BuildTargetGroup.Unknown, new[] { icon });
            // Keep the material used by the procedural figures in the player build.
            const string ink = "Assets/Resources/LeagueMaterial.mat";
            if (!AssetDatabase.LoadAssetAtPath<Material>(ink))
            {
                var shader = Shader.Find("Standard");
                if (!shader) throw new BuildFailedException("Built-in Standard shader unavailable.");
                var mat = new Material(shader);
                mat.EnableKeyword("_EMISSION");
                AssetDatabase.CreateAsset(mat,ink);
            }
            PlayerSettings.companyName = "League Manager";
            PlayerSettings.bundleVersion = "0.7.0";
            PlayerSettings.Android.bundleVersionCode = 7;
            PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.Android, "com.mkolonias.leaguemanager.matches");
            PlayerSettings.SetScriptingBackend(NamedBuildTarget.Android, ScriptingImplementation.IL2CPP);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
            PlayerSettings.Android.applicationEntry = AndroidApplicationEntry.Activity;
            PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel26;
            PlayerSettings.Android.targetSdkVersion = (AndroidSdkVersions)35;
            PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
            EditorUserBuildSettings.buildAppBundle = false;
            EditorUserBuildSettings.exportAsGoogleAndroidProject = false;

            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            new GameObject("League Manager").AddComponent<MatchViewer>();
            if (!EditorSceneManager.SaveScene(scene, ScenePath))
                throw new BuildFailedException("Failed to prepare match scene.");
            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(ScenePath, true) };
            AssetDatabase.SaveAssets();
        }

        public static void Build()
        {
            Configure();
            string output = Path.GetFullPath(Path.Combine(Application.dataPath, "..", "Build", "League-Manager.apk"));
            Directory.CreateDirectory(Path.GetDirectoryName(output));
            var report = BuildPipeline.BuildPlayer(new BuildPlayerOptions {
                scenes = new[] { ScenePath },
                locationPathName = output,
                target = BuildTarget.Android,
                options = BuildOptions.None
            });
            if (report.summary.result != BuildResult.Succeeded || !File.Exists(output))
                throw new BuildFailedException("The combined Android build did not complete.");
            Debug.Log("Generated " + output);
        }
    }
}
#endif
