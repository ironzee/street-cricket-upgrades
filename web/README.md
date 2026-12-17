Run `python3 tools/story/build_data_pack.py` from the project root before exporting the `Web Release` preset. The existing `Web` preset is for CI and local checks and includes raw Story JSON, so it works without the generated pack but is not the size-gated release preset. The generated pack is not committed; source JSON remains the authoring format.

Build the web export, then run `python3 web/post_export.py out/` (adds manifest, icons, fullscreen/safe-area CSS, iOS hint, fullscreen-on-first-tap for non-iOS).
