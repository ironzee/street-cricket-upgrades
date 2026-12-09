# Batch 18 - verification sweep

- #11: main.gd free_hit lifecycle - set on no-ball (end_ball ~2202), wicket guard at ~2189 allows only run-outs, UI via flow.set_free_hit.
- #17: extras.gd DIFFS + WINDOW_MULT/CATCH_MULT/PACE_MULT; main.gd uses ex.diff_i for delivery roll, kmh scale, AI.
- #24: bowling.gd FIELD_PRESETS (ATTACK/BALANCED/DEFENSIVE/BOUNDARY) applied with move tweens.
- #58: meta.play_bat(q) maps quality to bat_crack/bat_thwack/bat_thud; called from main.gd contact (~2160).
- #138: shake_t drives camera shake offsets on impact moments (wickets, boundaries, stumps).
- #159: tools/size_check.sh reports index.pck and total per build and exits 1 when over budget; wired into the batch QA gate.
- #160 SKIP: custom deterministic physics in scripts/physics.gd; Jolt would add web download size.
