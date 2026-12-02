# Zombilander · Godot alpha 0.8

Single-player isometric 3D zombie horde defense for Windows. Godot 4.7.2, GDScript, Compatibility renderer.

## Play
GitHub Actions downloads the pinned CC0 GLB characters, imports the project, checks the core gameplay and exports a Windows executable. The migration bundles the two verified CC0 GLBs and their PNG atlas directly in the development branch, after successful CI. Once the asset commit is present, source ZIPs and project artifacts open without a separate download step. `python tools/fetch_assets.py --verify-only` checks the files offline. No placeholder humanoid meshes are substituted; missing assets show an explicit error.

WASD moves relative to the camera, Shift sprints using stamina, mouse aims, mouse wheel zooms, left click swings the bat, T places a three-use spike trap during daylight (3 wood and 1 metal), E reinforces the house, Q upgrades the bat, F repairs the house (daytime at the bench), Enter skips preparation, Escape pauses and R returns to menu after defeat. Collect materials by approaching them. Survive increasingly difficult waves; player or house destruction ends the run.

## Development
`godot --headless --editor --import`
`godot --headless --script res://tests/smoke.gd`
`godot --headless --export-debug "Windows Desktop" build/windows/Zombilander.exe` (requires matching templates).

Alpha scope: one house exterior, one player, three zombie variants using the same base asset, resources, melee, day/night, three difficulties, pause, defeat and local record. The visual characters are free stylized substitutes rather than Jake. Animation clips are selected from the actual GLB where present; whole-model motion and a bat swing are procedural fallbacks, not retargeted skeletal combat. Procedural combat/pickup sound effects. No music, interior, multiplayer, exploration or campaign. Headless testing cannot verify appearance or Windows playability; those require a graphical run.

Enemy attacks have a short visible wind-up and can miss when the survivor moves away. Zombie steering avoids the workbench, and focus loss pauses gameplay.

Alpha 0.3: autonomous companions gather, repair, fight, retreat and recover. C cycles policy; G recruits at the workbench after an alliance; 1/2/3 trade with factions. Special waves and a Colossus every five waves. Alpha 0.4 adds three physical camps with faction representatives, stock and population, autonomous daily actions, trade and truce offers, and hostile faction raiders. The terrain is expanded to a small district; the central house is still the defense objective.

Local checkpoint: autosave at dawn, optional save-and-exit during daytime, resume from menu. Nighttime quits restore the last daytime checkpoint; defeat clears it. Saves validate the schema and retain a backup.

Companion navigation uses a visibility graph around the house and workbench. Recruits have faction-derived roles: guard, builder, scavenger, medic. Wounded allies retreat and the group loses morale when a teammate falls.

Armory: J cycles equipped weapons, B crafts an axe then a crossbow (from wave two), X crafts six bolts, R reloads the crossbow. Weapon ownership and ammunition are saved. Ranged shots stop at the first target or obstacle.

Visual pass: procedural ground shader, batched grass/rocks and perimeter trees, detailed roof and trim, camp lights, district minimap and dark UI theme. CI additionally attempts graphical screenshot capture under Xvfb; the evidence artifact is separate from the mandatory gameplay checks and Windows export.

Playability hotfix: compact vitals HUD, Tab opens tactical details, M toggles minimap; fixed camera orientation with synchronized ground-plane aim; companion target persistence, follow policy, injury recovery hysteresis, formation spacing and melee standoff.

ZL01–06: acceleration and braking, Space dodge (24 stamina, 0.75 s cooldown), fixed camera and single physics-tick aim, smaller vitals rows, input buffering, obstruction-aware melee and ranged collision, heavy enemy stagger resistance, modular movement/view/combat geometry, pause and checkpoint fixes. Automated checks cover geometry and state; manual Windows playtesting remains required.

Playability integration tests exercise actual CharacterBody3D movement, braking and wall collision, screen/aim round trips, measured compact HUD layout, dodge damage immunity, pause input isolation and recovery of a valid checkpoint backup. Q upgrades all currently equipped weapon types (the legacy save key bat_level remains compatible).

ZL07–13 AI pass: polygon navigation region with visibility fallback; cached enemy routes, spatial buckets, sight and last-seen memory; ally tactics, patrol/rally/retreat, personalities, fatigue, experience and loyalty; inter-faction trade and resource conflicts, population and persistent bilateral relations. V designates a defense point under the cursor. C cycles six policies. The current navigation mesh covers the flat district with house and workbench cutouts; camps and future construction require navigation updates.

AI integration checks native NavigationServer3D paths, complete cached routes, NPC rally and patrol, retreat recovery, zombie memory expiration, companion combat and bilateral faction raids. Explicit defensive/patrol commands override routine daytime work; critically wounded allies still prioritize survival.

Mobile phase ZL46–52: landscape iPhone touch input, independent finger ownership for movement/aim/fire, automatic fire while aiming past the dead zone, manual attack, sprint toggle, dodge, weapon cycle/reload, action drawer for all preparation and faction commands, safe-area positioning, mobile performance limits and iOS Xcode export preset. F10 or the main-menu toggle enables a single-mouse layout preview on PC. On iPhone both sticks work independently. Native install requires a Mac/Xcode, matching signing team and an actual signed build. iOS 16 is a provisional deployment target, not a verified device compatibility promise.

Mobile controls use enlarged logical touch targets and render at landscape aspect ratios; the drawer lists build costs. CI captures both combat and the actions drawer on a simulated wide display. This is not a physical iPhone test.

### iPhone export
On a Mac, install Godot 4.7.2, matching export templates and Xcode. Open Project > Export > iOS Xcode, fill Application / App Store Team ID, choose a unique bundle ID if necessary and export into build/ios. Open Zombilander.xcodeproj, select the signing team, connect your device and run. The preset exports Xcode source only; it does not create a signed IPA. The manual GitHub Actions iOS Xcode workflow requires a configured Apple Team ID and must be present on the default branch to be dispatchable; the source remains on feat/godot-alpha until explicitly merged.

Alpha 0.9 survival: I opens inventory/base management (mobile Action > Inventario). Shared wood/metal remain compatible with old saves; food/water/cloth/medicine/fuel occupy a 24-item pack and can be deposited or withdrawn at the bench. Hunger, thirst, fatigue, wounds, infection and crafted armor affect play. Skills gain XP through gathering, building and combat. Daytime construction: choose fence/wall/gate in inventory, then click/touch a free nearby grid point. H cycles construction on PC, Y rotates, U cancels. Defenses have individual HP, block movement and can be destroyed, repaired or opened. Individual daytime jobs work in autonomous policy. Existing checkpoints migrate through optional fields; saves still occur during daytime. No full room/interior system or structural collapse yet.

Static native navigation synchronization is synchronous; dynamic structures use exact visibility routes. Projectiles stop at defenses. Mobile inventory uses compact buttons.

Alpha 0.9.1 control pass: floating sticks begin neutral on a larger touch zone, curved analog response, aim direction is projected to match the finger, 450 ms aim retention after release, auto-fire hysteresis and manual aim toggle, compact two-page action menu. PC uses explicit gameplay presses rather than polling a held menu click, rapid acceleration/turning/braking, and visual animation pacing. No gameplay systems removed. Physical iPhone playtesting still required.

Alpha 0.10: 80×80 m playable district, clinic, warehouse and market with roofless walkable interiors, persistent discoveries and three-day cache replenishment. L or mobile Action > Interact opens caches, helps isolated survivors, trades or delivers a daily fetch contract at the bench. Weather affects sight and lighting with rain particles. The director adjusts count and spawn cadence within bounded limits after wave two; screamer (nearby speed aura) and toxic infected (extra infection) use existing CC0 character meshes. The central home remains solid, and furniture in the new rooms is decorative. The old checkpoint schema is supported through optional district fields.

Alpha 0.11 audiovisual pass: shared original procedural surface color/normal textures, desaturated grading, faceted vehicle and roadside props, individual palette variants using existing CC0 rigs, run clip discovery and optional skeletal hand attachment, hit/dodge reactions and capped falling bodies, pooled spatial audio, footsteps and original looping wind/rain/night ambience. Props are decorative; existing character mesh topology is unchanged and the result is not a fully semirealistic asset replacement. Physical iPhone performance and visual quality require manual review.

## Alpha 0.12 — beta candidate preparation
Three selectable save slots (slot 1 retains the existing checkpoint), automatic daytime saves every 30 seconds, explicit save-and-exit at night including the active wave, enemy positions/HP/attack state, remaining spawns, reload and random state. Application suspension saves the current phase. Death still clears only the active slot. Configuration is persisted locally: volume, graphics presets, FPS cap, fullscreen/windowed on desktop, text size, contrast, reduced particles, WASD/arrows and touch sensitivity/auto-fire/stick mode. Low graphics caps new concurrent enemies at 16; all planned enemies still spawn. Not yet a production beta: iPhone device testing, full input remapping, final art replacement and real-device performance profiling remain open.
