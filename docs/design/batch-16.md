# Batch 16

- #35: in `arrive()` (bowling.gd), chases compute required runs per remaining ball into an `aggro` factor [-0.5, 1]; positive widens loft probability and slightly widens timing error, negative tightens (defend).
- #36: `pick_delivery()` re-rolls the plan after a boundary in `dyn_hist` and, if the same variation as `last_delivery` is picked, flips SPIN/FAST.
- #28: `run_out_roll()` gives deep throws (>12m) a 55% chance to become a relay: run-out chance penalty softened, "RELAY THROW!" callout.
- #130: result screen appends "PLAYER OF THE MATCH" from `runs + 20*wickets` impact; names the user's batter with runs/balls/wkts on wins, else "THE OPPOSITION".
