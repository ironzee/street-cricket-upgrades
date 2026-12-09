# Design doc: weather, pitch wear, power shots, backing up

- Upgrade items: #15, #16, #52, #33
- Batch: batch-10
- Author: Instinct
- Date: 2026-12-09

## What the player sees

Each match opens with a weather call: DEW makes the ball skid on, WIND helps it
swing, DRY brings extra turn. The second innings is played on a worn pitch that
turns more and kicks sideways off the bounce. Holding the bat button charges a
POWER SHOT: more distance, but a harsher read of your timing. When a shy at
the stumps misses, a fielder is usually BACKED UP behind the stumps; when
nobody is, it is OVERTHROW! +1.

## How it works

- physics.gd carries weather multipliers (grip, swing, turn) and a wear level;
  launch() applies them, on_bounce adds a wear-scaled lateral kick.
- main.gd picks one weather at the first innings, sets wear = 0.6 in the chase.
- The bat button's button_down starts a charge clock; _on_swing converts a
  hold over ~0.35s into a power shot: resolve err inflated up to 1.5x, ball
  velocity boosted up to 1.22x.
- run_out_roll now also rules on missed throws: 18% of misses go to a backup
  roll - 70% BACKED UP, otherwise +1 overthrow added in end_ball.

## Test notes

Regression PASS ([result] LOSS you=10/3 ai=11/2, no script errors). Physics
harness PASS. Export PASS, size_check OK (pck 1.88MB / total 39.9MB).
