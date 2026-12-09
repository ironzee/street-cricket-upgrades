# Batch 36 - documented skips

- #46/#47: shot- and bowling-type animations were specced through MCP for Blender. The characters are 100% procedural (teen.gd skeleton, chars.gd clips); no Blender pipeline exists and the GPL/session overhead plus asset weight do not fit a 40MB web build. Procedural swings and bowling actions already differentiate play.
- #82: nothing to rig - no Blender assets.
- #84: low-poly procedural characters, at most ~12 on screen; LOD adds weight, saves nothing measurable.
- #86: flat-shaded neon style has zero texture maps; normal maps break the look and the budget.
- #144: readback test for gltfpack is moot - no glTF assets ship (#142 decision).
QA: docs-only; regression re-run green.
