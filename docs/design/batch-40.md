# Batch 40 - review replay + replay DoF

- #9: traj records ball_pos every live frame from release (cleared at each delivery, capped 1200 points). start_review() guards: once per innings, only BETWEEN balls, needs a recorded delivery. The replay lerps a ghost ball along the points at 45 points/sec with spawn_ghost markers.
- #78: CameraAttributesPractical with far DoF blur is set on cam for the replay's duration only and cleared at its end.
QA: headless regression to a result, web export + post_export + size_check (39.97MB, pck 1.91MB), HUD screenshot shows REVIEW with no overlap.
