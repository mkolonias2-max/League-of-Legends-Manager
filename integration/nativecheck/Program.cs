using System;
using System.IO;
using System.Text.Json;
namespace UnityEngine
{
    public sealed class TextAsset { public string text; }
    public static class Resources
    {
        public static T Load<T>(string name) where T:class
        {
            string root=Environment.GetEnvironmentVariable("LM_RESOURCES")??throw new InvalidOperationException("Set LM_RESOURCES");
            return new TextAsset{text=File.ReadAllText(Path.Combine(root,name+".json"))} as T;
        }
    }
    public static class Application { public static string persistentDataPath=>Path.GetTempPath(); }
    public static class Debug { public static void Log(object value)=>Console.WriteLine(value); public static void LogWarning(object value)=>Console.WriteLine(value); }
    public static class JsonUtility
    {
        static readonly JsonSerializerOptions Opt=new JsonSerializerOptions{IncludeFields=true,IgnoreReadOnlyProperties=true};
        public static T FromJson<T>(string json)=>JsonSerializer.Deserialize<T>(json,Opt);
        public static string ToJson(object value)=>JsonSerializer.Serialize(value,value.GetType(),Opt);
    }
    public static class Mathf
    {
        public static int Clamp(int x,int a,int b)=>Math.Clamp(x,a,b);
        public static float Clamp(float x,float a,float b)=>Math.Clamp(x,a,b);
        public static float Clamp01(float x)=>Clamp(x,0,1);
        public static int RoundToInt(float x)=>(int)MathF.Round(x);
        public static float Exp(float x)=>MathF.Exp(x);
        public static float Abs(float x)=>MathF.Abs(x);
        public static float Max(float a,float b)=>MathF.Max(a,b);
        public static float Lerp(float a,float b,float t)=>a+(b-a)*Clamp01(t);
    }
}
namespace UnityEditor
{
    [AttributeUsage(AttributeTargets.Method)] public sealed class MenuItemAttribute:Attribute{public MenuItemAttribute(string name){}}
}
public static class Program
{
    public static void Main()=>LeagueManager.NativeChecks.Verify();
}
