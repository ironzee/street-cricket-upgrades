# Batch 45 - career mode

- #166: meta.career_season() (10 matches per season) and career_level() (career-runs thresholds) lead the settings stats; meta.career_scale() scales the batter and nonstriker from 1.00 to 1.12 in main.apply_gear, which runs after every set_team_kits. All fed by the existing saved career stats, so growth persists across sessions.
QA: headless regression to a result, web export + post_export + size_check (39.98MB, pck 1.92MB).
