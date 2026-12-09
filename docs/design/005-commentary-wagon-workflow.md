# Design doc: commentary, wagon wheel, playtest gate, size script

- Upgrade items: #115, #131, #140, #183, #191
- Batch: batch-05
- Author: Instinct
- Date: 2026-12-09

## What the player sees

A commentary line appears under the score area after every ball ("BOWLED! The
stumps are broken.", "SIX! Off the roof and into the night!") and fades. The
result screen now has a SHOT MAP: a wagon wheel of where every scoring shot
went, gold for sixes, teal for fours, red for wickets.

## How it works

- Commentary: main.commentary_line() picks from template lines per outcome
  (wicket type, runs, wide, no ball); ui.set_comm() shows and fades it. Text
  first; voice clips are #116, later.
- Wagon wheel: extras.record_shot() already logged every shot's angle and
  distance; the new WagonWheel control on the result screen just draws that
  data. Refreshed once per result-screen showing from ui_skin._process.
- Playtest checklist: docs/playtest-checklist.md covers every screen (#140)
  plus the per-build pass/fail table (#183), wired into the QA gate.
- Size script: tools/size_check.sh fails over budget (pck > 3MB or total >
  45MB). Run it after every export.

## What it costs

- Build size: none (code only).
- Frame rate: none; the wheel redraws once per result showing.

## Test notes

Regression PASS. Screenshot pass shows the commentary line mid-match; the
wheel is exercised by the result-screen path in the auto test.
