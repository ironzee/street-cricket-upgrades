# Batch 38 - unlockables + turntable

- #170: meta.GEAR rules checked at match end (check_gear), unlocks saved in the gear section of the config; cycle_gear equips via main.apply_gear, which recolors the bat mesh and the user-team shirts (shader palette slot 2) over the team defaults, re-applied after every set_team_kits.
- #99: SpotLight3D over the batter plus a slow y-rotation while ui_skin's title screen is visible; rotation resets when leaving the title.
QA: headless regression to a result (fixed a SpotLight3D property name caught by the gate), web export + post_export + size_check (39.97MB, pck 1.91MB), title screenshot.
