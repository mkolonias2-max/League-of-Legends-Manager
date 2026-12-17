#if UNITY_ANDROID
using System;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace LeagueManager
{
    // Reject hybrid APKs. This callback runs for both Cloud Build and local export.
    public sealed class CheckLeaguePackage : IPostprocessBuildWithReport
    {
        public int callbackOrder=>910;
        public void OnPostprocessBuild(BuildReport report)
        {
            if(report.summary.platform!=BuildTarget.Android||EditorUserBuildSettings.exportAsGoogleAndroidProject)return;
            string path=report.summary.outputPath;
            using(var zip=ZipFile.OpenRead(path))
            {
                var files=zip.Entries.Select(e=>e.FullName).ToArray();
                if(!files.Contains("lib/arm64-v8a/libunity.so")||!files.Contains("lib/arm64-v8a/libil2cpp.so"))
                    throw new BuildFailedException("Unity ARM64 player missing");
                if(files.Any(s=>s.IndexOf("godot",StringComparison.OrdinalIgnoreCase)>=0||s=="assets/project.binary"||s.EndsWith(".gdc")))
                    throw new BuildFailedException("Hybrid engine artifact detected: refusing to publish.");
                if(!files.Any(s=>s.StartsWith("assets/bin/Data/")))
                    throw new BuildFailedException("Unity player assets missing");
            }
            using(var hash=SHA256.Create())using(var stream=File.OpenRead(path))
                Debug.Log($"League Manager Unity-only APK verified: {new FileInfo(path).Length} bytes, SHA-256 {BitConverter.ToString(hash.ComputeHash(stream)).Replace("-","").ToLowerInvariant()}");
        }
    }
    public static class AndroidBuild
    {
        const string ScenePath="Assets/LeagueManager/NativeClub.unity";
        static Texture2D Icon()
        {
            const string asset="Assets/LeagueIcon.png";
            var tex=new Texture2D(512,512,TextureFormat.RGBA32,false);
            var pixels=new Color[512*512];
            for(int y=0;y<512;y++)for(int x=0;x<512;x++)
            {
                float u=(x-255.5f)/256,v=(y-255.5f)/256,r=Mathf.Sqrt(u*u+v*v);
                Color c=Color.Lerp(new Color(.022f,.04f,.08f),new Color(.12f,.25f,.37f),Mathf.Clamp01(1-r));
                if(Mathf.Abs(r-.76f)<.024f)c=new Color(.89f,.64f,.29f);
                if(Mathf.Abs(r-.68f)<.007f)c=new Color(.25f,.8f,.93f);
                if(v>-.45f&&v<.47f&&Mathf.Abs(Mathf.Abs(u)-(.34f+.29f*v))<.065f)c=new Color(.95f,.71f,.34f);
                if(v>-.42f&&v<.03f&&Mathf.Abs(Mathf.Abs(u)-(.18f+.36f*v))<.045f)c=new Color(.65f,.92f,1);
                if(Mathf.Abs(u)+Mathf.Abs(v-.21f)<.15f)c=new Color(.27f,.84f,.95f);
                pixels[y*512+x]=c;
            }
            tex.SetPixels(pixels);tex.Apply();File.WriteAllBytes(asset,tex.EncodeToPNG());UnityEngine.Object.DestroyImmediate(tex);
            AssetDatabase.ImportAsset(asset,ImportAssetOptions.ForceSynchronousImport|ImportAssetOptions.ForceUpdate);
            return AssetDatabase.LoadAssetAtPath<Texture2D>(asset);
        }
        // Keep this entry point for the already configured Unity Cloud target.
        public static void Configure()
        {
            string root=Directory.GetParent(Application.dataPath).FullName;
            // Do not allow previously cached host exports to leak into the native build.
            string plugins=Path.Combine(Application.dataPath,"Plugins","Android");
            if(Directory.Exists(plugins)){Directory.Delete(plugins,true);if(File.Exists(plugins+".meta"))File.Delete(plugins+".meta");}
            const string typeface="Assets/Resources/LeagueType.ttf";
            File.Copy(Path.GetFullPath(Path.Combine(root,"..","..","ui","BarlowCondensed-SemiBold.ttf")),Path.Combine(root,typeface),true);
            AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
            AssetDatabase.ImportAsset(typeface,ImportAssetOptions.ForceSynchronousImport|ImportAssetOptions.ForceUpdate);
            if(!AssetDatabase.LoadAssetAtPath<Font>(typeface))throw new BuildFailedException("Missing native typeface");
            PlayerSettings.productName="League Manager";
            PlayerSettings.companyName="Mkolonias";
            PlayerSettings.bundleVersion="1.1.3";
            PlayerSettings.Android.bundleVersionCode=113;
            // Separate identity protects existing Godot/hybrid saves.
            PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.Android,"com.mkolonias.leaguemanager.unityedition");
            PlayerSettings.SetScriptingBackend(NamedBuildTarget.Android,ScriptingImplementation.IL2CPP);
            PlayerSettings.Android.targetArchitectures=AndroidArchitecture.ARM64;
            PlayerSettings.Android.applicationEntry=AndroidApplicationEntry.Activity;
            PlayerSettings.Android.minSdkVersion=AndroidSdkVersions.AndroidApiLevel26;
            PlayerSettings.Android.targetSdkVersion=(AndroidSdkVersions)35;
            PlayerSettings.defaultInterfaceOrientation=UIOrientation.LandscapeLeft;
            PlayerSettings.SetIconsForTargetGroup(BuildTargetGroup.Unknown,new[]{Icon()});
            EditorUserBuildSettings.buildAppBundle=false;
            EditorUserBuildSettings.exportAsGoogleAndroidProject=false;
            Preview.Check();Preview.CheckStage();NativeChecks.Verify();
            var scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
            new GameObject("League Manager · Native Unity").AddComponent<NativeManager>();
            if(!EditorSceneManager.SaveScene(scene,ScenePath))throw new BuildFailedException("Cannot save native club scene");
            EditorBuildSettings.scenes=new[]{new EditorBuildSettingsScene(ScenePath,true)};
            AssetDatabase.SaveAssets();
        }
        public static void Build()
        {
            Configure();
            string output=Path.GetFullPath(Path.Combine(Application.dataPath,"..","Build","League-Manager-Unity.apk"));
            Directory.CreateDirectory(Path.GetDirectoryName(output));
            var report=BuildPipeline.BuildPlayer(new BuildPlayerOptions{scenes=new[]{ScenePath},locationPathName=output,target=BuildTarget.Android,options=BuildOptions.None});
            if(report.summary.result!=BuildResult.Succeeded||!File.Exists(output))throw new BuildFailedException("Unity native build did not complete");
        }
    }
}
#endif
