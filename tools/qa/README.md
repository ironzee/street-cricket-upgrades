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
