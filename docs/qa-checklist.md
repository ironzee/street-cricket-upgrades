# QA gate (upgrade #182)

Run on every batch before its PR is opened. A build that fails any line does
not ship.

## 1. Regression

- [ ] `godot --headless --path . --quit-after 40000 -- --auto --fast --quit-at-result`
      reaches a result screen with no ERROR lines (leak warnings on exit are known).
- [ ] Generate the Story data pack: `python3 tools/story/build_data_pack.py`.
- [ ] Web export succeeds: `godot --headless --path . --export-release "Web Release" out/index.html`
- [ ] `python3 web/post_export.py out/` applied after export.

## 2. Size budget (#159)

- [ ] out/index.pck under 3 MB.
- [ ] out/ total under 45 MB.
- [ ] tools/size_check.sh passes. Numbers recorded in the PR description.
- [ ] tools/physics_test.gd passes when physics.gd changed.

## 3. Look and feel

- [ ] Screenshot pass (xvfb) at sunset and night for visual batches.
- [ ] The neon rooftop look is not downgraded.
- [ ] HUD matches Z's mockups where touched.

## 4. Web and phone

- [ ] gl_compatibility renderer still used (no mobile-breaking features).
- [ ] No new blocking loads at startup; game still reaches the title screen offline
      after first load (service worker intact).

## 4b. Playtest

- [ ] docs/playtest-checklist.md screens pass (phone-sized landscape when UI or feel changed).

## 5. Paperwork

- [ ] CHANGELOG.md entry with the batch tag.
- [ ] BUILD_TAG in scripts/ui_skin.gd bumped to the batch tag.
- [ ] LICENSES.md updated if any new asset or code came in.
- [ ] PR lists the upgrade item numbers it lands, and any items skipped with the reason.
