using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Zombilander
{
    public sealed class HordeGame : MonoBehaviour
    {
        private enum Phase { Menu, Preparation, Horde, Defeat }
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
        private AlphaAudio audio;
        private int difficulty=1;
        private float hitFlash;
        private GUIStyle titleStyle, labelStyle, buttonStyle;
        private const float Limit = 17.5f;
        private const float AttackRange = 2.25f;

        private void Start()
        {
            Application.targetFrameRate = 60;
            BuildWorld();
            audio=gameObject.AddComponent<AlphaAudio>();
            phase=Phase.Menu;
            Notify("Alpha 0.1");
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
            view.nearClipPlane=.1f; view.farClipPlane=80f;
            RenderSettings.fog=true; RenderSettings.fogColor=view.backgroundColor;
            RenderSettings.fogMode=FogMode.Linear; RenderSettings.fogStartDistance=30; RenderSettings.fogEndDistance=57;
            RenderSettings.ambientMode=UnityEngine.Rendering.AmbientMode.Flat;
            sun = new GameObject("Sun").AddComponent<Light>();
            sun.type=LightType.Directional; sun.transform.rotation=Quaternion.Euler(48,-35,0);
            sun.shadows=LightShadows.Soft; sun.intensity=1.15f;
            RenderSettings.ambientLight=new Color(.48f,.49f,.50f);
            // Lightweight outdoor details, kept out of the navigation area.
            for(int i=0;i<10;i++)
            {
                float z=-15+i*3.2f;
                Box("Grass verge",new Vector3(-17.7f,.02f,z),new Vector3(.48f,.04f,2.8f),new Color(.18f,.23f,.13f),false);
                Box("Grass verge",new Vector3(17.7f,.02f,z),new Vector3(.48f,.04f,2.8f),new Color(.18f,.23f,.13f),false);
            }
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
            attackCooldown=.25f;
            sun.color=new Color(1,.89f,.73f); sun.intensity=1.3f;
            RenderSettings.ambientLight=new Color(.55f,.58f,.59f);
            // Limit unused stockpiles; every new day provides a fixed budget.
            foreach(var item in pickups) if(item.Root!=null) Destroy(item.Root.gameObject);
            pickups.Clear();
            for(int i=0;i<12;i++)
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
            phase=Phase.Horde; pending=HordeRules.Count(wave,difficulty); nextSpawn=0;
            audio.Play(AlphaAudio.Cue.Horde);
            sun.color=new Color(.52f,.65f,1); sun.intensity=.65f;
            RenderSettings.ambientLight=new Color(.30f,.33f,.40f);
            Notify("¡Se acerca la horda!");
        }

        private void Update()
        {
            if(phase==Phase.Menu) return;
            if(phase==Phase.Defeat)
            {
                if(Input.GetKeyDown(KeyCode.R)) Restart();
                return;
            }
            if(Input.GetKeyDown(KeyCode.Escape)) SetPaused(!paused);
            if(paused) return;
            float dt=Time.deltaTime;
            messageTime=Mathf.Max(0,messageTime-dt);
            hitFlash=Mathf.Max(0,hitFlash-dt);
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
                    phase=Phase.Defeat; playerVisual.Die(); audio.Play(AlphaAudio.Cue.Defeat);
                    PlayerPrefs.SetInt("Zombilander.BestWave",Mathf.Max(wave-1,PlayerPrefs.GetInt("Zombilander.BestWave",0))); PlayerPrefs.Save();
                }
                else if(pending==0 && enemies.Count==0)
                {
                    PlayerPrefs.SetInt("Zombilander.BestWave",Mathf.Max(wave,PlayerPrefs.GetInt("Zombilander.BestWave",0))); PlayerPrefs.Save();
                    wood+=2; metal++; playerHp=Mathf.Min(100,playerHp+20); wave++; audio.Play(AlphaAudio.Cue.Upgrade); BeginDay();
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
            attackCooldown=.65f; playerVisual.Strike(); audio.Play(AlphaAudio.Cue.Swing);
            for(int i=enemies.Count-1;i>=0;i--)
            {
                var e=enemies[i];
                Vector3 delta=e.Root.position-player.position; delta.y=0;
                if(delta.sqrMagnitude>AttackRange*AttackRange || Vector3.Dot(player.forward,delta.normalized)<.35f) continue;
                if(CrossesHouse(player.position,e.Root.position)) continue;
                e.Hp-=HordeRules.BatDamage(batLevel); e.Visual.Flash(); audio.Play(AlphaAudio.Cue.Hit);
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
            enemies.Add(new Enemy{Root=root,Visual=new CharacterVisual(root,true),Hp=HordeRules.Health(wave,difficulty)});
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
                    else if(!InHouse(new Vector3(next.x,0,p.z),.25f)) e.Root.position=new Vector3(next.x,0,p.z);
                    else if(!InHouse(new Vector3(p.x,0,next.z),.25f)) e.Root.position=new Vector3(p.x,0,next.z);
                    if(direction.sqrMagnitude>.01f) e.Root.rotation=Quaternion.LookRotation(direction);
                    e.Visual.Animate(.6f,dt,true);
                }
                else
                {
                    e.Visual.Animate(0,dt,true);
                    if(e.AttackCooldown<=0)
                    {
                        e.AttackCooldown=1.15f; e.Visual.Strike();
                        float damage=HordeRules.EnemyDamage(difficulty);
                        if(targetPlayer) { playerHp=Mathf.Max(0,playerHp-8*damage); hitFlash=.2f; audio.Play(AlphaAudio.Cue.Hit); }
                        else houseHp=Mathf.Max(0,houseHp-5*damage);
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
                audio.Play(AlphaAudio.Cue.Pickup);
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
            audio.Play(AlphaAudio.Cue.Upgrade); Notify("Casa reforzada.");
        }
        private void UpgradeBat()
        {
            int cost=HordeRules.BatUpgradeCost(batLevel);
            if(!NearBench() || metal<cost) { Notify("Acércate a la mesa: "+cost+" metal."); return; }
            metal-=cost; batLevel++; audio.Play(AlphaAudio.Cue.Upgrade); Notify("Bate mejorado.");
        }
        private void RepairHouse()
        {
            if(!NearBench() || wood<2 || houseHp>=houseMax) { Notify("Reparar requiere daño, mesa y 2 madera."); return; }
            wood-=2; houseHp=Mathf.Min(houseMax,houseHp+35); audio.Play(AlphaAudio.Cue.Upgrade); Notify("Casa reparada.");
        }
        private void Notify(string value){message=value;messageTime=4;}
        private void SetPaused(bool value)
        {
            paused=value;
            playerVisual.SetPaused(value);
            foreach(var enemy in enemies) enemy.Visual.SetPaused(value);
        }

        private void Restart()
        {
            SceneManager.LoadScene(SceneManager.GetActiveScene().name);
        }

        private void StartMatch(int level)
        {
            difficulty=Mathf.Clamp(level,0,2);
            BeginDay();
        }

        private static void Fill(Rect rect,Color color)
        {
            Color previous=GUI.color;
            GUI.color=color;
            GUI.DrawTexture(rect,Texture2D.whiteTexture);
            GUI.color=previous;
        }

        private void Bar(Rect rect,float fraction,Color color,string label)
        {
            Fill(rect,new Color(.05f,.06f,.07f,.95f));
            Fill(new Rect(rect.x,rect.y,rect.width*Mathf.Clamp01(fraction),rect.height),color);
            GUI.Label(new Rect(rect.x+7,rect.y,rect.width-14,rect.height),label,labelStyle);
        }

        private void OnGUI()
        {
            if(titleStyle==null)
            {
                titleStyle=new GUIStyle(GUI.skin.label){fontSize=26,fontStyle=FontStyle.Bold,alignment=TextAnchor.MiddleCenter};
                labelStyle=new GUIStyle(GUI.skin.label){fontSize=13,alignment=TextAnchor.MiddleLeft};
                buttonStyle=new GUIStyle(GUI.skin.button){fontSize=15,fontStyle=FontStyle.Bold};
            }
            float scale=Mathf.Min(Screen.width/900f,Screen.height/620f);
            Matrix4x4 previous=GUI.matrix;
            GUI.matrix=Matrix4x4.Scale(new Vector3(scale,scale,1));
            float w=Screen.width/scale,h=Screen.height/scale;
            if(phase==Phase.Menu)
            {
                Fill(new Rect(0,0,w,h),new Color(.035f,.045f,.05f,.80f));
                float x=w/2-190,y=h/2-180;
                GUI.Label(new Rect(x,y,380,52),"ZOMBILANDER",titleStyle);
                GUI.Label(new Rect(x+20,y+54,340,28),"ALPHA 0.1   |   Defiende tu hogar",labelStyle);
                GUI.Label(new Rect(x+20,y+84,340,28),"Récord: "+PlayerPrefs.GetInt("Zombilander.BestWave",0)+" oleadas superadas",labelStyle);
                if(GUI.Button(new Rect(x+20,y+120,340,46),"Fácil",buttonStyle)) StartMatch(0);
                if(GUI.Button(new Rect(x+20,y+176,340,46),"Normal",buttonStyle)) StartMatch(1);
                if(GUI.Button(new Rect(x+20,y+232,340,46),"Difícil",buttonStyle)) StartMatch(2);
                GUI.Label(new Rect(x+20,y+288,340,32),"WASD · Ratón · Clic izquierdo",labelStyle);
                if(GUI.Button(new Rect(x+20,y+332,340,38),"Salir",buttonStyle)) Application.Quit();
                GUI.matrix=previous; return;
            }
            if(hitFlash>0) Fill(new Rect(0,0,w,h),new Color(.7f,.04f,.03f,hitFlash*.5f));
            Fill(new Rect(14,14,320,222),new Color(.045f,.055f,.065f,.92f));
            GUI.Label(new Rect(26,22,296,28),"OLEADA "+wave+"  /  "+(phase==Phase.Preparation?"DÍA":phase==Phase.Horde?"NOCHE":"DERROTA"),labelStyle);
            Bar(new Rect(26,56,296,25),playerHp/100,new Color(.40f,.15f,.14f),"Vida   "+Mathf.CeilToInt(playerHp)+" / 100");
            Bar(new Rect(26,87,296,25),houseHp/houseMax,new Color(.25f,.37f,.28f),"Casa   "+Mathf.CeilToInt(houseHp)+" / "+houseMax);
            GUI.Label(new Rect(26,116,296,28),"Madera "+wood+"   Metal "+metal+"   Bajas "+kills,labelStyle);
            GUI.Label(new Rect(26,143,296,28),"Casa Nv. "+houseLevel+"  |  Bate Nv. "+batLevel,labelStyle);
            GUI.Label(new Rect(26,170,296,28),phase==Phase.Preparation?"Noche en "+Mathf.CeilToInt(remaining)+" s  [Enter]":"Enemigos restantes: "+(pending+enemies.Count),labelStyle);
            GUI.Label(new Rect(26,197,296,28),"Esc: pausa   |   Clic: atacar",labelStyle);
            if(messageTime>0) { Fill(new Rect(14,244,350,36),new Color(.04f,.05f,.06f,.94f)); GUI.Label(new Rect(22,244,336,36),message,labelStyle); }
            if(phase==Phase.Preparation && NearBench())
            {
                Fill(new Rect(w-320,h-142,306,128),new Color(.04f,.05f,.06f,.94f));
                GUI.Label(new Rect(w-308,h-136,292,28),"MESA DE TRABAJO",labelStyle);
                GUI.Label(new Rect(w-308,h-107,292,24),"E  Casa: "+HordeRules.HouseUpgradeCost(houseLevel)+" madera + 1 metal",labelStyle);
                GUI.Label(new Rect(w-308,h-82,292,24),"Q  Bate: "+HordeRules.BatUpgradeCost(batLevel)+" metal",labelStyle);
                GUI.Label(new Rect(w-308,h-57,292,24),"F  Reparar: 2 madera",labelStyle);
            }
            if(paused || phase==Phase.Defeat)
            {
                Fill(new Rect(0,0,w,h),new Color(.02f,.025f,.03f,.80f));
                float x=w/2-165,y=h/2-110;
                GUI.Label(new Rect(x,y,330,45),paused?"PAUSA":"FIN DE PARTIDA",titleStyle);
                if(!paused) GUI.Label(new Rect(x+15,y+48,300,30),"Oleada "+wave+"  |  Bajas "+kills,labelStyle);
                if(paused && GUI.Button(new Rect(x,y+64,330,45),"Continuar",buttonStyle)) SetPaused(false);
                if(!paused && GUI.Button(new Rect(x,y+85,330,45),"Volver al menú [R]",buttonStyle)) Restart();
                if(paused && GUI.Button(new Rect(x,y+120,330,45),"Abandonar partida",buttonStyle)) Restart();
            }
            GUI.matrix=previous;
        }
    }
}
