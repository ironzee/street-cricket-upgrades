# Design doc: dynamic difficulty, loft cut, milestones, color-blind ball, OGG audio

- Upgrade items: #38, #55, #133, #139, #149
- Batch: batch-04
- Author: Instinct
- Date: 2026-12-09

## What the player sees

The game quietly goes easier when you are losing wickets and tighter when you
are smashing boundaries (inside the chosen level). Lofted shots cut to a wide
camera so the flight reads against the skyline. Team 50 and 100 get a big
banner and a cheer. A BALL: HI-VIZ toggle swaps the red ball for a
high-visibility yellow. Nothing about audio changes by ear, but the pack is
smaller.

## How it works

- Dynamic difficulty: extras.dyn_note() records each ball; dyn_mult() widens
  the timing window 15% when the player is struggling (3 outs in 12 balls, or
  2 outs with no boundaries) and tightens it 10% when cruising (4+ boundaries,
  no outs). Stacks with the EASY/NORMAL/HARD level.
- Loft cut: camera_rig.loft_cut() runs the existing cinematic lerp to a wide
  side position for about a second on lofted contact. No time-scale change.
- Milestones: end_ball() watches team runs cross 50 and 100.
- Color-blind option: set_cb_ball() swaps the ball's material (hi-vis yellow,
  emissive) from a HUD toggle; choice is per session.
- OGG: all 15 wavs converted to OGG Vorbis q2 with ffmpeg; preload paths
  updated; meta.gd's ambient loop handles both stream types. WAVs removed.

## What it costs

- Build size: sounds 836K -> ~120K source; the pack drops accordingly.
- Frame rate: none.
- Effort: S each, as listed.

## Test notes

Headless regression PASS (result reached, no script errors). Engine import
pass regenerates .import files for the OGGs; the export packs them.

## Verified already-built (not redone)

#10 super over, #11 free hit, #17 difficulty levels, #24 field presets,
#138 screen-shake feedback.
