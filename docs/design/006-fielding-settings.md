# Design doc: throw accuracy, keeper depth, fielder calls, sensitivity

- Upgrade items: #27, #29, #32, #137
- Batch: batch-07
- Author: Instinct
- Date: 2026-12-09

## What the player sees

Run-outs from the deep are rarer (long throws are harder); the keeper crouches
up to the stumps against spin and drops back against pace; a fielder chasing a
catch sometimes calls "MINE!" over his head; the settings panel gains a SENS
button (LOW / NORMAL / HIGH) for swipe sensitivity, next to LEFTY.

## How it works

- run_out_roll() now takes the throw distance (ball end to stumps) and scales
  the chance down for long throws. Fielder arm skill is proxied by the
  difficulty level for now; per-fielder arms are a later item.
- Keeper depth is set per delivery: offspin/legspin/googly bring him up to
  Z_STUMPS + 0.7, pace keeps him back.
- spawn_call() floats a small Label3D over a fielder; catch_cinematic() fires
  it 40% of the time.
- sens_mult scales swipe angle gain and the loft threshold.

## Skipped this batch

- #120 (mute on iPhone silent switch): iOS Safari exposes no silent-switch
  state to web pages. Nothing to respect programmatically. Marked skip.

## Verified already built (not redone)

#14 run-outs exist (now distance-aware), #18 tutorial prompts, #20 on-device
stats, #122/#123/#125/#128 mockup HUD pieces, #135 rotate prompt, #136 touch
targets audit (44px+ controls, 84px bat button).

## Test notes

Regression PASS with no script errors. Settings-panel button follows the
existing QUALITY/LEFTY layout.
