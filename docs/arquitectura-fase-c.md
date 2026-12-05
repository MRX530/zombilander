# C1 — external architecture trial
Base R4: 222ec6130bab5fd52bac52ee7c91f4dcfd5a7399. Phase B remains unchanged and was not artistically certified.
Candidate: **Boarded-Up House** by vinish.dev, https://vinish.dev/free-3d-models/abandoned-buildings, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). No modifications to the source file. The author describes a closed shell; door separation and actual imported geometry await inspection. Advertised 4,857 triangles. No 8,000-triangle floor for decorative shells.
The download path is inferred from the published model thumbnail and must be verified by CI (GLB magic, lengths, embedded resources, SHA-256); it is not yet confirmed. The ZIP includes the unmodified source GLB and measured manifest if download succeeds.
The candidate exists only in the review process: no production spawn, collision changes, IDs, persistence, or replacement of approved buildings. A safe flat parcel near the approved green reference is required; if none exists, fail rather than overlap. Normal gameplay camera, seed 194, 960x540, quality 2, fixed day/night; wider joint views are support views. Baseline and candidate use identical camera locations. Run existing ten regression suites without modification. Review the actual PNG files before any 7/10 decision. No performance claims on physical GTX 1070.

## C1 R2
Run 47528368784 confirmed download, GLB import, 4857 triangles, one mesh, 17 materials, 14 textures, source bounds 10.06153 x 6.467843 x 11.8566 m; SHA256 c04a10a5b1f8874353ce0d781a5c82ea9990568545e5f942c3e51f61b9977e8b. No screenshots because no safe full-size parcel was found. Pin the downloaded hash. Search loaded chunks up to 96 m, using uniform residential scale 0.72, 0.65 or 0.60, preserving all clearance constraints. Report actual scale and dimensions; no production replacement. Run unchanged regressions even if the capture step fails. Await genuine new captures.

## C1 R3 — materials and surroundings
R2 run 47530151040 passed 10/10 existing suites and generated 8/8 captures. Imported original: 4,857 triangles, 17 surfaces/materials, 14 textures. Scale 0.72, dimensions 7.24 x 4.66 x 8.54 m. Same-view additional draw calls 51 in day and night (software runner, not GTX 1070). Art estimate 6.5/10; roof and clean siding lacked weathering and yard detail; panorama revealed loaded-world boundary. R3 preserves source GLB and geometry, adds localized opaque roof/wall weather shader retaining original albedo/normal maps, small low weeds within the already checked clearance, and closer joint support camera. Original and improved day/night captured at identical pose. Ten screenshots required. No production integration or artistic approval yet.

## C2 candidate source shortlist (not yet downloaded or approved)
- https://vinish.dev/free-3d-models/abandoned-buildings — CC BY 4.0; gas station, school, warehouse, hospital; credit per asset.
- https://polyhaven.com/license — CC0 human-authored scanned props/materials; priority for visual coherence.
- https://docs.ambientcg.com/license/ — CC0 PBR surfaces and props.
- https://scenecrate.com/free-3d-game-assets — CC0 sample buildings with doorways/colliders; verify each pack and Godot adaptation.
- https://mint.gg/free-3d-models/abandoned-house — advertised CC0 GLB, 19,056 triangles; verify provenance, LOD, actual asset and suitability before import.
- https://opengameart.org/content/unfinished-buildings — advertised CC0 unfinished buildings, interiors; verify original file and terms.
- https://kitpile.com/en/c/buildings — CC0/CC BY directory, verify original author and per-file license.
Reject noncommercial, editorial-only, incompatible redistribution or uncertain provenance. No automatic bulk imports. Keep regional Dominican architecture for later dedicated city; all new assets must be compared to the green reference at 7/10.

## C1 functional integration (pending CI)
Owner accepted R3 at 6.8/10, new minimum 6/10. Outside the pilot, generation allocates at most one additional closed-shell house with reserved slot 8, deterministic scale 0.60–0.72, road/lot/approach/terrain checks, and stable seed-derived ID. Existing parcels and the pilot remain unchanged. Chunk-owned shell, existing box collision and foundation, finite loot and separate instanced interior; no continuous doorway or physical interior in this source mesh. Fetch the exact pinned GLB before importing; missing source falls back to existing procedural shell. No claim of a validated integration until CI passes. C2 remains pending.

C1 accepted functional CI 47551907979: 17 checks, zero failures, ten regressions passed, day/night real screenshots at building:-1:-2:8. Foundation is conspicuous but nonblocking for alpha.
## C2 R1 (pending verification)
Adds diner, storefront and warehouse as one deterministic new commercial parcel (slot 9) in eligible chunks without C1, using measured import validation, closed shells, existing collision, terrain and instanced interior. C2 source digests must be pinned after first acquisition. No visual or functional approval until genuine evidence. Gas station deferred (open canopy needs separate collision).

## C2 R2
R1 CI 47552741769: C1, diner and storefront each passed 17/17 checks; six genuine PNGs, all ten regressions passed. Warehouse not generated on the restricted eight-position residential grid. R2 retains successful placements and tries a sparse, additional industrial grid when no commercial parcel was generated, including in chunks with C1 if clearance allows. Larger foundations permitted up to 0.85 m relief, within legacy 1.25 m limit; no terrain modification. All original downloads pinned to observed SHA-256. R2 pending Godot confirmation.

## C3 R1: open fuel station
C2 R2 CI 47554305396 passed all steps, including warehouse. C3 adds a new reserved slot 10 only if no C2 commercial parcel. Gas station uses source mesh geometry clipped to pedestrian height and merged raster boxes (0.32 m); the same rects feed NPC navigation. Roofs are excluded from pedestrian collision and can be hidden independently by camera. Terrain slope <=0.22 m, no raised solid foundation. Missing assets fall back to legacy solid shell and navigation. First source download and actual Godot results pending. Kiosk uses existing generic shop supply interaction, not a bespoke interior.

## C3 R2
R1 CI 47554936474 failed before station test because generator returns {} outside finite bounds (test line 18), exit 124. All four established sites passed 17 checks each and eleven regression suites passed. R2 searches each in-bounds cell only once, returns a controlled failure if no site, widens independent fuel parcel candidates while retaining all prior clearance/IDs and limits relief to 0.45 m. Imported source verified: one mesh, 20 material surfaces, 4,127 triangles, extent 16.4 x 9.37708 x 12.0 m. Roof triangles separated by index preserving source attributes; lower geometry and rasterized obstacles remain visible. Gas station SHA pinned; run station test first to expose real errors sooner. Pending CI; no art approval.
