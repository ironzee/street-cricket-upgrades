# Design doc: real street rules (six-and-out, LBW, umpire signals, powerplay, block/leave)

- Upgrade items: #7, #8, #12, #13, #53
- Batch: batch-03
- Author: Instinct
- Date: 2026-12-09

## What the player sees

Sixes now count as six AND out (the street house rule) with a 6=OUT toggle on
the HUD for purists. Leave a stump-bound ball and it thuds into the pads: LBW.
Wides and no-balls get a yellow umpire-signal banner with the signal called
("arms out", "arm out"). The first third of a match is a powerplay: the field
comes in tight (ATTACK preset) and a POWERPLAY chip shows on the HUD. Two new
buttons sit above LOFT: BLOCK (defensive shot, soft hands, less power) and
LEAVE (shoulder arms; the LBW risk is yours).

## Why

The list's gameplay area makes the game a real cricket game, not just a
timing toy. These five are the rules kids actually play on a roof.

## How it works

- Six-and-out: end_ball(6, house_six_out, ...) in the boundary branch; toggle
  button persists for the session.
- LBW: in step_ball, a no-swing ball (swing_age > 0.45) that is stump-bound
  and crosses the pad plane (z 7.0, x 0.2 +/- 0.45, y < 0.62) is out LBW
  before it can reach the stumps. A leave that clears the pads can still be
  bowled. The prediction-line half of #8 is deferred to the #48 batch (drag
  landing marker + curve preview), its natural home.
- Umpire signals: wide/no-ball callouts recolored to signal yellow with a
  show_timing line naming the signal.
- Powerplay: next_ball() applies the ATTACK preset and the chip while
  balls < max(6, TOTAL_BALLS / 3) in match mode, then restores the default field.
- Block/leave: BLOCK is a toggle (defend pose, ball_vel * 0.45, capped height);
  LEAVE is a momentary button that locks out the swing for that ball.

## What it costs

- Build size: none measurable.
- Frame rate: none.
- Effort: S/M as listed. #8 shipped without its prediction line (see above).

## Test notes

Headless regression PASS; screenshot pass shows the new HUD buttons and the
powerplay chip in the first over.
