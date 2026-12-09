# Design doc: shot wheel overlay, bowling landing marker, reach catches

- Upgrade items: #129, #48, #30
- Batch: batch-08
- Author: Instinct
- Date: 2026-12-09

## What the player sees

While swiping to bat, a radial shot wheel appears under the finger: five aim
wedges, the active wedge lit teal, a gold pointer at the swipe angle, and a
gold outer ring when the swipe is long enough to loft. While bowling, a teal
disc on the pitch shows where the ball will land: it slides with the direction
slider and pulses during the power meter. Fielders at the edge of range now
sometimes hold on (bigger reach), but stretched catches stick less often.

## How it works

- ShotWheel is a ui_skin Control drawn like the wagon wheel; main.gd shows it
  on touch-down during BOWL_RUNUP/BOWL_ARM/FLIGHT, aims it on drag, hides it
  on release. Zone buckets mirror swipe_apply's angle mapping.
- set_bowl_mark() in main.gd builds a translucent unshaded cylinder once;
  bowling.gd drives it in dir/power phases from dir_v/locked_dir and a
  per-delivery-type bounce estimate (mark_off), and hides it at the run-up.
- Catch model: radius 1.2 -> 2.1 (d2 1.5 -> 4.4) with a reach factor 0..1 that
  catch_prob() turns into up to -0.30 hold chance on top of speed/difficulty.

## Verified already built (not redone)

- #41: 360-degree swipe-direction shots (swipe_apply maps any direction).
- #22: fielders predict the landing spot and run before the ball arrives
  (move_fielders predicts the landing point and sends the two nearest).

## Test notes

Regression PASS ([result] LOSS you=3/3 ai=5/1, no script errors; bowling
innings exercised the marker path, auto swipes exercised the wheel).
Batting visuals checked via xvfb screenshot. Export PASS, size_check OK
(pck 1.88MB / total 39.9MB).
