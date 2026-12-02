using System.Linq;
using UnityEditor;
using UnityEditor.Animations;
using UnityEngine;

namespace Zombilander.Editor
{
    public static class CharacterSetup
    {
        [MenuItem("Zombilander/Use selected model as Survivor")]
        private static void Survivor()=>Install("Survivor");
        [MenuItem("Zombilander/Use selected model as Zombie")]
        private static void Zombie()=>Install("Zombie");

        private static void Install(string role)
        {
            var model=Selection.activeObject as GameObject ?? Selection.objects.OfType<GameObject>().FirstOrDefault();
            if(model==null || !EditorUtility.IsPersistent(model))
            {
                EditorUtility.DisplayDialog("Zombilander","Selecciona un FBX o prefab en Project, no en Hierarchy.","OK");
                return;
            }
            if(!AssetDatabase.IsValidFolder("Assets/Resources")) AssetDatabase.CreateFolder("Assets","Resources");
            if(!AssetDatabase.IsValidFolder("Assets/Resources/Characters")) AssetDatabase.CreateFolder("Assets/Resources","Characters");
            string folder="Assets/Resources/Characters/";
            string modelPath=AssetDatabase.GetAssetPath(model);
            var root=new GameObject(role);
            try
            {
                var instance=Object.Instantiate(model,root.transform);
                // Imported prefab scripts are not needed by the game's visual-only character.
                foreach(var behaviour in instance.GetComponentsInChildren<MonoBehaviour>(true)) Object.DestroyImmediate(behaviour);
                instance.name="Model";
                var renderers=instance.GetComponentsInChildren<Renderer>(true);
                if(renderers.Length==0) { Debug.LogError("El modelo no tiene renderers."); return; }
                Bounds bounds=renderers[0].bounds;
                foreach(var renderer in renderers) bounds.Encapsulate(renderer.bounds);
                if(bounds.size.y<.001f) { Debug.LogError("Altura del modelo inválida."); return; }
                float scale=1.75f/bounds.size.y;
                instance.transform.localScale*=scale;
                instance.transform.localPosition=-new Vector3(bounds.center.x,bounds.min.y,bounds.center.z)*scale;
                var animator=instance.GetComponentInChildren<Animator>();
                if(animator==null) animator=instance.AddComponent<Animator>();
                animator.applyRootMotion=false;
                var clips=AssetDatabase.LoadAllAssetsAtPath(modelPath).OfType<AnimationClip>()
                    .Concat(Selection.objects.OfType<AnimationClip>())
                    .Where(c=>!c.name.StartsWith("__preview__")).Distinct().ToArray();
                AnimationClip Find(params string[] names)=>clips.FirstOrDefault(c=>names.Any(n=>c.name.ToLowerInvariant().Contains(n)));
                var idle=Find("idle","stand");
                var walk=Find("walk","run");
                var attack=Find("attack","strike","hit","punch");
                if(idle!=null && walk!=null)
                {
                    string path=AssetDatabase.GenerateUniqueAssetPath(folder+role+".controller");
                    var ac=AnimatorController.CreateAnimatorControllerAtPath(path);
                    ac.AddParameter("Speed",AnimatorControllerParameterType.Float);
                    ac.AddParameter("Attack",AnimatorControllerParameterType.Trigger);
                    ac.AddParameter("Dead",AnimatorControllerParameterType.Bool);
                    var machine=ac.layers[0].stateMachine;
                    var idleState=machine.AddState("Idle"); idleState.motion=idle;
                    var walkState=machine.AddState("Walk"); walkState.motion=walk;
                    machine.defaultState=idleState;
                    var go=idleState.AddTransition(walkState); go.hasExitTime=false; go.duration=.12f; go.AddCondition(AnimatorConditionMode.Greater,.1f,"Speed");
                    var stop=walkState.AddTransition(idleState); stop.hasExitTime=false; stop.duration=.12f; stop.AddCondition(AnimatorConditionMode.Less,.1f,"Speed");
                    if(attack!=null)
                    {
                        var state=machine.AddState("Attack"); state.motion=attack;
                        var t=machine.AddAnyStateTransition(state); t.hasExitTime=false; t.canTransitionToSelf=false; t.AddCondition(AnimatorConditionMode.If,0,"Attack");
                        var back=state.AddTransition(idleState); back.hasExitTime=true; back.exitTime=.9f;
                    }
                    var death=Find("death","die");
                    if(death!=null)
                    {
                        var state=machine.AddState("Death"); state.motion=death;
                        var t=machine.AddAnyStateTransition(state); t.hasExitTime=false; t.canTransitionToSelf=false; t.AddCondition(AnimatorConditionMode.If,0,"Dead");
                    }
                    animator.runtimeAnimatorController=ac;
                }
                else Debug.LogWarning("Faltan Idle/Walk: asigna un Animator Controller o selecciona también los clips.");
                PrefabUtility.SaveAsPrefabAsset(root,folder+role+".prefab");
                AssetDatabase.SaveAssets();
                Debug.Log(role+" registrado. Comprueba orientación, materiales y animaciones en Play.");
            }
            finally { Object.DestroyImmediate(root); }
        }
    }
}
