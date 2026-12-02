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

## Ordered backlog (each gate requires CI plus targeted manual review)
| Phase | Modules | Deliverable / acceptance |
|---|---|---|
| QA01 | M01/M02/M19/M20/M25 | Correct grip, clip selection, no floating weapon; captures idle/walk/run/windup/contact/recovery, all 4 rigs, PC/touch. |
| QA02 | M01/M02/M22 | Camera/input alignment; collision, dodge, readable attacks, minimal HUD; no missed touch taps or click-through. |
| QA03 | M02/M03/M18 | Hordes: 10 wave matrix, 3 difficulties, fair spawns, warnings, enemy variety; no forced factions. Measure success, damage, time, resources. |
| QA04 | M03/M09/M10/M11/M14 | Open-world difficulty independent of hordes: configurable action/scarcity/population; early loot route; survival needs vs day length; finite resources, no arbitrary spawning. |
| QA05 | M06/M07/M19 | One complete tropical residential block: distinct houses/colmado/pharmacy, accessible doors, windows, rooms, loot containers, matching collision/navigation; quality rather than count. |
| QA06 | M19/M20/M21 | Visual pass on survivors/zombies, weapon profiles, vehicles, furnishings, vegetation; material palette; footsteps, wind, rain, contextual sounds. Audit licenses, rig, animation, scale, triangle/material/texture costs; replace models only when better in same camera and measured budget. |
| QA07 | M04/M05/M12/M15/M23 | AI12 integrated profiling, NPC roles, visible routines, threat response, finite encounters, faction consequences, wildlife; distant aggregate simulation. |
| QA08 | M08/M11/M13/M14 | Repair, barricade, crafting, shelter, transport and economy connected to loot and decisions; defer complex destruction and NPC driving. |
| QA09 | M16/M17/M18/M22 | Tutorial, progression, meaningful objectives, horde unlocks and open-world narrative, map and accessibility. |
| QA10 | M23/M24/M25/M26 | 30–60 min phone/PC soak, movement through chunks, combat crowds, save interruption and migrations, export, licensing. |

## Difficulty targets (provisional, not implemented)
- Normal open-world standard zombie: 2–3 basic bat hits, upgraded weapons differentiated by reach, speed, stagger, weight, durability; avoid universal one-hit upgrades.
- Initial 10 minutes: a safe orientation route, then 1–2 isolated threats, a reachable food/water source, escape path; not guaranteed drops everywhere.
- Difficult zones: higher population in town centers/high-value sites, smaller rural groups, environmental signals before risk, finite migration from existing individuals. No artificial reinforcement based on player HP. Safe starting area must not mean permanent immunity.
- Hordes: tutorial wave readable; upgrades should improve odds; bosses expose windows rather than HP inflation. Test no-upgrade and expected-upgrade runs. Separate easy/normal/hard reward and threat tuning.
- Telemetry per seed/difficulty: kills, injuries, misses, damage sources, hunger/thirst, supplies acquired/consumed, elapsed time, abandoned routes, deaths, frame intervals. Run fixed seeds plus varied seeds; human tests decide final tuning.
- Target mobile 60 FPS average, p95 <=20 ms (stretch p95 <=16.7 ms), record p99, stalls, memory and thermals. Compare same seed, route and graphics settings. Prior baseline 59.53 FPS/p95 29.21 ms is not new validation.

## Reference sources
- Godot BoneAttachment3D: https://docs.godotengine.org/en/stable/classes/class_boneattachment3d.html (bone-following after skeleton update).
- Godot humanoid retargeting: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html
- Current CC0 pack: https://quaternius.com/packs/zombieapocalypsekit.html
- State of Decay 2 independent difficulty dimensions: https://support.stateofdecay.com/hc/en-us/articles/360050372151-Update-21-Patch-Notes
- Design comparisons from previous audit: Project Zomboid (survival and finite population), 7 Days to Die (defense), Kenshi/RimWorld (agents and communities), Free Fire standard (mobile art target, not equivalence).

## Validation status
Static review of selected source files, native glTF metadata and existing tests. No engine/device execution in this authoring environment; CI pending. No new models, combat balance or simulation changes yet. Avoid merging to main before review.