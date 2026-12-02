using System;
using System.IO;
using UnityEditor;
using UnityEngine;

namespace Zombilander.Editor
{
    public static class AlphaValidation
    {
        [MenuItem("Zombilander/Validate alpha")]
        public static void Run()
        {
            int checks=0;
            void Check(bool condition,string name)
            {
                if(!condition) throw new InvalidOperationException("Alpha validation: "+name);
                checks++;
            }
            Check(HordeRules.Count(1)==7,"first normal wave");
            Check(HordeRules.Count(2)>HordeRules.Count(1),"wave progression");
            Check(HordeRules.Count(1,0)<HordeRules.Count(1,2),"difficulty progression");
            Check(HordeRules.Count(int.MaxValue)<=100,"spawn cap");
            Check(HordeRules.Health(2)>HordeRules.Health(1),"health progression");
            Check(HordeRules.Health(1,2)>HordeRules.Health(1,0),"difficulty health");
            Check(HordeRules.EnemyDamage(2)>HordeRules.EnemyDamage(0),"difficulty damage");
            Check(HordeRules.SpawnInterval(int.MaxValue)>=.5f,"minimum interval");
            Check(HordeRules.HouseUpgradeCost(1)>HordeRules.HouseUpgradeCost(0),"house costs");
            Check(HordeRules.BatUpgradeCost(1)>HordeRules.BatUpgradeCost(0),"bat costs");
            Check(HordeRules.BatDamage(1)>HordeRules.BatDamage(0),"bat damage");
            const string scene="Assets/Zombilander/Scenes/Arena.unity";
            Check(AssetDatabase.LoadAssetAtPath<SceneAsset>(scene)!=null,"arena exists");
            Check(Array.Exists(EditorBuildSettings.scenes,s=>s.enabled&&s.path==scene),"arena in build");
            Check(File.Exists("Assets/Zombilander/Scripts/HordeGame.cs"),"game script");
            Debug.Log("Zombilander alpha validation: "+checks+" checks passed. Play Mode still required.");
        }
    }
}
