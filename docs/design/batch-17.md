# Batch 17

- #40: tools/bot_playtest.sh loops headless matches (`--auto --fast --quit-at-result --seed=N`) and summarizes results into summary.txt.
- #39: F3 toggles a debug layer (main.gd `_ensure_debug`/`_debug_update`): label with FPS/state/score/ball and ImmediateMesh lines from fielders to their current targets.
- #92: scripts/head_look.gd, a high-priority node that applies a small additive head-bone rotation toward the ball after AnimationPlayers write poses; per-watcher previous-extra reversal avoids accumulation on un-animated frames.
- #54: pressing LOFT vs a SPIN delivery during flight tweens the batter 0.85m toward the bowler, shows "STEP OUT!", and contact() widens the timing window (err x 0.72); reset each ball.
- #72: vent positions collected during world build (max 6); `_spawn_vent_smoke` adds GPUParticles3D steam quads (billboard particles, alpha 0.18).
