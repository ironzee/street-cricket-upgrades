# Batch 42 - neighborhood backdrops

- #163: build_skyline() now builds three profile variants into per-neighborhood Node3D groups (batch_target retargets the merged-mesh output per group, so each skyline stays a handful of draw calls). Profiles scale building heights (0.7/1.0/1.9) and re-weight facade kinds (brick / mixed / glass). begin_innings rotates skyline_i alongside the venue rotation and the callout names both.
QA: headless regression to a result, web export + post_export + size_check (39.97MB, pck 1.91MB), title screenshot shows the Brooklyn profile.
