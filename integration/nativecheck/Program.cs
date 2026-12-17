using System;
namespace UnityEditor
{
    [AttributeUsage(AttributeTargets.Method)] public sealed class MenuItemAttribute:Attribute{public MenuItemAttribute(string name){}}
}
public static class Program
{
    public static void Main()=>LeagueManager.NativeChecks.Verify();
}
