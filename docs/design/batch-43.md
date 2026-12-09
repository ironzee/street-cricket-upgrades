# Batch 43 - bowling challenge

- #169: rides the existing interactive bowling (bowling.gd): a challenge flag counts bowled outcomes (ch_stumps), overrides the ticker, and next_ball_or_end routes to end_challenge at 3 stump-hits or 12 balls. Cleanup mirrors end_innings (camera, controls, HUD) then returns to the title with the verdict callout.
QA: headless regression to a result, web export + post_export + size_check (39.97MB, pck 1.92MB), title screenshot verified the button placement.
