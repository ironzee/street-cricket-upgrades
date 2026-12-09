# Design doc: game feel batch (flash, hit-stop, six slow-mo, run callouts, tips)

- Upgrade items: #42, #43, #44, #132, #134
- Batch: batch-02
- Author: Instinct
- Date: 2026-12-09

## What the player sees

A color flash tints the screen the moment the bat meets the ball: gold for
perfect, teal for good, rust for early or late. Perfect contact freezes the
world for a beat. Sixes play in a short slow-motion so the flight off the roof
reads. Run callouts are big and colored by value (2 runs teal, 3 runs gold).
The loading page and the title screen show rotating tips, and the title build
tag now matches the batch tag instead of a stale hardcoded string.

## Why

Z's direction is graphics and feel first. These are the cheapest items with
the most visible payoff per touch.

## How it works

- flash_screen(): a full-rect ColorRect behind the HUD text, alpha-tweened out
  in 0.28s. Called from contact() by timing quality.
- Hit-stop: contact() raises freeze_t (the existing frame-freeze the boundary
  code already uses) to 0.07s on perfect, 0.03s on good.
- Six slow-mo: camera_rig.big_hit_beat() drops Engine.time_scale to 0.35 for
  0.7s using the same slow_token guard as the wicket and catch cuts. No-ops in
  --fast mode so the regression is unaffected.
- Run callouts: end_ball() colors 1/2/3 runs cream/teal/gold; dot balls no
  longer fire an empty banner.
- Tips: TITLE_TIPS on the title screen; a tip cycler div injected into the web
  loading page by post_export.py (removes itself on first tap).
- Build tag: BUILD_TAG const in ui_skin.gd, bumped per batch.

## What it costs

- Build size: none measurable (a few lines of GDScript and one JS snippet).
- Frame rate risk: none; one extra ColorRect.
- Effort taken: S each, as listed.

## Test notes

Headless regression (--auto --fast --quit-at-result) reaches a result screen.
Export + post_export run clean. Slow-mo and flash are visual; verified in the
screenshot pass in a later batch.
