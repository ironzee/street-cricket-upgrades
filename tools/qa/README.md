# Web QA (Playwright + pixelmatch)

Loads the built web game in real Chrome (software WebGL), saves a screenshot, reports console errors, and diffs two screenshots.

    cd tools/qa && npm i playwright-core pixelmatch pngjs
    node web_shot.mjs https://rooftopxi-200-eb1ad210.surge.sh /tmp/after.png 20000
    node diff.mjs /tmp/before.png /tmp/after.png /tmp/diff.png

Needs `/usr/bin/google-chrome` (edit the path in web_shot.mjs otherwise). This is Chrome, not iPhone Safari, so it does not replace phone testing. Software rendering is slow and the first frames can differ, so only treat large diffs as real.

## Native gameplay gates

From the root after import:

    godot --headless --fixed-fps 60 --path . --script tools/qa/pacing_gate.gd -- --seed=3 --tod=day
    godot --headless --path . --script tools/qa/interactive_keeper.gd -- --seed=3 --tod=day
    GODOT=godot tools/qa/seeded_gate.sh

The pacing gate times native CPU frames during an actual practice delivery. It does not measure WebGL, mobile FPS or GPU frame time. The seeded comparison runs the same full playing-bowling and batting match on two fresh profiles.

Day setting, keeper-only fade and ground-bird delivery regression (uses a throwaway profile):

    XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --path . --script tools/qa/b130_visibility.gd -- --seed=20

Native Compatibility screenshots during ball 1 and after the first actual wicket, plus the pause layout:

    XDG_DATA_HOME=$(mktemp -d) godot --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 --path . --script tools/qa/b130_match_proof.gd -- --seed=20 --proof-dir=/tmp/rxi-proof

### Integrated batter comparison

The default batting rig uses `character/mixamo/batter-swing-game-sleeve.glb`. It is a game-only skin-weight copy of the supplied `batter-swing-clean.glb`. To regenerate it, run `python tools/player_art/make_batter_sleeve.py`. The source GLB, embedded bat geometry and animation stay unchanged. The blade shape is measured in the embedded handle's coordinate space and follows the sampled right-hand pose; the left arm is solved to the grip. White pads are an albedo override on the game mesh. Use `?batter=classic` on the versioned web build or `-- --classic-batter` natively to compare with the b135 batter and contact path. This is a debug option, not access control.

`godot --headless --path . --script res://tools/qa/b136_integrated_batter.gd` runs the seeded touch-to-contact proof and a 240 Hz capsule/grip check. Run the same script under a graphical display with `-- --proof=/absolute/output/path` for front and side images, or add `--proof-pair` to capture only waiting and contact. `godot --headless --path . --script res://tools/qa/no_input_scoring.gd` checks actual no-input deliveries across rules presets and seeds.

### Batting performance and parity

`godot --headless --path . --script res://tools/qa/b138_batting_performance.gd` runs 12 actual touch swipes across four seeded deliveries and simulated 30/60 FPS. For a baseline comparison, use the same script with `--path` aimed at a clean, imported b137 checkout and give `--script` the benchmark file's absolute path. Compare `CASE` lines for outcomes and `BENCH` lines for the CPU costs. Use a fresh `XDG_DATA_HOME` for each run. GPU cost and phone FPS are not measured.

### Shot and delivery reach

`godot --headless --path . --script res://tools/qa/b139_batting_reach.gd` checks 60 seeded CPU deliveries across both batting hands and all three ball types. It samples the unimpeded trajectory at the batting plane, then uses real drag and swipe inputs and checks the sampled blade at actual contact. It also checks eight named trainer shots for blade contact, both grips, and sampled body clearance at 240 Hz. The capsule checks are an approximation of the meshes.

For the waiting and ready stances and the eight contact poses, run under a graphical display with `--rendering-method gl_compatibility --resolution 1280x800 -- --shots-only --proof=/absolute/output/path`. The inspection angles do not change the gameplay camera.

### Orthodox v2 motion

`godot --headless --path . --script res://tools/qa/b140_orthodox_retarget.gd` checks the stance and ready transition, a real front-foot straight drive from the trainer, and 240 Hz blade/handle clearance and grip. To capture front and side proofs, use the same script with `--rendering-method gl_compatibility --resolution 1120x800` under a graphical display and put `-- --proof=/absolute/output/path` after the script argument. Run the b139 reach gate as well to check the other batting shots and the 60 feeds.
