# Batch 37 - share card + seasonal dressing

- #180: SHARE on the result panel grabs the viewport texture, base64s the PNG and triggers a browser download via JavaScriptBridge (web-only, guarded by OS.has_feature). Verified visually on the result preview.
- #179: build_season() runs at scene build; month picks the palette; 28 emissive cubes per side parapet. Verified: SEASON: WINTER LIGHTS callout in the December screenshot.
QA: headless regression to a result, web export + post_export + size_check (39.97MB, pck 1.91MB), screenshots of gameplay + result preview.
