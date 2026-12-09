# Design doc: visible seam, boundary reactions

- Upgrade items: #56, #117
- Batch: batch-12
- Author: Instinct
- Date: 2026-12-09

## What the player sees

The ball now has a pale seam band that spins in flight and tilts with the turn,
so off-spin and leg-spin can be read out of the hand. Fours now get the
neighbor kids shouting too: FOUR! YES! SHABASH! over the parapet.

## How it works

- A TorusMesh seam child on the ball, tilted by the delivery's turn each frame
  and rolled with ball speed.
- The FOUR branch now also fires spawn_reaction like SIX and wickets already did.

## Verified already built (not redone)

- #173: kite and pigeon background life (skyfx kites, pigeon flutter on sixes).
- #110: bat-on-ball variants (the crack already changes with timing quality, #58).
- #19: deterministic replay groundwork (the match rng runs on a fixed seed).

## Test notes

Regression PASS ([result] LOSS you=4/3 ai=5/0, no script errors). Export PASS,
size_check OK (pck 1.89MB / total 39.9MB).
