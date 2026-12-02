# QA01 — Integrated alpha audit / recovery plan

Baseline: `c6e683a59ec393e1090564a597bf931ef887e6af` (AI11). Scope: horde and experimental open world, Godot, desktop and iPhone. Repository inspection is static, not a human playthrough. Preserve mode separation, saves, original asset licenses and deterministic seeds. No claims of device validation.

## Verified findings

- P0 weapon grip: all four native survivor glTFs use Middle1.L; Matt's embedded WoodenBat_Saw has local translation (0.01157086, 0.10461412, -0.04577640) and quaternion (0.43331832, 0.55688697, 0.43980914, 0.55558991). The standalone bat, axe and spear have +Z longitudinal axes and grip-local origins; previous centering and replacing rotation with bone basis discarded these authored properties. QA01 preserves origin, aligns to authored grip and updates after skeleton pose; axe/spear are initial shared-rig calibration, require screenshots. No character replacement yet.
- P0 open-world combat: zombies have 60 HP, 12 damage, 0.40 s telegraph and 1 s recovery. Bat 30, reinforced bat 45, axe 50, spear 34 damage: all require two hits at full HP, so upgrades have weak differentiation against standard zombies. Bat reach 2 m; zombie reach 1.45 m. Test real input, hit window, stagger and retreat before changing HP.
- P0 world needs: starting hunger/thirst 15; hunger +0.065/s reaches 100 in ~21.8 min; thirst +0.095/s reaches 100 in ~14.9 min without sprint or modifiers; sprint +0.18/s reaches 100 in ~7.9 min. One game day = 20 real minutes. At zero food/water HP drains 0.8/s; one drink reduces thirst 50. Rebalance against supplies and travel, not in isolation.
- P0 interior: interior_room.gd is one generic 6x6 room; exterior pauses. Need layout by building type, door threshold, persistent containers and safe exterior progression. Do not replace hundreds of buildings with costly meshes before verifying one complete playable block.
- P1 generation: chunk_generator.gd creates 0–5 zombies for road chunks, 0–2 otherwise, independently of building type. Preserve finite population and IDs; new seed/version needed for changes to population generation, no duplicate respawns.
- P1 horde: Rules level counts 7,10,13,16,19,22,25,28,31,34; difficulty adds/removes 3 before modifiers. Normal enemy HP from 34 at wave 1 to 88 at wave 10, versus bat damage 35+13*level. Colossus 5.2x HP. Validate actual spawn composition, upgrades, resources, and kill time across all 10 waves.
- P0 tests: previous apocalypse_assets.gd verified weapon existence, not attachment; new regression checks all four survivor rigs, three melee weapons, poses and grip orientation. This is a mathematical check, not proof that fingers visually close around handle.
- AI01–AI11 are present; integrated profiling and long-run human/device verification remain required. README includes old experimental milestones; replace misleading status only after validating current behavior.

## Active audit superseded

The previous expansion backlog is withdrawn at the owner's request (2026-12-02). Do not add gameplay systems, content, maps, weapons, factions, NPC capabilities, progression, tutorials or mechanics while stabilization is active. Existing systems remain in place. The verified findings above are historical evidence; priorities and acceptance criteria are now maintained in [stabilization audit](stabilization-audit.md).

QA01 and QA02 GitHub Actions passed; device and subjective gameplay validation are still outstanding. Prior proposed features are intentionally removed from the active plan. Existing fixes may be revised or reverted if they regress playability. No main merge.
