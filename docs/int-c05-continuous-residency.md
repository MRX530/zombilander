# INT-C05 — Bounded continuous-interior residency

Base: 5c58e3e4e4830bb1bf514ded133b612a05cdf0a0, feat/continuous-interiors.

## Behavior

- Occupied authored pilot homes can hibernate beyond 26 m, before streaming removes their chunk. The actual interior nodes and cutaway are released, the original exterior is restored, and bounded data-only records stay in the authoritative zombie/survivor population. Empty homes retain the existing 13 m release policy.
- Residents resume at their exact local position, floor, identity, health, and selected navigation/loot state, including progress along the physical stair. Pending combat windup is deliberately reset and paths are rebuilt instead of serialized. Indoor simulation is suspended while hibernating; remote exterior AI must not simulate or duplicate these occupants.
- Outside saves now persist compact occupancy records; old saves without these records remain supported. The staged validator rejects malformed and over-capacity records. Existing restrictions on saving the player while indoors are unchanged.
- Broad-phase doorway checks reject actors outside 2 m before local-coordinate transforms. No navigation grid rebuild occurs unless its signature changes. Pending hibernated residents take priority over new admissions. Current-house refuge actions are no longer blocked by distant reservations.
- Scope: two authored pilots, seed 194, with three zombies/two survivors per home and one experimental stair traveller. No geometry changes to R15/R21. Blue R12 is still unavailable. The vertical prototype remains opt-in except when a saved upstairs/stair occupant requires restoration. No main merge.

## Validation

Godot 4.7.2; headless Linux and graphical Mesa llvmpipe (software). Tests:

- `continuous_residency_play.gd`: 30 headless checks including actual chunk population unload/reload, remote suspension, stair progress and fresh scene reconstruction from a validated snapshot. The graphical variant adds a screenshot check. Use `-- --output=/path` with a graphical renderer.
- `continuous_horde_budget.gd`: 30 distinct real generated zombie IDs repositioned into a deterministic stress fixture, 600 adapter ticks, normal outdoor population simulation at 20 Hz. Six checks, zero failures; max three admitted; no duplicate IDs; zero grid rebuilds. Isolated run: adapter mean 0.343318 ms, p95 0.400 ms, max 46.489 ms. Measures adapter CPU time only; not whole-frame time or FPS. Peak latency remains a concern. A simultaneous graphical run was more expensive and is not a valid isolated comparison.
- Eleven suites passed: continuous_house_play, continuous_portal_play, continuous_stairs_play, continuous_vertical_ai_play, continuous_vertical_live_play, continuous_tile_play, continuous_tile_portal_play, continuous_multi_house_play, open_world_persistence, open_world_remote_scheduler, open_world_optimization.

## Remaining validation

Windows/GTX 1070 performance and visual art for a production two-storey home are not certified. The narrow doorway cap is a deliberate pilot budget, not proof that a large horde fits into a home. Hibernation freezes indoor actors rather than simulating remote indoor combat and needs. The system covers only the two authored pilots, not all buildings or seeds.
