# INT-C06-B — physical two-storey candidate

Experimental branch only, opt-in flag false by default. The C06-A run 47426151705 passed 271 recorded assertions across headless and graphical runs; exterior screenshots exist but no 8/10 visual approval is claimed.

This iteration binds the third lot (building:-2:0:0, seed 194) to the existing continuous interior and vertical AI systems. It adds an upper exterior collision envelope, dynamic door leaf, floor-specific far-facade cutaway, and enables the existing physical stair for this site without enabling the experimental R15 stairs. Residency validator recognizes the third site. R15/R21 source models remain unchanged. Tests exercise actual movement up/down, no teleport, roof collider restoration, hibernation and snapshot restore. The graphical gate captures the actual game viewport. Results pending.

Limitations: candidate flag remains opt-in, not production-ready. The new facade openings are visual recesses, not new traversable windows. NPC navigation is still bounded by C05 limits. Persistence tests enable the candidate before scene construction; enabling it for normal gameplay and loading candidate saves when disabled are not certified. No visual quality score or Windows performance claim.
