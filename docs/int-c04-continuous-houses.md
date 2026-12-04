# INT-C04 — Continuous authored residential pilots

Base cfb99106a71305ce11265699274f28479cef0911, branch feat/continuous-interiors.

- Seed 194: green R15 (`building:-1:0:3`) and clay R21 (`building:-1:0:0`), with their original authored asset files and structural collision volumes unchanged.
- Each has its own real floor transform, entrance ramp, door state, original-site inventory/loot and cutaway. The clay roof, eaves and canopy are hidden only while inside; its far facade comes from the authored mesh, its courtyard remains visible. Non-indexed surfaces are supported.
- Nearest presented supported property is selected with hysteresis; interaction can explicitly select the entrance. Empty rooms may unload, occupied rooms can remain live when switching houses. Global reservation maps prevent duplicate admission and outdoor visual duplication. Parked-room door state is synchronized and parked encounters step alongside the focused one.
- The C03 experimental stair system remains opt-in on the green pilot only. Do not claim that either single-storey exterior is a finished two-storey house.
- Legacy rooms remain supported for all other sites/seeds and when the continuous feature flag is disabled. The legacy clay test explicitly disables this flag; physical traversal is separately tested.

## Reproduce
Run Godot 4.7.2 GL Compatibility. Headless tests: `continuous_tile_play.gd`, `continuous_tile_portal_play.gd`, `continuous_multi_house_play.gd`, existing C01-C03 and house compatibility suites. `continuous_tile_play.gd` takes `-- --output=/path` in a graphical session.

## Limitations
This is a two-property pilot, not all procedural residences. On actual chunk unload the legacy actor-release policy remains; exact persisted indoor NPC floor/position and large-horde performance belong to C05. No real GPU/Windows performance certification. Blue R12 exact source is unavailable; do not substitute or claim integration of that variant. No main merge.
