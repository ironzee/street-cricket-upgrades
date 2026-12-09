# Batch 41 - rooftop venues

- #161: build_venues() creates three prop dressings (school/warehouse/penthouse) as visibility groups; begin_innings rotates venue_i and apply_venue() shows the active one. Props sit on the roof edges, clear of the pitch and fielding paths. #163 (neighborhood backdrops) is split to its own batch: the skyline is batch-merged at build, so per-match backdrop variants need either three prebuilt groups (memory cost) or a palette/profile swap - decided next batch.
QA: headless regression to a result, web export + post_export + size_check (39.97MB, pck 1.91MB).
