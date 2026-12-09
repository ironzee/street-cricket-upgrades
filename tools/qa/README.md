# Web QA (Playwright + pixelmatch)

Loads the built web game in real Chrome (software WebGL), saves a screenshot, reports console errors, and diffs two screenshots.

    cd tools/qa && npm i playwright-core pixelmatch pngjs
    node web_shot.mjs https://rooftopxi-200-eb1ad210.surge.sh /tmp/after.png 20000
    node diff.mjs /tmp/before.png /tmp/after.png /tmp/diff.png

Needs `/usr/bin/google-chrome` (edit the path in web_shot.mjs otherwise). This is Chrome, not iPhone Safari, so it does not replace phone testing. Software rendering is slow and the first frames can differ, so only treat large diffs as real.
