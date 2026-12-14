# Story Play data

Real-match challenge levels for Story Play. Each level starts at the exact
state of a real match (score, wickets, overs, target, batters) taken from
ball-by-ball records, and asks the player to finish it.

## Layout

- `story/manifest.json` - chapters and level order. Both Story Play tracks
  (map/flow and tournament runtime) read this file.
- `story/levels/<chapter>/<scenario-id>.json` - one level per file.
- `story/data/raw/<cricsheet-id>.json` - the raw Cricsheet ball-by-ball
  record each level cites. Kept in-repo so the lint gate can re-verify
  every level without network access.

## Rules

1. Never hand-type a starting state. Extract it:
   `python3 tools/story/extract_checkpoint.py story/data/raw/<id>.json --innings 2 --over 18`
2. Every level must pass the gate before commit:
   `python3 tools/story/lint_levels.py`
   The gate recomputes each level from its raw data file and checks the
   honest-labeling rules (a level based on a real loss must be tagged
   `rewrite_history: true`).
3. Player names: `name` is what the UI shows; `data_name` is the Cricsheet
   registry name used for verification.
4. Sources: every historical intro links its cited scorecard and ball-by-ball
   record, credits Cricsheet and its ODC-BY license, and distinguishes the real
   chase finish from the player's objective. Fictional intros do not show
   historical source links. Use exact provider permalinks from the records;
   update the match-host list in `scripts/story/story_credits.gd` if adding a
   new verified provider.

## Scenario launch contract (Batch 1 seam)

Batch 1 (map) emits `story_launch(scenario_id)` from ui_skin.gd; the Batch 2
runtime (scripts/story/story_run.gd) accepts only ids that resolve to a
level file under `story/levels/`, and returns via
`ui_skin.open_story_map(result)` with `{}` for quit/back or
`{"scenario_id": ..., "outcome": "win"|"tie"|"loss"}` on completion.

## Level progress and local counters

The existing Story Play save stays keyed by `scenario_id`. An old clear reads
as one star without fabricating its finishing margin or old gameplay counts.
Attempts are counted when Play or playable Retry starts, including attempts
later abandoned. Retries are the subset begun from the result card's Retry
button. Retry Save never starts an attempt. Wins count only saved gameplay wins,
not qualifying ties or administrative progress seeding. Historical data and
first-clear payouts are independent of the rating; a later result cannot lower
the best star count or pay again.

The default rating is one star for a clear and zero otherwise. The optional
entry field `star_margins` accepts increasing positive integer `two` and
`three` thresholds in legal balls remaining for a win. No production thresholds
are assigned yet. The QA fixture uses synthetic thresholds only. Historical
outcomes, targets, and checkpoints are never changed by star grades.

## Data license

Ball-by-ball records come from Cricsheet (https://cricsheet.org/),
Open Data Commons Attribution License (ODC-BY) / CC BY 4.0 for XML.
See LICENSES.md. Re-check https://cricsheet.org/licensing/ before shipping
data in a public build (a licensing change was posted 2026-10-07).

## Fictional exhibitions

Each route entry sets `historical` explicitly. `true` points at `story/levels`
and still requires raw delivery verification. `false` points at the separate
`story/exhibitions/<chapter>/<scenario-id>.json` folder. The exhibition has
invented `exhibition.home` and `exhibition.away` team names, only invented
single-token character names, an authored chase state, and one invented
bowler role per remaining over. Do not set an actual venue, date, source,
league result or historical finish. The map and intro label the stop
"Fictional exhibition," and its result only describes the player's finish.
The city/state is a location on the tour, not a real match venue claim.

## ODI World Cup finishes

The separate ODI chapter is an ordered challenge list, not a recreation of one
bracket. New levels follow the current global route; existing numbers do not
change. A full ODI chase runs to 300 legal balls unless the target is reached or
the batting side is all out. Cite the bowler of every remaining over. Do not
project a recorded bowler into an unrecorded over after an early historical
finish. The player's regulation result is saved independently of the official
outcome. Any historical tiebreak belongs in the source-backed notes, not in a
generic Super Over launched from this chapter.

## Tournament and objective model (development)

The model separates an official knockout path from alternate game results.
An authentic event needs a sourced event fixture list and preserves official
advancement even when the player rewrites an individual game. Fictional draws
advance their gameplay winners; they are never presented as actual events.
The existing four-team Rooftop Cup has a fictional bracket screen and resumes
its saved semifinal/final. A historical event picker and user-defined roster
are not wired. An ordinary match does not advance the Rooftop Cup.

The group table currently supports equal quotas, two points for a win, one
for a tie/no-result, and net run rate from total runs and total legal balls
across completed matches. All-out sides are charged the full quota; incomplete
chases use actual legal balls. The alphabetical fallback is display order,
not a qualification tiebreak. Event-specific tiebreak rules and DLS-adjusted
matches need their own verified inputs and must not be calculated as ordinary
full-quota results.

A chase wins at the target; a defense loses if the opponent reaches that same
target. At the end of a regulation chase or defense, a score one below target
is a tie. Survival requires reaching the legal-ball limit while retaining a
wicket. The Tournament screen
opens two optional fictional drills: defend ten runs in one over through
the interactive bowling controls, or bat through one over with one wicket
left. Both return to the challenge screen without modifying the cup, the
200-level route, first-clear awards, or wallet. The default historical
and fictional campaign chases are unchanged.
