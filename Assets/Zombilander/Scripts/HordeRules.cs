using UnityEngine;

namespace Zombilander
{
    public static class HordeRules
    {
        public const int MaximumAlive = 40;
        public static int Count(int wave) => Mathf.Clamp(4 + wave * 3, 7, 100);
        public static float Health(int wave) => 28f + 6f * Mathf.Clamp(wave, 1, 30);
        public static float SpawnInterval(int wave) => Mathf.Max(0.5f, 1.6f - wave * 0.08f);
        public static int HouseUpgradeCost(int level) => 5 + level * 3;
        public static int BatUpgradeCost(int level) => 4 + level * 3;
        public static float BatDamage(int level) => 25 + 12 * level;
    }
}
