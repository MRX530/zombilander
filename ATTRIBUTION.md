# Third-party assets
The source code is MIT. The bundled characters retain their respective CC0 licenses.

- Survivor: Quaternius Toon Shooter Game Kit, Worker Male. CC0: https://quaternius.com/packs/toonshootergamekit.html
- Zombie: Kenney Graveyard Kit, Zombie. CC0: https://kenney.nl/assets/graveyard-kit
- Source mirror: https://github.com/Touhid-HZ/shooter-asset-library pinned at 1009454e3be1490de7e25a14191a3f3248b06a6d. Git blob hashes verified by tools/fetch_assets.py.
- Characters are stylized, not semi-realistic. Jake was not included because original-file redistribution permission was not verified.

- Kenney texture atlas: https://github.com/shorepine/kenney pinned at 3694c6879e487c108f55677be7dd2ca75b07cc3b; the zombie GLB is byte-identical to the first mirror.

- Apocalypse models and animations: Quaternius Zombie Apocalypse Kit, CC0 1.0, https://quaternius.com/packs/zombieapocalypsekit.html. Mirror https://github.com/agentkaerf/FreeModels pinned at db3df04d1e4714298a09510b26fb6de6645138a2. Exact Git blob hashes and embedded dependencies verified by tools/fetch_apocalypse.py.

- Vehicles: Quaternius Zombie Apocalypse Kit pickup, sports car and truck, CC0, same pinned mirror and verified hashes. Original geometry and materials retained; world scale and color adjusted.

- Wildlife: Quaternius CC0 models, dog (Zombie Apocalypse Kit), chicken and pig (Cube World). Self-contained glTF with embedded textures and animation clips. Source mirror https://github.com/agentkaerf/FreeModels; source blob IDs: dog 9d4d99c85af7de68465733d93554f90040ec6420, chicken bd923d570d4b6f974365754c3b85b8a17772154b, pig cfdb503b64f65674bee970ec94c7207e395e58e4.

- GFX04/GFX05: Quaternius Zombie Apocalypse Kit (CC0), German shepherd, barrel, streetlight and traffic barrier. Embedded glTF data from pinned mirror https://github.com/agentkaerf/FreeModels/tree/db3df04d1e4714298a09510b26fb6de6645138a2 . Source files: Zombie Apocalypse Kit - March 2024/Characters/glTF/Characters_GermanShepherd.gltf; Zombie Apocalypse Kit - March 2024/Environment/glTF/Barrel.gltf; Zombie Apocalypse Kit - March 2024/Environment/glTF/StreetLights.gltf; Zombie Apocalypse Kit - March 2024/Environment/glTF/TrafficBarrier_1.gltf.

### Quaternius — Stylized Nature MegaKit (Standard FREE)
CC0 1.0. Original: https://quaternius.com/packs/stylizednaturemegakit.html ; free catalog: https://poly.pizza/bundle/Stylized-Nature-MegaKit-T34GZFA0fm . Pinned mirror: https://github.com/agentkaerf/FreeModels/tree/db3df04d1e4714298a09510b26fb6de6645138a2 . Five models (Grass_Common_Short, Grass_Wispy_Short, Fern_1, Bush_Common, Rock_Medium_1), textures and original license verified by tools/fetch_nature.py. No paid pack content. Runtime normalization only.

### GFX05 environment expansion — Quaternius CC0 standard packs
Stylized Nature MegaKit (CommonTree_5, Pine_5); Medieval Village MegaKit Standard (Roof_RoundTiles_6x6, Prop_Vine1, Prop_Crate, Prop_WoodenFence_Single); Zombie Apocalypse Kit March 2024 (TrashBag_1, Pallet_Broken, CinderBlock, Wheels_Stack). Original licenses and dependencies pinned to agentkaerf/FreeModels db3df04d1e4714298a09510b26fb6de6645138a2 in tools/fetch_nature.py. Original creator: https://quaternius.com/. No premium content. Runtime mesh normalization and palette adaptation only.

### GFX06 — realistic infected (CC BY 4.0)
"Animated Zombie Characters Walking Dead loop" by LasquetiSpice: https://sketchfab.com/3d-models/animated-zombie-characters-walking-dead-loop-8088449c35634de18cbf531c58544f26 ; https://creativecommons.org/licenses/by/4.0/ . Four modified variants (gent, cop, punk, convict) from zees-games/game-zombie-zone pinned at a9246bac91750db30351ee6093df7805bf96e0d6; optimized mesh, rebaked textures and rig by their project, CC0 Quaternius animation base. Zombilander adjusts scale and playback only. Full credit in assets/models/infected_ccby/CREDITS.md.

### GFX07 — photographic terrain surfaces (CC0)
ambientCG (Lennart Demes and contributors): Grass004, Ground037, Asphalt012, https://ambientcg.com/ ; CC0 1.0 https://creativecommons.org/publicdomain/zero/1.0/ . Original 1K JPG copies re-encoded by Zombie Zone, pinned at a9246bac91750db30351ee6093df7805bf96e0d6; nine color, OpenGL normal and roughness maps verified in tools/fetch_surface_materials.py. Runtime blending and grading by Zombilander. See assets/textures/terrain_cc0/CREDITS.md.

### GFX08 — vehicles and architecture (CC0)
Kenney Car Kit 3.1 (truck, sedan, delivery, detached door, bumper and tire), https://kenney.nl/assets/car-kit ; CC0 https://creativecommons.org/publicdomain/zero/1.0/ . Original license and models from pinned zees-games/game-zombie-zone a9246bac91750db30351ee6093df7805bf96e0d6; checksum verification in tools/fetch_vehicles.py. Additional ambientCG CC0 architectural materials (Planks039, Plaster003, Bricks097, Metal063) sourced as 1K JPG copies from the same pinned repository; hashes in tools/fetch_surface_materials.py. All free; runtime grading and normalization only.

### INT01 — Kenney Furniture Kit 2.1 (CC0)
https://kenney.nl/assets/furniture-kit ; https://creativecommons.org/publicdomain/zero/1.0/ . 20 models from pinned zees-games/game-zombie-zone a9246bac91750db30351ee6093df7805bf96e0d6, original license retained in assets/models/furniture_cc0. Runtime fit and color grading only.

### Internal green-house domestic props (CC0)
- https://polyhaven.com/a/plastic_monobloc_chair_01
- https://polyhaven.com/a/plastic_crate_01
- https://polyhaven.com/a/garden_hose_wall_mounted_01
- License: https://polyhaven.com/license. Download manifest: assets/models/house_domestic_cc0/manifest.json.

- Tile house candidate: Roof 09, Poly Haven (CC0), https://polyhaven.com/a/roof_09 — individual tile surface crops; source hashes in assets/models/house_tile_variant/source-lock.json.

## Phase C external architecture
- **Boarded-Up House**, vinish.dev — https://vinish.dev/free-3d-models/abandoned-buildings — [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Original GLB retained; runtime changes: uniform scale, rotation, roof/wall weathering. Source SHA-256: `c04a10a5b1f8874353ce0d781a5c82ea9990568545e5f942c3e51f61b9977e8b`.

- **Abandoned Diner**, **Abandoned Storefront**, **Derelict Warehouse** — vinish.dev, https://vinish.dev/free-3d-models/abandoned-buildings — CC BY 4.0 https://creativecommons.org/licenses/by/4.0/. Runtime changes: uniform scale and rotation; original GLBs retained. SHA-256 recorded by CI and pending pinning.

Verified source SHA-256:
- abandoned-diner: `b0addb011a32620e9f3cde3fc5b8a489e1621648c98f414849eb9f1dffaefe39`
- abandoned-storefront: `c97225de7af6ec8fa53c0df3ce1c41cdc174fdd86416bcff78a15a09b18b95ae`
- derelict-warehouse: `3f05a1899f30bc4a36daa65deb9d375504c4ca71848bbdac39a387058c1e860e`

- **Abandoned Gas Station** — vinish.dev, https://vinish.dev/free-3d-models/abandoned-buildings, CC BY 4.0. Runtime: scale, rotation, independent overhead visibility, mesh-derived simplified pedestrian colliders. SHA-256 to pin after first CI acquisition.

- abandoned-gas-station: `586705cb2478118865f24069ccc2b21fb3f97cc42b6c7ae3ff9fd14ac0985a5e` (verified source SHA-256).

### C4 candidates (CC BY 4.0, vinish.dev)
- abandoned-school — https://vinish.dev/free-3d-models/abandoned-buildings — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation; original source SHA-256 pending CI acquisition.
- abandoned-hospital — https://vinish.dev/free-3d-models/abandoned-buildings — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation; original source SHA-256 pending CI acquisition.
- abandoned-motel — https://vinish.dev/free-3d-models/abandoned-buildings — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation; original source SHA-256 pending CI acquisition.
- abandoned-factory — https://vinish.dev/free-3d-models/abandoned-buildings — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation; original source SHA-256 pending CI acquisition.
- abandoned-apartment-block — https://vinish.dev/free-3d-models/abandoned-buildings — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation; original source SHA-256 pending CI acquisition.
- collapsed-shack — https://vinish.dev/free-3d-models/abandoned-buildings — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation; original source SHA-256 pending CI acquisition.
- modern-house — https://vinish.dev/free-3d-models/houses — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation, runtime weathering; original source SHA-256 pending CI acquisition.
- bungalow — https://vinish.dev/free-3d-models/houses — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation, runtime weathering; original source SHA-256 pending CI acquisition.
- stone-cottage — https://vinish.dev/free-3d-models/houses — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation, runtime weathering; original source SHA-256 pending CI acquisition.
- container-home — https://vinish.dev/free-3d-models/houses — https://creativecommons.org/licenses/by/4.0/ — uniform scale/rotation, runtime weathering; original source SHA-256 pending CI acquisition.

C4 original SHA-256 digests verified by run 47558192909 and enforced by tools/fetch_c4_buildings.py. C5 reuses the same credited GLBs at scale 1.0.
