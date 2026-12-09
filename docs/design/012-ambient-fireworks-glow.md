# Design doc: ambient bed, fireworks, boundary light-up, wicket dust

- Upgrade items: #113, #66, #71, #68
- Batch: batch-13
- Author: Instinct
- Date: 2026-12-09

## What the player sees

A low city bed - traffic, distant horns, wind - sits under the whole match.
Sixes launch three rockets that burst into confetti over the roof. Fours and
sixes make the parapet glow gold for a beat. Bowled wickets kick up dust with
the flying bails.

## How it works

- A dedicated looping AudioStreamPlayer plays sounds/ambient.ogg at -16dB.
- fireworks() tweens three emissive spheres skyward, then bursts confetti at
  each apex; low quality falls back to a plain burst.
- parapet_glow() raises the parapet material's emission and tweens it back.
- break_stumps() calls dust_puff at the stumps.

## Verified already built (not redone)

- #4: stumps and bails break apart, bails flying off one by one (tween-based,
  right for a web build).

## Test notes

Regression PASS ([result] LOSS you=5/3 ai=6/0, no script errors). Export PASS,
size_check OK (pck 1.89MB / total 39.9MB).
