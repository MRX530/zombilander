using UnityEngine;

namespace Zombilander
{
    public static class HordeRules
    {
        public const int MaximumAlive = 40;
        public static int Count(int wave,int difficulty=1)
        {
            int d=Mathf.Clamp(difficulty,0,2);
            return Mathf.Clamp(4+Mathf.Clamp(wave,1,50)*3+(d-1)*3,4,100);
        }
        public static float Health(int wave,int difficulty=1)
            => (28f+6f*Mathf.Clamp(wave,1,30))*(.8f+.2f*Mathf.Clamp(difficulty,0,2));
        public static float EnemyDamage(int difficulty)=>.75f+.25f*Mathf.Clamp(difficulty,0,2);
        public static float SpawnInterval(int wave)=>Mathf.Max(.5f,1.6f-Mathf.Clamp(wave,1,50)*.08f);
        public static int HouseUpgradeCost(int level)=>5+Mathf.Clamp(level,0,1000)*3;
        public static int BatUpgradeCost(int level)=>4+Mathf.Clamp(level,0,1000)*3;
        public static float BatDamage(int level)=>25+12*Mathf.Clamp(level,0,1000);
    }
}
