# Zombilander · Godot alpha 0.1

Single-player isometric 3D zombie horde defense for Windows. Godot 4.5.1, GDScript, Compatibility renderer.

## Play
GitHub Actions downloads the pinned CC0 GLB characters, imports the project, checks the core gameplay and exports a Windows executable. The downloadable project artifact includes the GLB files. Source checkout alone requires `python tools/fetch_assets.py` before opening project.godot. No placeholder humanoid meshes are substituted; missing assets show an explicit error.

WASD moves relative to the camera, mouse aims, left click swings the bat, E reinforces the house, Q upgrades the bat, F repairs the house (daytime at the bench), Enter skips preparation, Escape pauses and R returns to menu after defeat. Collect materials by approaching them. Survive increasingly difficult waves; player or house destruction ends the run.

## Development
`godot --headless --editor --import`
`godot --headless --script res://tests/smoke.gd`
`godot --headless --export-debug "Windows Desktop" build/windows/Zombilander.exe` (requires matching templates).

Alpha scope: one house exterior, one player, one zombie type, resources, melee, day/night, three difficulties, pause, defeat and local record. The visual characters are free stylized substitutes rather than Jake. Animation clips are selected from the actual GLB where present; whole-model motion and a bat swing are procedural fallbacks, not retargeted skeletal combat. No audio, interior, multiplayer, exploration or campaign. Headless testing cannot verify appearance or Windows playability; those require a graphical run.
