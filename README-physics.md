# Rooftop XI ball physics (scripts/physics.gd)
Sources: theconversation.com/how-cricket-balls-move-the-science-behind-swing-seam-and-spin-267965 ; news.bbc.co.uk/sport2/hi/cricket/skills/4177934.stm ; dangermouse.net/cricket/batting.html
- Delivery types: fast, swing in/out, seam, yorker, bouncer, slower ball, off spin, leg spin, googly. Each has km/h range, flight arc, swing (late lateral accel), seam kick, turn at the bounce, grip (pace lost off the pitch), weighted line and length.
- Length picks the pitch point and bounce so ball height at the bat matches: yorker ~0.2 m, full ~0.55, good ~0.95, short ~1.55, bouncer ~2.15 (game units).
- Over phases: pace early, spin in the middle, yorkers/slower/bouncers at the death; harder levels mix more.
- Shots: choose_shot picks drive/cut/pull/hook/sweep/glance/loft/defence from aim, height, line. Quality = timing bell (width scales with level) x shot fit to height/line x reach. Miss, edge (late = outside edge, early = inside edge), or clean hit with direction shifted by timing.
- Edges can be caught behind by the keeper; others use fielders.

## Shared flight and fielding (batch-105)

- Leather, tape, and tennis settings and mat, concrete, and grass responses are game tuning, not measured coefficients. Bounce varies with wetness; ground rolling slows by surface. The shared integrator advances the ball during batting and the bowling challenge.
- Fielding forecasts copy that state, advance it without consuming match randomness, and select an arrival point the fielder can reach. Forecast and live substeps differ, so positions need not be bit-for-bit equal. The opposition's bowling-challenge shot preview remains an estimate.
- Flight after blade contact and missed deliveries continues in-world; the collection and throw determine when a fielded shot settles.

## Both-end returns (batch-106)

- The running clock is shared with throw arrival. Wicket contact checks the moving ball against the stump plane, or the held ball against the wicket; the batter's position at that end is checked at contact. A lead-foot or grounded-bat offset is a game approximation, not full bat-tip or sole contact. The completed runs stand; the interrupted run does not.
- At the roof's playable boundary, a catch checks takeoff and landing footing from the rig's foot positions. A short or late slide can put the ball back into play, if the fielder stays inside. The painted inner ring is not the boundary.
- Rules references: [MCC Law 38, Run out](https://www.lords.org/mcc/the-laws/run-out/), [Law 19, Boundaries](https://www.lords.org/mcc/the-laws/boundaries/), and [Law 33, Caught](https://www.lords.org/mcc/the-laws/caught/). The opposition batting in interactive bowling still uses a separate scoring preview; the live pickup and return state machine applies when you bat (including pass and play).

Run the return/catch scenario probe with `godot --headless --path . --script tools/qa/field_returns.gd -- --auto --seed=1 --tod=day`.

## Fielding choices (batch-107)

- Fielders consider interceptions, angle of approach and the path back to the wicket. Their speed drops late in longer innings. The second fielder backs the most likely miss rather than running to the same point.
- A hard low ball can deflect off a lower-body collision proxy. Close bat-pad catches use a short catch animation with the live ball. Return paths are tuned curves (some long returns skip on the surface), not exact ballistic reconstructions. Batting shot zones use the early post-contact vector, not the ball location after it has been returned.
- Spin and seam have different keeper depths. The keeper chases a miss; scoring byes and leg-byes separately is later rules work. Boundary escapes still settle as dots or wides under the existing street rules.

Run `godot --headless --path . --script tools/qa/field_play.gd -- --auto --seed=1 --tod=day` for the new fielding scenarios.

## Fielding gate and bowling release (batch-108)

The wet gather and bobble run on longer clocks than the dry pickup. The bowler's mark is reached after the live return, never by moving the bowler in a competing tween. The chase reach tests cover the reachable and too-late cases. A fielder's head follows the live ball and blends away as the delivery ends.

Both playing modes sample the same procedure at release: choose the delivery first, play its actual run-up and wrist pose, then start flight at the ball attached to the bowling hand. Physics still sets pitch length, velocity and movement. Release timings and hand heights are game scale, not measurements of real bowlers. The animation shows the wrist direction, but the hands do not have articulated fingers.

Run `godot --headless --path . --script tools/qa/bowling_actions.gd -- --auto --seed=1 --tod=day` to check hand positions, timing, wrist variants, wet pickups, gaze and walk-back ownership.

## Optional street rules (batch-109)

By default catches must be taken on the full and every delivery begins the innings normally. Settings can turn the first delivery into a no-score trial, or allow a first-bounce dismissal. One-tip-one-hand has the smaller reach window. Neither catch variant permits a dismissal on a free hit or a no-ball. Player bowling can overstep at the top of the pace meter; the same one-run penalty and rebowl apply as when batting. The settings do not change the standalone bowling challenge's delivery count.

When batting, a ball that gets away from the keeper may send the batters off for a bye. A ball off the pads can do the same for a leg-bye; it can still hit the stumps, but street play does not call LBW. The same crease checks apply to these runs as to an ordinary fielding return. The scorecard puts them under extras, leaving the batter's runs unchanged. This is a house rule; the keeper chase while batting has more detail than the opposition scoring preview when you bowl.

## Batch 110 street-scoring notes

Rain removes one chase over in monsoon matches with at least two scheduled overs. The target is one above the par calculated by the game's small, fixed resource table. This is an arcade rule, not official Duckworth-Lewis-Stern. See the [ICC resource explanation](https://www.icc-cricket.com/news/icc-media-information-duckworthlewis-calculations-explained) for the real method.

The leg-bye knee gesture and arm signals follow the [MCC umpire signals](https://lawsofcricket.lords.org/umpire-signals). Pause or Results > Card shows the two innings' player figures. When the opponent's innings is simulated, it does not invent a spatial shot map.

## Rules presets

Cycle the rules on the title screen. Street leaves LBW off. Tape-ball League starts with a trial, enables first-tip one-hand catches, retires batters at 25, and allows the last player to bat solo in a full six-player game. Retired batters can come back in retirement order after the bench runs out. A solo batter must return to their starting end to bank a pair. Laws-ish removes the wall bonus and calls LBW on clearly straight low pad hits; it does not claim to model every MCC condition. The individual trial, catch and retirement settings are still available.

## Shot Trainer

From the title, open **Shot Trainer**, choose a stroke and start a five-ball drill. The feed repeats the selected stroke's line, length and pace/spin family. Use the displayed direction and swipe length, or tap Swing for defence. Timing and blade contact still determine the grade; the trainer does not auto-hit the ball. Pick a different stroke from the trainer menu between drills.
