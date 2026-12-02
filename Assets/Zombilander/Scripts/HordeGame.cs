using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Zombilander
{
    public sealed class HordeGame : MonoBehaviour
    {
        private enum Phase { Preparation, Horde, Defeat }
        private sealed class Enemy
        {
            public Transform Root;
            public CharacterVisual Visual;
            public float Hp, AttackCooldown;
        }
        private sealed class Pickup
        {
            public Transform Root;
            public bool Metal;
        }

        private readonly List<Enemy> enemies = new();
        private readonly List<Pickup> pickups = new();
        private readonly Vector3 houseCenter = new(0,0,3);
        private Transform player, world, door;
        private CharacterController controller;
        private CharacterVisual playerVisual;
        private Camera view;
        private Light sun;
        private Phase phase;
        private int wave = 1, pending, wood = 3, metal = 2, houseLevel, batLevel, kills;
        private float playerHp = 100, houseHp = 150, houseMax = 150, remaining, nextSpawn, attackCooldown, messageTime;
        private string message = "";
        private bool paused;
        private const float Limit = 17.5f;
        private const float AttackRange = 2.25f;

        private void Start()
        {
            Application.targetFrameRate = 60;
            BuildWorld();
            BeginDay();
        }

        private void BuildWorld()
        {
            world = new GameObject("Homestead").transform;
            world.SetParent(transform,false);
            Box("Ground",new Vector3(0,-.25f,0),new Vector3(38,.5f,38),new Color(.25f,.29f,.19f));
            Box("Path",new Vector3(0,.015f,-4),new Vector3(2.4f,.03f,14),new Color(.44f,.38f,.28f),false);
            Box("House",houseCenter+new Vector3(0,1.45f,0),new Vector3(6,2.9f,5),new Color(.55f,.53f,.45f));
            Box("Roof L",houseCenter+new Vector3(-1.6f,3.25f,0),new Vector3(3.7f,.24f,5.8f),new Color(.24f,.19f,.16f),false).rotation=Quaternion.Euler(0,0,23);
            Box("Roof R",houseCenter+new Vector3(1.6f,3.25f,0),new Vector3(3.7f,.24f,5.8f),new Color(.24f,.19f,.16f),false).rotation=Quaternion.Euler(0,0,-23);
            door=Box("Door",houseCenter+new Vector3(0,1.05f,-2.54f),new Vector3(.9f,2.1f,.12f),new Color(.30f,.21f,.13f),false);
            foreach(float x in new[]{-2f,2f})
                Box("Window",houseCenter+new Vector3(x,1.65f,-2.56f),new Vector3(1,.8f,.12f),new Color(.19f,.30f,.34f),false);
            for(int i=-16;i<=16;i+=2)
            {
                foreach(float z in new[]{-18f,18f}) Box("Fence post",new Vector3(i,.65f,z),new Vector3(.17f,1.3f,.17f),new Color(.34f,.25f,.16f),false);
                foreach(float x in new[]{-18f,18f}) Box("Fence post",new Vector3(x,.65f,i),new Vector3(.17f,1.3f,.17f),new Color(.34f,.25f,.16f),false);
            }
            foreach(float h in new[]{.45f,1.02f})
            {
                foreach(float z in new[]{-18f,18f}) Box("Fence rail",new Vector3(0,h,z),new Vector3(36,.12f,.12f),new Color(.34f,.25f,.16f),false);
                foreach(float x in new[]{-18f,18f}) Box("Fence rail",new Vector3(x,h,0),new Vector3(.12f,.12f,36),new Color(.34f,.25f,.16f),false);
            }
            Box("Workbench",new Vector3(-5,.55f,-2),new Vector3(1.8f,1.1f,.8f),new Color(.41f,.29f,.16f));
            player = new GameObject("Survivor").transform;
            player.SetParent(transform,false);
            player.position = new Vector3(0,.05f,-3);
            controller = player.gameObject.AddComponent<CharacterController>();
            controller.height=1.8f; controller.radius=.32f; controller.center=Vector3.up*.9f;
            playerVisual = new CharacterVisual(player,false);
            view = Camera.main;
            if(view == null)
            {
                view = new GameObject("Isometric camera").AddComponent<Camera>();
                view.gameObject.tag="MainCamera";
                view.gameObject.AddComponent<AudioListener>();
            }
            view.orthographic=true; view.orthographicSize=12.5f;
            view.transform.rotation=Quaternion.Euler(50,45,0);
            view.transform.position=player.position-view.transform.forward*25;
            view.clearFlags=CameraClearFlags.SolidColor;
            view.backgroundColor=new Color(.10f,.13f,.15f);
            sun = new GameObject("Sun").AddComponent<Light>();
            sun.type=LightType.Directional; sun.transform.rotation=Quaternion.Euler(48,-35,0);
            sun.shadows=LightShadows.Soft;
        }

        private Transform Box(string name, Vector3 position, Vector3 scale, Color color, bool collision=true)
        {
            var go=GameObject.CreatePrimitive(PrimitiveType.Cube);
            go.name=name; go.transform.SetParent(world,false);
            go.transform.position=position; go.transform.localScale=scale;
            if(!collision) go.GetComponent<Collider>().enabled=false;
            var block=new MaterialPropertyBlock();
            block.SetColor("_Color",color); block.SetColor("_BaseColor",color);
            go.GetComponent<Renderer>().SetPropertyBlock(block);
            return go.transform;
        }

        private void BeginDay()
        {
            phase=Phase.Preparation; remaining=35; pending=0;
            sun.color=new Color(1,.89f,.73f); sun.intensity=1.3f;
            RenderSettings.ambientLight=new Color(.55f,.58f,.59f);
            // Limit unused stockpiles; every new day provides a fixed budget.
            foreach(var item in pickups) if(item.Root!=null) Destroy(item.Root.gameObject);
            pickups.Clear();
            for(int i=0;i<9;i++)
            {
                Vector3 p;
                do { p=new Vector3(Random.Range(-15f,15f),0,Random.Range(-15f,15f)); }
                while (InHouse(p,1.1f) || (p-new Vector3(-5,0,-2)).sqrMagnitude<3);
                AddPickup(p,i%3==0);
            }
            Notify("Recoge materiales y prepara la casa.");
        }

        private void BeginNight()
        {
            phase=Phase.Horde; pending=HordeRules.Count(wave); nextSpawn=0;
            sun.color=new Color(.52f,.65f,1); sun.intensity=.65f;
            RenderSettings.ambientLight=new Color(.30f,.33f,.40f);
            Notify("¡Se acerca la horda!");
        }

        private void Update()
        {
            if(phase==Phase.Defeat)
            {
                if(Input.GetKeyDown(KeyCode.R)) SceneManager.LoadScene(SceneManager.GetActiveScene().name);
                return;
            }
            if(Input.GetKeyDown(KeyCode.Escape)) paused=!paused;
            if(paused) return;
            float dt=Time.deltaTime;
            messageTime=Mathf.Max(0,messageTime-dt);
            MovePlayer(dt);
            Collect();
            if(phase==Phase.Preparation)
            {
                if(Input.GetKeyDown(KeyCode.E)) UpgradeHouse();
                if(Input.GetKeyDown(KeyCode.Q)) UpgradeBat();
                if(Input.GetKeyDown(KeyCode.F)) RepairHouse();
                remaining-=dt;
                if(remaining<=0 || Input.GetKeyDown(KeyCode.Return)) BeginNight();
            }
            if(phase==Phase.Horde)
            {
                nextSpawn-=dt;
                if(pending>0 && enemies.Count<HordeRules.MaximumAlive && nextSpawn<=0)
                {
                    Spawn(); pending--; nextSpawn=HordeRules.SpawnInterval(wave);
                }
                UpdateEnemies(dt);
                if(playerHp<=0 || houseHp<=0)
                {
                    phase=Phase.Defeat; playerVisual.Die();
                }
                else if(pending==0 && enemies.Count==0)
                {
                    wood+=2; metal++; playerHp=Mathf.Min(100,playerHp+20); wave++; BeginDay();
                }
            }
        }

        private void LateUpdate()
        {
            if(view==null || player==null) return;
            Vector3 target=player.position-view.transform.forward*25;
            view.transform.position=Vector3.Lerp(view.transform.position,target,1-Mathf.Exp(-6*Time.deltaTime));
        }

        private void MovePlayer(float dt)
        {
            Vector3 forward=view.transform.forward; forward.y=0; forward.Normalize();
            Vector3 right=view.transform.right; right.y=0; right.Normalize();
            float x=(Input.GetKey(KeyCode.D)?1:0)-(Input.GetKey(KeyCode.A)?1:0);
            float z=(Input.GetKey(KeyCode.W)?1:0)-(Input.GetKey(KeyCode.S)?1:0);
            Vector3 move=Vector3.ClampMagnitude(right*x+forward*z,1);
            Vector3 destination=player.position+move*4.7f*dt;
            destination.x=Mathf.Clamp(destination.x,-Limit,Limit); destination.z=Mathf.Clamp(destination.z,-Limit,Limit);
            controller.Move(new Vector3(destination.x-player.position.x,-2*dt,destination.z-player.position.z));
            Ray ray=view.ScreenPointToRay(Input.mousePosition);
            if(new Plane(Vector3.up,Vector3.zero).Raycast(ray,out float distance))
            {
                Vector3 aim=ray.GetPoint(distance)-player.position; aim.y=0;
                if(aim.sqrMagnitude>.025f) player.rotation=Quaternion.LookRotation(aim);
            }
            playerVisual.Animate(move.magnitude,dt,false);
            attackCooldown=Mathf.Max(0,attackCooldown-dt);
            if(Input.GetMouseButton(0) && attackCooldown<=0) Attack();
        }

        private void Attack()
        {
            attackCooldown=.65f; playerVisual.Strike();
            for(int i=enemies.Count-1;i>=0;i--)
            {
                var e=enemies[i];
                Vector3 delta=e.Root.position-player.position; delta.y=0;
                if(delta.sqrMagnitude>AttackRange*AttackRange || Vector3.Dot(player.forward,delta.normalized)<.35f) continue;
                e.Hp-=HordeRules.BatDamage(batLevel);
                if(e.Hp>0) continue;
                kills++;
                if(kills%2==0) AddPickup(e.Root.position,kills%4==0);
                Destroy(e.Root.gameObject); enemies.RemoveAt(i);
            }
        }

        private void Spawn()
        {
            float t=Random.Range(-15f,15f);
            Vector3 p=Random.Range(0,4) switch
            {
                0=>new Vector3(-17,0,t),1=>new Vector3(17,0,t),2=>new Vector3(t,0,-17),_=>new Vector3(t,0,17)
            };
            var root=new GameObject("Zombie").transform; root.SetParent(transform,false); root.position=p;
            enemies.Add(new Enemy{Root=root,Visual=new CharacterVisual(root,true),Hp=HordeRules.Health(wave)});
        }

        private bool InHouse(Vector3 p,float margin)
            => Mathf.Abs(p.x-houseCenter.x)<3+margin && Mathf.Abs(p.z-houseCenter.z)<2.5f+margin;

        private Vector3 HouseContact(Vector3 p)
        {
            Vector3 local=p-houseCenter;
            if(Mathf.Abs(local.x)/3f>Mathf.Abs(local.z)/2.5f)
                return houseCenter+new Vector3(Mathf.Sign(local.x)*3.5f,0,Mathf.Clamp(local.z,-2.5f,2.5f));
            return houseCenter+new Vector3(Mathf.Clamp(local.x,-3,3),0,Mathf.Sign(local.z)*3f);
        }

        private void UpdateEnemies(float dt)
        {
            for(int i=0;i<enemies.Count;i++)
            {
                Enemy e=enemies[i]; Vector3 p=e.Root.position;
                Vector3 playerDelta=player.position-p; playerDelta.y=0;
                bool targetPlayer=playerDelta.sqrMagnitude<36 && !CrossesHouse(p,player.position);
                Vector3 target=targetPlayer?player.position:HouseContact(p);
                Vector3 delta=target-p; delta.y=0;
                float distance=delta.magnitude; e.AttackCooldown-=dt;
                float reach=targetPlayer?1.15f:.22f;
                if(distance>reach)
                {
                    Vector3 direction=delta.normalized;
                    Vector3 separation=Vector3.zero;
                    for(int j=0;j<enemies.Count;j++)
                    {
                        if(i==j) continue;
                        Vector3 diff=p-enemies[j].Root.position; diff.y=0;
                        float d=diff.magnitude;
                        if(d>.01f && d<.7f) separation+=diff.normalized*(.7f-d);
                    }
                    Vector3 movement=Vector3.ClampMagnitude(direction+separation*.75f,1);
                    Vector3 next=p+movement*Mathf.Min((1.65f+Mathf.Min(wave,10)*.06f)*dt,Mathf.Max(0,distance-reach));
                    if(!InHouse(next,.25f)) e.Root.position=next;
                    if(direction.sqrMagnitude>.01f) e.Root.rotation=Quaternion.LookRotation(direction);
                    e.Visual.Animate(.6f,dt,true);
                }
                else
                {
                    e.Visual.Animate(0,dt,true);
                    if(e.AttackCooldown<=0)
                    {
                        e.AttackCooldown=1.15f; e.Visual.Strike();
                        if(targetPlayer) playerHp=Mathf.Max(0,playerHp-8);
                        else houseHp=Mathf.Max(0,houseHp-5);
                    }
                }
            }
        }

        private bool CrossesHouse(Vector3 a,Vector3 b)
        {
            for(int i=1;i<=12;i++) if(InHouse(Vector3.Lerp(a,b,i/12f),.25f)) return true;
            return false;
        }

        private void AddPickup(Vector3 p,bool isMetal)
        {
            var root=Box(isMetal?"Scrap":"Wood",new Vector3(p.x,.24f,p.z),new Vector3(.44f,.38f,.44f),
                isMetal?new Color(.59f,.65f,.69f):new Color(.72f,.46f,.24f),false);
            pickups.Add(new Pickup{Root=root,Metal=isMetal});
        }

        private void Collect()
        {
            for(int i=pickups.Count-1;i>=0;i--)
            {
                var item=pickups[i]; Vector3 d=item.Root.position-player.position; d.y=0;
                if(d.sqrMagnitude>1.15f*1.15f) continue;
                if(item.Metal) metal++; else wood++;
                Destroy(item.Root.gameObject); pickups.RemoveAt(i);
            }
        }

        private bool NearBench()=> (new Vector3(player.position.x,0,player.position.z)-new Vector3(-5,0,-2)).sqrMagnitude<9;
        private void UpgradeHouse()
        {
            int cost=HordeRules.HouseUpgradeCost(houseLevel);
            if(!NearBench() || wood<cost || metal<1) { Notify("Acércate a la mesa: "+cost+" madera + 1 metal."); return; }
            wood-=cost; metal--; houseLevel++; houseMax+=45; houseHp=Mathf.Min(houseMax,houseHp+45);
            door.localScale=new Vector3(.94f,2.14f,.22f);
            var block=new MaterialPropertyBlock(); block.SetColor("_Color",new Color(.32f,.37f,.38f)); door.GetComponent<Renderer>().SetPropertyBlock(block);
            Notify("Casa reforzada.");
        }
        private void UpgradeBat()
        {
            int cost=HordeRules.BatUpgradeCost(batLevel);
            if(!NearBench() || metal<cost) { Notify("Acércate a la mesa: "+cost+" metal."); return; }
            metal-=cost; batLevel++; Notify("Bate mejorado.");
        }
        private void RepairHouse()
        {
            if(!NearBench() || wood<2 || houseHp>=houseMax) { Notify("Reparar requiere daño, mesa y 2 madera."); return; }
            wood-=2; houseHp=Mathf.Min(houseMax,houseHp+35); Notify("Casa reparada.");
        }
        private void Notify(string value){message=value;messageTime=4;}
        private void OnGUI()
        {
            float scale=Mathf.Clamp(Screen.height/800f,.75f,1.5f);
            Matrix4x4 previous=GUI.matrix;
            GUI.matrix=Matrix4x4.Scale(new Vector3(scale,scale,1));
            var panel=new Rect(16,16,340,210);
            GUI.Box(panel,"ZOMBILANDER");
            GUI.Label(new Rect(30,45,300,24),"Oleada "+wave+" | "+(phase==Phase.Preparation?"Preparación":phase==Phase.Horde?"Horda":"Derrota"));
            GUI.Label(new Rect(30,69,300,24),"Vida: "+Mathf.CeilToInt(playerHp)+" / 100");
            GUI.Label(new Rect(30,93,300,24),"Casa: "+Mathf.CeilToInt(houseHp)+" / "+houseMax);
            GUI.Label(new Rect(30,117,300,24),"Madera: "+wood+" | Metal: "+metal+" | Bajas: "+kills);
            GUI.Label(new Rect(30,141,310,24),phase==Phase.Preparation?"Noche en "+Mathf.CeilToInt(remaining)+" s  [Enter]": "Enemigos restantes: "+(pending+enemies.Count));
            GUI.Label(new Rect(30,165,310,24),"WASD mover | Ratón apuntar | Clic atacar");
            GUI.Label(new Rect(30,189,320,24),"Mesa: E casa / Q bate / F reparar");
            if(messageTime>0) GUI.Box(new Rect(16,234,360,32),message);
            if(paused || phase==Phase.Defeat)
            {
                float w=Screen.width/scale,h=Screen.height/scale;
                GUI.Box(new Rect(w/2-160,h/2-55,320,110),paused?"PAUSA":"FIN DE PARTIDA");
                GUI.Label(new Rect(w/2-135,h/2-10,300,28),paused?"Esc para continuar":"Oleada "+wave+" | R para reiniciar");
            }
            GUI.matrix=previous;
        }
    }
}
