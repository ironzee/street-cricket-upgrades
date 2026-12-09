# Design doc: offline caching, phone shadows, team-colour win shower

- Upgrade items: #158, #154, #70
- Batch: batch-14
- Author: Instinct
- Date: 2026-12-09

## What the player sees

The game loads fast on repeat visits and plays offline once installed. On LOW
quality the shadows switch off and phones stay smooth; MEDIUM trims the shadow
range. Winning now showers confetti in the team kit colour, teal and gold.

## How it works

- post_export.py writes sw.js, a cache-first service worker versioned by the
  build tag; inject.js registers it over http(s).
- apply_quality() now drives the sun: shadows off at LOW, 40m range at MEDIUM,
  100m at HIGH.
- spawn_confetti() takes an optional tint; the win shower passes the team teal.

## Verified already built (not redone)

- #153: particle budgets per quality level (ghost cap, confetti, rain scale).
- #155: auto quality drops a level when the frame rate dips under 40 for 3s.

## Test notes

Regression PASS ([result] LOSS you=6/3 ai=10/1, no script errors). Export PASS,
sw.js emitted (rxi-batch-14), size_check OK (pck 1.89MB / total 39.9MB).
