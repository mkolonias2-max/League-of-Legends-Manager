#if UNITY_ANDROID && !UNITY_EDITOR
using System;
using System.IO;
using System.Text.RegularExpressions;
using UnityEngine;

namespace LeagueManager
{
    // Private :match activity. No direct access to the management data model.
    internal sealed class AndroidReplay
    {
        const string Key = "league.fixture";
        string token;
        bool sent;
        static AndroidJavaObject Activity()
        {
            using (var player = new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
                return player.GetStatic<AndroidJavaObject>("currentActivity");
        }

        public void Open(MatchViewer viewer)
        {
            try
            {
                using (var activity = Activity())
                using (var intent = activity.Call<AndroidJavaObject>("getIntent"))
                using (var cache = activity.Call<AndroidJavaObject>("getCacheDir"))
                {
                    token = intent.Call<string>("getStringExtra", Key);
                    if (token == null || !Regex.IsMatch(token, "^[0-9a-f]{32}\\z"))
                        throw new InvalidDataException("Missing match identifier");
                    string filename = Path.Combine(cache.Call<string>("getAbsolutePath"), "broadcast", token + ".json");
                    if (new FileInfo(filename).Length > 4000000) throw new InvalidDataException("Invalid match size");
                    viewer.LoadMatch(File.ReadAllText(filename));
                    viewer.Closed += () => Return(-1);
                }
            }
            catch (Exception ex)
            {
                Debug.LogWarning("Cannot start match viewer: " + ex.GetType().Name);
                Return(1);
            }
        }

        public void Cancel() => Return(0);
        public void Classic() => Return(1);

        void Return(int result)
        {
            if (sent) return;
            sent = true;
            using (var current = Activity())
            {
                current.Call("runOnUiThread", new AndroidJavaRunnable(() =>
                {
                    using (var activity = Activity())
                    using (var reply = new AndroidJavaObject("android.content.Intent"))
                    {
                        if (token != null)
                            using (var ignored = reply.Call<AndroidJavaObject>("putExtra", Key, token)) {}
                        activity.Call("setResult", result, reply);
                        activity.Call("finish");
                    }
                }));
            }
        }
    }
}
#endif
