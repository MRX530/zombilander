using UnityEngine;

namespace Zombilander
{
    public sealed class CharacterVisual
    {
        public Transform Root { get; }
        private Animator animator;
        private Transform leftArm, rightArm, leftLeg, rightLeg;
        private bool speedParam, attackParam, deadParam;
        private float phase, swing, flash;
        private static readonly int Speed = Animator.StringToHash("Speed");
        private static readonly int Attack = Animator.StringToHash("Attack");
        private static readonly int Dead = Animator.StringToHash("Dead");

        public CharacterVisual(Transform parent, bool zombie)
        {
            Root = new GameObject("Visual").transform;
            Root.SetParent(parent, false);
            var prefab = Resources.Load<GameObject>(zombie ? "Characters/Zombie" : "Characters/Survivor");
            if (prefab != null)
            {
                var instance = Object.Instantiate(prefab, Root);
                // Gameplay owns movement and collision; imported meshes are visual only.
                foreach (var collider in instance.GetComponentsInChildren<Collider>(true)) collider.enabled = false;
                foreach (var body in instance.GetComponentsInChildren<Rigidbody>(true)) { body.isKinematic = true; body.detectCollisions = false; }
                foreach (var controller in instance.GetComponentsInChildren<CharacterController>(true)) controller.enabled = false;
                animator = instance.GetComponentInChildren<Animator>();
                if (animator != null)
                {
                    animator.applyRootMotion = false;
                    if (animator.runtimeAnimatorController != null)
                        foreach (var p in animator.parameters)
                        {
                            if (p.nameHash == Speed && p.type == AnimatorControllerParameterType.Float) speedParam = true;
                            if (p.nameHash == Attack && p.type == AnimatorControllerParameterType.Trigger) attackParam = true;
                            if (p.nameHash == Dead && p.type == AnimatorControllerParameterType.Bool) deadParam = true;
                        }
                }
                return;
            }
            Color clothing = zombie ? new Color(.23f,.29f,.19f) : new Color(.20f,.31f,.43f);
            Color skin = zombie ? new Color(.43f,.52f,.34f) : new Color(.73f,.55f,.42f);
            Part("Torso", Root, new Vector3(0,1.25f,0), new Vector3(.48f,.6f,.28f), clothing, PrimitiveType.Capsule);
            Part("Head", Root, new Vector3(0,1.73f,0), new Vector3(.25f,.31f,.25f), skin, PrimitiveType.Sphere);
            leftArm = Limb("Left arm", new Vector3(-.29f,1.42f,0), new Vector3(0,-.23f,0), new Vector3(.14f,.32f,.14f), skin);
            rightArm = Limb("Right arm", new Vector3(.29f,1.42f,0), new Vector3(0,-.23f,0), new Vector3(.14f,.32f,.14f), skin);
            leftLeg = Limb("Left leg", new Vector3(-.13f,.96f,0), new Vector3(0,-.38f,0), new Vector3(.19f,.46f,.19f), new Color(.17f,.18f,.19f));
            rightLeg = Limb("Right leg", new Vector3(.13f,.96f,0), new Vector3(0,-.38f,0), new Vector3(.19f,.46f,.19f), new Color(.17f,.18f,.19f));
            if (!zombie) Part("Bat", rightArm, new Vector3(0,-.45f,.28f), new Vector3(.065f,.42f,.065f), new Color(.48f,.31f,.16f), PrimitiveType.Cylinder).localRotation = Quaternion.Euler(80,0,0);
        }

        private Transform Limb(string name, Vector3 pos, Vector3 offset, Vector3 scale, Color color)
        {
            var joint = new GameObject(name).transform;
            joint.SetParent(Root,false);
            joint.localPosition = pos;
            Part("Mesh",joint,offset,scale,color,PrimitiveType.Capsule);
            return joint;
        }

        private static Transform Part(string name, Transform parent, Vector3 pos, Vector3 scale, Color color, PrimitiveType type)
        {
            var go = GameObject.CreatePrimitive(type);
            go.name = name;
            go.transform.SetParent(parent,false);
            go.transform.localPosition = pos;
            go.transform.localScale = scale;
            Object.Destroy(go.GetComponent<Collider>());
            var block = new MaterialPropertyBlock();
            block.SetColor("_Color",color);
            block.SetColor("_BaseColor",color);
            go.GetComponent<Renderer>().SetPropertyBlock(block);
            return go.transform;
        }

        public void Animate(float speed, float dt, bool zombie)
        {
            if(flash>0) { flash=Mathf.Max(0,flash-dt); Root.localScale=Vector3.one*(1+.055f*flash/.16f); }
            if (animator != null && speedParam) animator.SetFloat(Speed,speed,.12f,dt);
            if (leftArm == null) return;
            phase += dt * (speed > .05f ? 9f : 2f);
            swing = Mathf.Max(0,swing-dt);
            float walk = Mathf.Sin(phase) * Mathf.Clamp01(speed) * 30;
            leftLeg.localRotation = Quaternion.Euler(walk,0,0);
            rightLeg.localRotation = Quaternion.Euler(-walk,0,0);
            leftArm.localRotation = Quaternion.Euler(zombie ? -55 + walk*.25f : -walk,0,0);
            rightArm.localRotation = Quaternion.Euler(swing > 0 ? -100*Mathf.Sin(swing/.32f*Mathf.PI) : zombie ? -55-walk*.25f : walk,0,0);
        }

        public void Flash()=>flash=.16f;
        public void SetPaused(bool value) { if(animator!=null) animator.speed=value?0:1; }

        public void Strike()
        {
            swing = .32f;
            if (animator != null && attackParam) animator.SetTrigger(Attack);
        }
        public void Die()
        {
            if (animator != null && deadParam) animator.SetBool(Dead,true);
        }
    }
}
