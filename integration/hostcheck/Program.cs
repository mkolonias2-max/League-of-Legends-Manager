using System;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text.Json;
using System.Xml.Linq;
using LeagueManager;

// Outside the editor use the same public fields with the .NET JSON reader.
namespace UnityEngine
{
    static class JsonUtility
    {
        public static T FromJson<T>(string text) =>
            JsonSerializer.Deserialize<T>(text, new JsonSerializerOptions { IncludeFields = true });
    }
}
class Program
{
    static void Check(bool ok) { if (!ok) throw new Exception("Host validation failed."); }
    // A ZIP fixture exercises the package checks without shipping a test APK.
    static void TestPackageCheck(string root)
    {
        var path = Path.Combine(root, "fixture.apk");
        string[] entries = {
            "AndroidManifest.xml", "classes.dex", "assets/bin/Data/globalgamemanagers",
            "lib/arm64-v8a/libunity.so", "lib/arm64-v8a/libil2cpp.so", "lib/arm64-v8a/libgodot_android.so",
            "assets/project.binary", "assets/.godot/uid_cache.bin", "assets/manager.gdc",
            "assets/rosters.json", "assets/broadcast/session.gdc", "assets/broadcast/match_packet.gdc"
        };
        try
        {
            for (int missing = -1; missing < entries.Length; missing++)
            {
                using (var stream = File.Create(path))
                using (var zip = new ZipArchive(stream, ZipArchiveMode.Create))
                    for (int i = 0; i < entries.Length; i++)
                    {
                        if (i == missing) continue;
                        using var data = zip.CreateEntry(entries[i]).Open();
                        data.Write(new byte[entries[i].EndsWith(".so") ? 10001 : 1]);
                    }
                if (missing == -1)
                {
                    var hash = System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(path));
                    Check(HostInstaller.VerifyPackage(path) == Convert.ToHexString(hash).ToLowerInvariant());
                    continue;
                }
                try { HostInstaller.VerifyPackage(path); throw new Exception("Accepted package without " + entries[missing]); }
                catch (InvalidDataException) {}
            }
        }
        finally { File.Delete(path); }
        Console.WriteLine("Validated package hash and rejected all 12 incomplete ZIP fixtures.");
    }

    static void Main(string[] args)
    {
        string project = Path.GetFullPath(args[0]);
        if (args.Length == 1)
        {
            Check(ManagementExport.Ensure(project,Console.WriteLine));
            Check(!ManagementExport.Ensure(project,Console.WriteLine));
            Console.WriteLine("Verified cold export and reuse from the Unity project directory.");
            return;
        }
        Check(!ManagementExport.Ensure(project,Console.WriteLine));
        string root = Path.GetFullPath(args[1]);
        TestPackageCheck(root);
        string library = Path.Combine(root,"unityLibrary");
        string manifest = Path.Combine(root,"launcher/src/main/AndroidManifest.xml");
        for (int i = 0; i < 2; i++) HostInstaller.Install(library, project);
        XNamespace android="http://schemas.android.com/apk/res/android";
        Check(File.ReadAllBytes(manifest)[0] == (byte)'<');
        var first=XDocument.Load(manifest);
        var second=XDocument.Load(Path.Combine(library,"src/main/AndroidManifest.xml"));
        var club=first.Descendants("activity").Single();
        var player=second.Descendants("activity").Single();
        Check((string)club.Attribute(android+"name")=="com.mkolonias.league.LeagueActivity");
        Check((string)player.Attribute(android+"process")==":match" && (string)player.Attribute(android+"exported")=="false");
        Check(!player.Descendants("intent-filter").Any() && club.Descendants("intent-filter").Count()==1);
        Check(first.Descendants("meta-data").Count()==1);
        var files=Directory.GetFiles(args[2],"*.json");
        Check(files.Length==60);
        foreach (var file in files)
        {
            var json = File.ReadAllText(file);
            var packet=MatchPacket.Parse(json);
            Check(packet.frames.Last().AsResult().encounter=="");
            try { MatchPacket.Parse(json.Replace("\"format\":1","\"format\":3")); throw new Exception("Accepted wrong schema"); }
            catch (InvalidDataException) {}
        }
        Console.WriteLine("C# validated 60 match files, rejected 60 invalid versions and checked manifest installation twice.");
    }
}
