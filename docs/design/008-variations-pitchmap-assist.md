# Design doc: bowling variations, pitch map, field roles, aim assist

- Upgrade items: #49, #50, #23, #60
- Batch: batch-09
- Author: Instinct
- Date: 2026-12-09

## What the player sees

New deliveries show up: the knuckle ball floats in slow off a fast action, the
doosra and carrom ball turn against expectations. The result screen gains a
PITCH MAP under the SHOT MAP: every ball's bounce spot marked on a little
strip. The field map now names each position (SLIP, POINT, COVER, MID-ON,
DEEP SQ, FINE LEG and friends) under its dot. Settings gains ASSIST: ON/OFF,
which reads your timing kindly so anyone can enjoy a hit.

## How it works

- physics.gd TYPES gains knuckle, doosra and carrom; the bowling innings deals
  them (25% knuckle off FAST, spin picks from five types), and the batting
  innings names its variations through extras.pick_delivery.
- main.gd records every bounce into pitch_spots (both innings); the result
  screen renders them like the wagon wheel.
- FIELD_ROLES names each preset slot; FieldMap draws the role under each dot.
- ASSIST scales the timing error by 0.55 before quality and shot resolution.

## Verified already built (not redone)

- #25: drag fielders around on the top-down field map (FieldMap drag).

## Test notes

Regression PASS ([result] LOSS you=6/3 ai=7/0, no script errors; bowling
innings ran the new delivery types). Export PASS, size_check OK
(pck 1.88MB / total 39.9MB).
