# Batch 21

- #3: main.gd surface_at(pos) returns mat (pitch strip |x|<=1.35, z -2..7.5), grass (x 11..17.5, z 1..7, matching the visible patch from _build_grass_patch), concrete elsewhere. First-bounce velocity scaled per surface after ph.on_bounce.
- #111: bounce sfx pitch per surface (mat 1.0, concrete 1.18, grass 0.78).
- #14: run_out_roll gains crease_prog from run_elapsed vs expected run time; p scaled 0.55-1.35.
- #6 verified: resolve_shot edge logic (late = outside edge, early = inside edge), edge_side, caught-behind dismissal.
- #2 verified: dismissal/contact checks are plane-crossing tests (z >= Z_STUMPS, pad gate z 7.0..8.0, contact window Z_CONTACT -0.9..+1.6) which cannot be skipped at current ball speeds.
- #178 verified: meta.gd unlock() with ACH dict, toast + persistence; hooks in on_match_end and shot tracking.
