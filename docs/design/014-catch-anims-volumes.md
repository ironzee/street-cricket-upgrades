# Design doc: catch animations by ball path, volume controls, sparks, splashes

- Upgrade items: #31, #119, #67, #73
- Batch: batch-15
- Author: Instinct
- Date: 2026-12-09

## What the player sees

Catches now match the ball: high balls get a springing jump take, low balls a
slide stop, everything else the full dive. The pause menu gains MUSIC and SFX
volume buttons (100 / 75 / 50 / 25). Bat contact kicks up gold sparks, and in
monsoon mode every pitch bounce splashes.

## How it works

- teen.gd gains procedural jump and slide clips; catch_cinematic picks from
  the ball height.
- Volume buttons cycle steps and persist through meta.save_all().
- spawn_confetti with a tint doubles as sparks and rain splash.

## Fixes

- Removed the duplicate ambient player added in batch-13: meta.gd already owns
  the ambient crowd loop (#113), so the city bed was playing twice.

## Verified already built (not redone)

- #113: ambient loop (meta.gd's ambient player with volume control).
- #74: sunset, day and night lighting presets (meta tod_mode + env presets).

## Test notes

Regression PASS ([result] LOSS you=7/3 ai=8/1, no script errors). Export PASS,
size_check OK (pck 1.89MB / total 39.9MB).
