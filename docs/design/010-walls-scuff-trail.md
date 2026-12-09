# Design doc: wall rebounds, ball scuff, bat trail, pause panel fix

- Upgrade items: #5, #59, #57, #45
- Batch: batch-11
- Author: Instinct
- Date: 2026-12-09

## What the player sees

A low aerial ball that reaches the parapet now rebounds back into play: OFF THE
WALL! +2, the ball knocked back at half pace. Clear it over the top and it is
still a six. The street rule can be switched off in settings (WALLS: ON/OFF).
The ball darkens and scuffs as the innings goes on. The bat leaves a neon
sweep of ghosts through every swing. The pause menu is re-stacked: no more
overlapping buttons, settings in two tidy columns.

## How it works

- The boundary check gained a wall branch before the six/four ruling: aerial,
  low, and below the parapet line means reflect and damp the ball, +2 once.
- ball_scuff grows 0.03 per ball; ball_look() applies the darkened material,
  keeping the color-blind high-vis ball untouched when enabled.
- The swing starts a 0.45s bat_trail clock; the main loop spawns ghost spheres
  along the swing arc (shared ghost cap applies).
- Pause panel reflowed to a 420x400 panel with two button columns; RESUME and
  MENU no longer collide with SENS, and ASSIST sits inside the panel.

## Test notes

Regression PASS ([result] LOSS you=12/3 ai=13/0, no script errors). Export
PASS, size_check OK (pck 1.88MB / total 39.9MB).
