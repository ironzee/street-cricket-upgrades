# Rooftop XI — 200-task gameplay/functionality upgrade (the gameplay pass)

Ledger numbering continues from the UI pass (last item #268, last ship batch-99).
Gameplay items: #269-#468. Ship batches start at batch-100. Same gates: headless 0 SCRIPT ERRORs,
gdUnit 6/6, staged diff QA-hook-free, screenshot evidence per item, honest distinctness labels.

## Research grounding (done 2026-12-11, before the task list)

- Shot mechanics + line/length -> shot selection: cricwall.com/learn/batting-shots (shot families,
  front/back foot split, selection table: full->drive/defend, short->cut/pull/hook, spin->sweep/step out,
  pads->flick/glance; pull-vs-hook decided by height; sweep vs slog sweep by intent; risk per shot).
- Stance/trigger: pitchvision stance + trigger-movement articles; sikana grip/stance (bat down tapping
  guard, side-on, weight on balls of feet, backlift toward slip, trigger step as bowler releases).
- Fielding: armaghcricketclub.com academy guide (long barrier vs attacking pickup, soft hands, throw
  mechanics front-shoulder-to-target, direct hit vs relay, backing up at BOTH ends, bowler backs up the
  keeper end, mid-on/off back up the bowler end, communication "mine", ready-position reset).
- Field zones: cricketresolved.com fielding positions (all 30 named zones for shot-zone mapping).
- Street/tape-ball rules: sportageous tape-ball rules + chai.games khel-kitab (6-8 a side, 8-10 overs,
  extras = 1 run, no LBW, one-bounce-out / one-tip-one-hand, trial ball, retire 25-50, hit out of the
  ground = six, time-boxed between deliveries).
- Z's directives (phonemsg-01M9J1Z9KCW3HFP66CFCK2G2MZ, phonemsg-01M9J209BPSPG2TSSBZN0324KT,
  phonemsg-01M9J23FZM96VFNJ8RZHBNFBJ2): 20-shot reference sheet is the shot list; bat DOWN with ground
  taps; shots execute properly and beautifully; shots tied to angles; fielders chase/collect/return to
  the wicket; bowler returns for throws; different run-ups and actions per delivery type; performance.

## Current-state findings that shape the plan

- teen.gd already authors 22 per-shot bat clips + 20 SHOT_POSES, but pick_shot_kind() only ever returns
  5 kinds (defend/loft/pull/cut/drive). The variety is built and never selected. Selection is the fix.
- Idle stance holds the bat up (bat_pivot ~30deg); bat_tap exists but fires randomly 50% and once.
- move_fielders() chases a fixed 0.25s lead on a decelerating rolling ball (fielders overrun; "running
  that direction and the ball goes away"); only 2 chasers; no pickup moment; returns are end-of-ball
  cosmetic tweens; the bowler is never part of the return chain.
- bowl_style() maps 6 delivery families to run/bowl clips, but runup_fast vs runup_spin and the bowl_*
  clips read near-identical at the batting camera; distribution also skews to "fast".
- Existing clips to reuse: wipe, appeal, throw, catch, dive, slide, keeper_ready, highfive, point, clap,
  signal_four, bat_twirl, bat_tap, bat_idle variants.

## The 200 tasks

### A. Stance and pre-delivery routine (#269-#286)
- #269 Bat-down stance: idle bat rests toe on the ground beside the back foot (new bat_idle clip pose), not raised baseball-style.
- #270 Side-on set-up: shoulders and hips side-on to the bowler in stance, head turned square to the pitch.
- #271 Three-tap ritual: bat taps the ground three times, timed to the bowler's run-up, EVERY ball (replaces the random 50% single tap).
- #272 Trigger movement: small back-and-across shuffle as the bowler's arm comes over.
- #273 Cricket backlift: bat rises toward first slip during the bowler's gather, replacing the vertical hold.
- #274 Guard mark: chalk guard line on leg stump the batter scratches at innings start and on a new batter.
- #275 Weight on the balls of the feet: subtle heel bounce while waiting.
- #276 Stance depth by bowler: deeper in the crease vs pace, up vs spin (delivery-aware home position).
- #277 Stance reset: batter walks back into guard between balls instead of freezing after a swing.
- #278 New batter entry: walk to the crease and take guard (umpire arm check beat).
- #279 Head-still settle: micro-pause with eyes level in the last beat before release.
- #280 Shadow practice: striker occasionally rehearses the next shot shape between balls (non-striker has #240 already).
- #281 Glove/helmet fidget variants between balls (adds to #113/#114 twirl/tap pool).
- #282 Non-striker grounds the bat inside the crease while waiting (currently stands loose).
- #283 Non-striker backup retimed to the bowler's gather, not a fixed tween at run-up start.
- #284 Lefty mirror check for all new stance routines (existing #51 mirror must cover taps/trigger/backlift).
- #285 Rain routine: batter wipes bottom hand on the shirt before tapping in wet matches (wipe clip reuse).
- #286 Practice mode: stance coach hint line while idle in practice.

### B. The 20 shots: execution, selection, zones (#287-#334)
Engine work first, then two tasks per shot (execution quality + selection/zone mapping).
- #287 Shot-selection engine: read delivery line AND length at swing time (full/good/short/bouncer x off/stumps/pads/wide) and pick the correct shot family, replacing the 5-kind pick_shot_kind.
- #288 Aim-angle to shot-zone map: the 20 shots distributed across the full 360 aim wheel per the shot wheel diagram, lefty mirrored.
- #289 Timing quality shapes trajectory per shot: middled vs early/late changes direction and height within the shot's real sector (early = in front of square, late = behind).
- #290 Shot-name truth: HUD/commentary shows the actual executed shot from the 20-shot list everywhere (currently coarse labels).
- #291 Risk per shot family: edges and misses weighted by the research risk table (hook riskiest vs pace, sweep lbw-free in street rules, etc).
- #292 Shot-locked animation: the picked shot's clip always plays to completion through contact (no generic "swing" fallback).
- #293 Forward defence execution: full vertical bat, soft hands, ball drops dead at the feet (visible kill of pace).
- #294 Forward defence selection/zone: default vs good-length on the stumps when the player taps (not swipes) with no aim; dead-ball sector straight in front.
- #295 Back-foot defence execution: back-and-across move, high elbows, ball angled down.
- #296 Back-foot defence selection/zone: rising good-length ball; sector behind square off side.
- #297 Straight drive execution: full face, head over ball, big follow-through past the bowler.
- #298 Straight drive selection/zone: full on the stumps; sector past the bowler both sides.
- #299 Cover drive execution: front-foot stride to the pitch, inside-out shape, kneel on the knee roll.
- #300 Cover drive selection/zone: full outside off; cover to extra-cover sector.
- #301 Off drive execution: straighter elbow, mid-off line, less flourish than cover drive.
- #302 Off drive selection/zone: full on off; between straight and cover.
- #303 On drive execution: closed shoulder, bat through midwicket line with balance.
- #304 On drive selection/zone: full on middle/leg; mid-on to midwicket.
- #305 Square drive execution: throw the hands at width, square of the wicket.
- #306 Square drive selection/zone: full and wide; point-square sector.
- #307 Back-foot punch execution: short-of-length, punch off the back foot with a snap, no full swing.
- #308 Back-foot punch selection/zone: short-of-length outside off; cover-point sector.
- #309 Square cut execution: back and across, wrists rolled DOWN on the ball, horizontal bat.
- #310 Square cut selection/zone: short and wide; behind point.
- #311 Late cut execution: let the ball come deeper, steer fine with an open face.
- #312 Late cut selection/zone: shortish wide; third-man sector.
- #313 Pull shot execution: swivel on the back foot, bat across the line at waist height, roll over it.
- #314 Pull shot selection/zone: short at waist; midwicket-square-leg sector.
- #315 Hook shot execution: high ball, head inside the line, hook fine with a full pivot (the risky one).
- #316 Hook selection/zone: shoulder-height short; fine-leg sector; top-edge risk sky high vs pace.
- #317 Leg glance execution: soft angled face, just deflect off the pads.
- #318 Leg glance selection/zone: on the pads; fine-leg sector, low scoring, low risk.
- #319 Wristy flick execution: closed face turned late through midwicket, head still.
- #320 Wristy flick selection/zone: middle/leg full or good length; midwicket sector.
- #321 Sweep execution: down on one knee, bat sweeps flat and low through square leg.
- #322 Sweep selection/zone: spin full on the stumps; square-leg sector.
- #323 Reverse sweep execution: same knee-down base, hands swap, ball goes fine on the OFF side.
- #324 Reverse sweep selection/zone: spin with off-side field up; backward-point/third sector.
- #325 Paddle sweep execution: softer, finer version of the sweep, pure deflection.
- #326 Paddle sweep selection/zone: spin on leg; very fine leg sector, ones and twos.
- #327 Lofted straight drive execution: full swing over the bowler's head, high elbow follow.
- #328 Lofted straight selection/zone: full on stumps + loft intent; long-off/long-on straight sectors, six value.
- #329 Slog sweep execution: the sweep with everything behind it, high over deep midwicket.
- #330 Slog sweep selection/zone: spin + loft intent; deep midwicket sector, six-or-out profile.
- #331 Ramp shot execution: get low, use the pace, lift over the keeper with a still head.
- #332 Ramp selection/zone: pace full on off/stumps + fine aim; over keeper/fine leg, boundary-or-nothing.
- #333 Shot wheel doc in-repo: one diagram mapping all 20 shots to sectors and triggers (dev reference).
- #334 gdUnit coverage for the selection engine: line/length/aim -> expected shot for all 20.

### C. Contact and ball-off-the-bat realism (#335-#350)
- #335 Contact always at the bat face: extend the carry-to-bat-plane fix so every shot meets the ball on the face, any timing.
- #336 Middled sound: thick crack when q >= 0.9 (distinct sample or pitch/vol curve on bat.ogg).
- #337 Edge sound: thin tick for edges; distinct from middle.
- #338 Pad/body sound: dull thud when the ball hits pad or body.
- #339 Outside edge trajectory: edges to the slips/third region off late contact on off-side shots.
- #340 Inside edge trajectory: onto pad, onto stumps (bowled), or squirting square leg.
- #341 Top edge: skier over the keeper/slip off hooks and ramps.
- #342 Bottom edge: ball chops into the ground and dies or rolls to the keeper.
- #343 Ball-off-bat pace by family: defence dead, punch firm, drive fast, loft slow-high, glance deflection-speed.
- #344 Swing-follow-through sync: bat path visually continues through the contact frame (no snap-back).
- #345 Swing-and-miss goes through to the keeper cleanly (keeper take + return, no ball freeze).
- #346 Late movement read: swung deliveries visibly curve in flight (windy-leather swing is a number; make it visible).
- #347 Seam/spin read: ball seam rotation rate differs pace vs spin in flight (ball_seam exists, tie it to type).
- #348 Bounce truth by surface: mat vs concrete vs grass bounce height/speed differ (surface_at exists).
- #349 Mistimed verticals: mistimed loft = steepling catch chance instead of a flat weak hit.
- #350 Contact camera nudge: tiny frame impulse on middled contact (hit feel) that respects reduce-motion.

### D. Fielding realism (#351-#392)
- #351 Interception-course chase: fielders run to where the ball WILL BE, solving position over time, not steering at the ball.
- #352 Rolling-ball prediction: friction/deceleration model for ground balls so chasers stop overrunning (Z's core complaint).
- #353 Effort by distance: walk/jog/sprint bands with matching run-clip speed.
- #354 Pickup moment: reaching the ball = distinct collect beat (bend + gather) and ball possession, no ghost-through.
- #355 Attacking pickup: side-on low pickup on the run for outfield ground balls (research technique).
- #356 Long barrier: knee-down barrier for hard ground balls near the boundary (research technique).
- #357 Fumble chance: hard pickups can bobble; recovery beat before the throw; costs a run.
- #358 Throw to the keeper end: flat throw to the keeper over the stumps when the run is at the striker end.
- #359 Throw to the bowler end: throw to the bowler's stumps when the danger is the non-striker.
- #360 Bowler returns to his stumps for throws: after his follow-through he gets back to the bowler-end stumps to take returns (Z's explicit ask).
- #361 Bowler unconditional walk-back: verify #221 fires after EVERY ball, not only some paths.
- #362 Keeper takes and breaks: keeper gathers throws and breaks the stumps on close strikers-end calls.
- #363 Bowler-end break: bowler takes and breaks on close non-striker calls.
- #364 Direct-hit run-out: accurate throws from the inner ring can beat the batter flat; stumps shatter beat.
- #365 Close-call beat: half-second slow-mo on direct hits (respects reduce-motion), umpire finger or not-out.
- #366 Backing up keeper end: bowler (or nearest) backs the keeper-end throw; overthrow possible if nobody there.
- #367 Backing up bowler end: mid-on/mid-off back the bowler-end throw (research).
- #368 Overthrows: missed backup = extra runs, ball rolls away, second chase beat.
- #369 Relay throws: deep balls use a relay fielder halfway in (research) instead of a hopeless heave.
- #370 Boundary slide save: slide + flick the ball back inside the rope (slide clip exists), saves the six.
- #371 Rope-aware catch: near the rope the catcher checks feet before completing the catch; step over = six.
- #372 High-catch positioning: fielder gets UNDER the descending ball early (research), not a late lunge.
- #373 Dive catch: dive clip triggers on reachable-but-far catches (exists unused?).
- #374 Catch call: the committed catcher calls it ("mine" head/arms beat) so two fielders stop colliding.
- #375 Give-up logic: chasers pull up when the ball clearly wins (ground balls too, not only aerial).
- #376 Throw variety: flat vs looping throw by distance; keeper-side bounce allowed on long returns.
- #377 Return accuracy by distance: longer throws scatter more; overthrow risk lives there.
- #378 Keeper-end lob standard: #250's keeper-to-bowler lob becomes the default dead-ball return chain end.
- #379 Ready-position reset: every fielder visibly resets to ready between balls (research mental reset).
- #380 Chase-to-throw chain timing: pickup->set->throw runs as one flow with no idle frame gaps.
- #381 Two-chaser limit -> smart second: second chaser cuts the ANGLE (backup lane) instead of trailing.
- #382 Fielder-ball collision truth: a fielder's body stops a hard ground ball he fails to gather (half-stop, then scramble).
- #383 Keeper up to the stumps vs spin: keeper stands up on spin overs, back on pace.
- #384 Keeper bye-chase: balls past the keeper get chased by the keeper himself.
- #385 Field presets honour the shot map: adapt_field reacts to the batter's real hit zones over the innings.
- #386 Inner-ring catching: bat-pad and short chances in the ring get a real catch attempt.
- #387 Chase assignment by throw lane: the chaser is picked by who can cut the ball's lane, not pure distance.
- #388 Fielder fatigue pacing: effort drops late in long innings (visual jog-down).
- #389 Wet-outfield fumbles: rain matches raise fumble chance and slow pickups.
- #390 Return-to-mark overlap: bowler's walk-back and the return throw chain never fight (queue, no tween war).
- #391 Fielder head-tracking: fielders watch the ball in flight (head_look) before moving.
- #392 gdUnit: chase solver tests (intercept point within tolerance; pickup before boundary when reachable).

### E. Bowling variety and realism (#393-#414)
- #393 Spin run-up redesign: short, slow, upright approach with small strides, visibly different from pace (Z's ask).
- #394 Pace run-up redesign: longer accelerating approach with a gather and bound.
- #395 High-arm pace action: distinct over-the-top release for fast balls.
- #396 Round-arm slinger action: lower arm for yorkers/slower balls (slingy read).
- #397 Off-spin action: cocked wrist, fingers over the ball, front-on-ish finish.
- #398 Leg-spin/googly action: side-on, big wrist, wrong'un variant flips the wrist the other way.
- #399 Carrom/doosra flick action: finger-flick release read.
- #400 Delivery stride variety: jump-out, slide-through and quick-arm variants within each family.
- #401 Release-point truth: yorker released earliest/lowest, bouncer latest/highest (aim point sells the ball).
- #402 Run-up speed maps to delivery speed: spin ambles, pace charges (already rs; make strides read it).
- #403 Yorker tell-free polish: yorker action readable but not a giveaway lamp.
- #404 Distribution fix: roll_delivery actually produces the variety (fewer plain "fast" repeats per over).
- #405 Follow-through: bowler completes across the pitch after release (no freeze at the crease).
- #406 Decelerate to walk: follow-through bleeds into a walk, then the walk-back (#221).
- #407 Ball wipe between balls: wipe clip on the shirt while walking back (research routine).
- #408 Ball inspect habit: quick look-and-roll of the ball in hand at the mark.
- #409 Captain-consult beat: bowler glances to the keeper/captain before starting the run-up after a boundary.
- #410 Bowler backs up the keeper end on returns (research: bowler belongs behind the keeper's stumps on throws).
- #411 Appeal on close calls: appeal clip on bowled/LBW-shouts with the cordon (#236 exists for cordon; add bowler lead).
- #412 Boundary frustration beat: kick-the-turf / hands-on-head after a six.
- #413 Trial ball: street-rules toggle where the first ball of a spell is a declared warm-up delivery (research street rule).
- #414 gdUnit: bowl_style coverage (every delivery type maps to its own run+bowl pair; no shared-clip collisions).

### F. Rules and scoring (#415-#436)
- #415 One-tip-one-hand toggle (street rule): one-bounce one-hand catches count as out.
- #416 One-bounce-out option for small games.
- #417 Tape-ball extras standard: wide/no-ball = 1 run + rebowled (verify current flow matches).
- #418 Byes and leg-byes: runs off pad/body get run out rules + score lines (no LBW in street).
- #419 Overthrow runs stack with completed runs.
- #420 Lost-ball rule: ball over the parapet = six and "ball lost" beat with a replacement-ball routine (street rule).
- #421 Retire-at-25 option: batter retires at 25 (or 50) and may return (tape-ball standard).
- #422 Free-hit polish: no dismissal except run-out on free hits, clear HUD state (exists partially).
- #423 Wide signal: umpire both-arms wide signal beat.
- #424 No-ball signal + call: umpire right-arm-out no-ball call.
- #425 Leg-bye signal: umpire leg-bye arm raise.
- #426 Dead-ball cases: ball stuck in props (plant, thela) = dead ball, no runs, rebowl.
- #427 Close run-out review: replay system (replay.gd) auto-shows direct-hit close calls, broadcast style.
- #428 Batter scorecard: balls faced, 4s/6s, strike rate on the scoreboard panel.
- #429 Bowler figures: overs-runs-wickets per bowler on the panel.
- #430 Chase math everywhere: need-x-off-y + required rate on the chase ticker (partially exists).
- #431 Super over on a tie.
- #432 Monsoon par score: rain-shortened chase target (DLS-flavoured simple par table).
- #433 Innings-break summary card: top scorer, best bowler, shot chart.
- #434 Match-result margin: won by x runs / y wickets with z balls left.
- #435 Last-man/retire-return ordering per tape-ball rules.
- #436 Rules presets: "street", "tape-ball league", "laws-ish" bundles selectable on the title screen.

### G. Performance (#437-#454)
- #437 Pool confetti spawns (currently new MeshInstance3D per burst).
- #438 Pool bat-trail dots (new mesh per dot per swing).
- #439 Pool dust motes/fireflies if they churn.
- #440 Kill per-frame tween creation in hot paths (audit create_tween calls in _process chains).
- #441 Hoist fielder chase math: one sqrt per fielder per frame max; share the ball-landing solve.
- #442 Ball trajectory ring buffer instead of array re-allocs (traj cap 1200).
- #443 Share AnimationLibrary instances across identical kid rigs instead of rebuilding per kid.
- #444 Animation player call audit: no play() spam when already playing (state checks).
- #445 Shadow quality tier on Web/mobile (fewer casters at distance).
- #446 Crowd/prop LOD: distant crowd to impostors or fewer joints.
- #447 Audio voice cap + priority (whoosh/sfx spam on busy frames).
- #448 Canvas label redraw throttle (score/ticker only on change).
- #449 String formatting out of per-frame paths (print/debug behind flags in release).
- #450 Physics step vs render decoupling check for Web frame pacing.
- #451 Release-mode resource purge: debug lines/labels excluded from exports.
- #452 Headless determinism: seeded QA sims reproducible for gates.
- #453 pck size audit: strip unused imports from the Web export.
- #454 FPS gate: automated headless frame-time budget check in the QA script.

### H. Feel and polish (#455-#468)
- #455 Ball-follow camera on big hits (subtle pan, respects reduce-motion).
- #456 Wicket slow-mo beat (exists? verify and tune).
- #457 Contact spark quality by shot family (ground-ball skids vs loft bloom).
- #458 Crowd ooh on edges and play-and-miss.
- #459 Milestone callouts: batter 25/50/100 with team reaction.
- #460 Shot-name toast styling per family (drives gold, risks rust).
- #461 Keeper/fielder bark bubbles on HUD edges only (field stays clean, per standing rule).
- #462 New-batter walk-in camera beat.
- #463 Over-change rhythm: field resets with pace, no dead air (partly #204; tune).
- #464 Victory/defeat match beats (team mob vs quiet walk-off).
- #465 Sound mix pass: balance whoosh/bat/crowd/rain levels per scene.
- #466 Difficulty curve retune with the new shot/risk engine.
- #467 Onboarding: first-over shot hints (aim -> shot name) for new players.
- #468 Practice-mode shot trainer: pick a shot, get its line/length fed, graded execution.

## Batch plan

13 batches of 15 tasks and one final batch of 5, with the same gates for every batch. Five verified web builds total, at gameplay milestones rather than after every merge.

| Batch | Tasks |
| --- | --- |
| 100 | #269 to #283 |
| 101 | #284 to #298 |
| 102 | #299 to #313 |
| 103 | #314 to #328 |
| 104 | #329 to #343 |
| 105 | #344 to #358 |
| 106 | #359 to #373 |
| 107 | #374 to #388 |
| 108 | #389 to #403 |
| 109 | #404 to #418 |
| 110 | #419 to #433 |
| 111 | #434 to #448 |
| 112 | #449 to #463 |
| 113 | #464 to #468 |

Publish checkpoints: stance and shot controls; all 20 shots plus contact and flight; fielding and returns; bowling and rules; final performance and polish. Z's follow-up on ball physics also calls for standalone checks of ball-type flight and pitch response, rolling deceleration shared with fielding, and continuity at bat contact. Track those checks separately from the 200-item tally; they must not inflate it.
