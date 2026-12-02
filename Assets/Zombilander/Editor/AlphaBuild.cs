using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

namespace Zombilander.Editor
{
    public static class AlphaBuild
    {
        [MenuItem("Zombilander/Build Windows alpha (development)")]
        public static void BuildWindows()
        {
            AlphaValidation.Run();
            const string output="Builds/Windows/Zombilander.exe";
            Directory.CreateDirectory(Path.GetDirectoryName(output));
            var report=BuildPipeline.BuildPlayer(new BuildPlayerOptions
            {
                scenes=new[]{"Assets/Zombilander/Scenes/Arena.unity"},
                locationPathName=output,
                target=BuildTarget.StandaloneWindows64,
                options=BuildOptions.Development
            });
            if(report.summary.result!=BuildResult.Succeeded)
                throw new InvalidOperationException("Windows alpha build: "+report.summary.result);
            Debug.Log("Windows alpha generated: "+Path.GetFullPath(output));
        }

        [MenuItem("Zombilander/Download survivor")]
        public static void SurvivorPage()=>Application.OpenURL("https://grigory-petrov.itch.io/survivor-jake");

        [MenuItem("Zombilander/Download zombies")]
        public static void ZombiePage()=>Application.OpenURL("https://quaternius.com/packs/animatedzombie.html");
    }
}
