## b141 grip review (local candidate)

- Restrict the retargeted bank to Pull Shot and Square Cut. Keep the b140 motion for all other shots.
- Keep both hands aligned to the moving handle by checking both arms at every sample. Guide the blade along separate, smooth translation and turn arcs through the crowded swing and return phases.
- Verify both stances and both shots at 960 Hz, including blade contact, grip separation, body clearance, the down-cut finish, and motion continuity.
- Ease the Pull Shot inside-line correction in just before contact, which removes a snap seen on deliveries slightly inside the trainer line.

# Changelog (upgrade #231)

## b141: Five retargeted batting shots

- Retarget Cover Drive, Forward Defence, Pull Shot, Square Cut and Sweep from the supplied motion. Start at the v2 backlift. Trim the source reset, shorten the attack pause, check the defence on the actual hit pose, and finish the square cut down.
- Keep the current batter, original bat, Orthodox v2 stance and straight drive, and all other shots. Very low cover drives retain their prior motion where the longer bat cannot follow the new path. Ball contact still uses the moving blade.
- No changes to swipe or drag controls, gameplay camera, delivery or shot timing, or scoring rules.

## b140: Orthodox batting stance and front-foot straight drive

- Retarget only the supplied Orthodox v2 stance and front-foot straight drive. Keep the current batter, textures, bat, and two-handed grip. The drive uses its existing gameplay clock and still hits on the moving blade.
- Keep the other batting shots, drag and swipe controls, camera, feed settings, scoring, and original asset files unchanged.

## b139: Shot variety and reachable batting feeds

- Use the selected shot's legacy movement as the body reference for the integrated batter. Add distinct bat paths and follow-throughs, keep both hands on the supplied bat, and keep contact on the moving blade.
- Lift the bat back and up during the run-up. Keep the original model and bat files untouched.
- Aim normal CPU deliveries at the batting plane: 65% around the stumps, 25% just outside off, and 10% leg side. Cap incoming height for each length; reserve bouncers and wides for rare deliveries. Leave swipe and drag controls, gameplay camera, swing timing, and scoring rules in place.

## b138: Batting performance

- Avoid redundant swing-pose solves during the fixed physics loop. Keep every blade-to-ball probe and draw the swing once per rendered frame.
- Reuse geometry and rule out grip candidates that cannot beat the current fit. Keep the b137 stance, grip, controls, camera, ball physics, and scoring.

## b137: Batter stance, grip, and pads

- Base the waiting and ready poses on the supplied batter motion. Rest the bat toe by the back foot, lift toward the stumps, and keep both gloves on the supplied bat through contact.
- Tuck the waiting elbow, fix the right sleeve weights on a separate in-game copy, and use white pads in the game. Keep the original model and bat untouched.
- Keep controls, camera, delivery timing, ball physics, and scoring unchanged. Verify a real swipe against the moving blade and rerun the hands-off scoring test.

## b134: Animation, camera and match polish

- Pace the Mixamo feet using the ground each player actually covers. Drag to sidestep without turning away from the bowler. Keep the original movement, release, swing, and catch mechanics.
- Stand the batter taller, keep both gloves on the flame bat, and tap beside the back foot. Keep the keeper's existing low catch, make the square-leg umpire stand up, and ease the close ring's waiting crouch.
- Even out the bowler/fielders' arm tones, keep the existing batter and keeper skin masks, and tint the keeper's pads from his team's kit. No mesh or texture resolution was reduced.
- Separate Daily and Today on the main menu. Clear the abandoned match HUD and show a dedicated stumps/balls tally for Bowling Challenge. Hands-off batting tests confirmed only valid extras score without bat contact; cricket scoring is unchanged.

- Start bowling wide, zoom in as the delivery nears the striker, and widen while following the live ball after contact. Reduced-motion mode keeps the wide lens.
- Keep the keeper opaque and separate the batting sightline with camera framing. Hide flying birds during either side's deliveries; restore them between balls.

## b133: Rigged players and flame bat

- Use Z’s skinned batter, bowler, and keeper, with a shared bowler mesh for the fielders. Keep the previous player art available with `?players=legacy` (web) or `--legacy-players` (desktop).
- Keep the original shot and delivery clocks and gameplay rig. Drive cricket poses on the new Mixamo skeletons, fit both gloves to the flame bat, and keep the visual keeper farther back without moving the gameplay catch zone.
- Preserve full texture resolution and original mesh geometry. Recolor kit areas only.
- Even out the batter and keeper arm tones at the sleeve cuffs, match the keeper to his fielding kit, plant both feet in his catch crouch, and give the flame bat a clear silhouette in the batting guard.
- Keep the bat knock and spoken shot name; remove crowd noise and achievement chirps from batting shots.

## b132: Bat contact audio

- Start the recorded willow-on-ball sound right at contact. Give middled drives a sharp willow TOK with a room tail blended into the strike. The echo gets shorter and quieter on ordinary hits, blocks and edges. Keep other sounds and play unchanged.

## b131: Batting visibility, daylight and pause-menu fixes

- Keep both pause-menu columns and volume sliders inside the panel with matching side margins across phone sizes.
- Keep the striker, non-striker and bowler opaque on Compatibility/WebGL. Only apply a private fade material to a keeper who crosses the camera-to-batter line. Lift and angle the batting camera to separate the foreground stumps from the batter and the ball.
- Default the time setting to Day, including upgrades from the old Auto setting; keep Dusk selectable. Increase daytime contrast and strengthen soft contact shadows under players and wickets.
- Remove pitch ripple and detached sky effects in every venue. Keep ground birds away while either side bowls.
- Remove partnership and build stamps from the on-screen HUD and move the pause actions clear of the title. Leave batting drag and swipe controls unchanged.

## b130: Rooftop lighting pass

- Give the Brooklyn court textured concrete with procedural variation, normal and roughness detail, and material occlusion. High quality adds screen-space AO.
- Strengthen soft directional shadows and add contact shadows under players and stumps. Keep highlight roll-off with ACES, Fresnel on player silhouettes and a diffuse-wrap approximation for skin scattering.
- Start in daylight. Dusk is available in settings with restrained glare, bloom and background haze. Keep the sky clear of detached legacy neon signs and leave the roof dry.
- Reflect the sky in flat window panes. No puddle or water caustics.
- Push closer during the bowler’s run-up and move to a clearer side angle for the batter, ball and wickets. Fade the keeper only if their projected silhouette crosses the sightline. No timing, collision, or scoring changes.

## b129: combined rooftop test build

- Keep b128's two-thumb, swipe-only batting controls, single-use hint and close run-up camera with b127 ball follow.
- Confine delivery choices and Release to bowling; clear bowling state when leaving for the menu.
- Give settled balls to the bowler if the fielding chase stalls. The last-resort dead-ball reset credits completed runs only and readies the next delivery.
- Add packed-build regression scenarios for two-thumb batting, role-specific HUD and stalled runs.

## b123: NYC environment

- Brooklyn uses Ironzee's fourteen 4K models, with the NYC rooftops, street canyon and Manhattan layers, cedar tank, lanterns and a brick/parapet and concrete court. Uses the original 4K sky-only plate for the golden and sunset looks.
- Includes the reviewed square-leg umpire facing and landscape results fixes.
- Sources are archived in the private repo. No public deployment.

## Staged: landscape match results and umpire facing

- Rebuilt the landscape match result as three aligned panels: one set of maps, the full score and actions, and scrollable over-by-over stats. Hid the match HUD while results are open.
- The square-leg umpire faces the striker before delivery, turns toward contact, and returns to the striker between balls.

## Staged: fitted Beach Cricket players

- Replaced the on-field character art with fitted Beach Cricket bodies, hairstyles and protective gear. Rooftop XI kits and jersey numbers are applied to the new uniforms. Reprojected details from Ironzee's 4K kit masters into lightweight fabric maps. Stitched panels, seams and jersey numbers stay dynamic.
- Existing shot, run, bowling and fielding animations and contact calculations stay on the original Rooftop XI rig.

- Added Ironzee's 27-piece rooftop art set as scenery, sidelines gear, posed spectators and a neighboring-rooftop kite duel. Existing playable characters, ball, stumps and collision shapes retain their original motion and behavior.

## batch-120: audio

- Replaced the static ambience with a calm music loop. The title AMBIENT toggle now switches music without changing rooftop lighting.
- Swapped in recorded leather-and-willow contacts and cricket pitch impacts. A swing and miss no longer plays a bat impact.
- Bot wides are less frequent. Player aim is more forgiving, with an amber marker when aimed close to a genuine wide.

## batch-119

- Outfielders stay at least two feet outside the painted ring and eight feet from the batting positions. The bowler and keeper keep their own roles.
- Restored the manual RUN control from b115: batters hold their creases until the player calls a run.
- Added the "Made by Ironzee" credit to the title screen.

## Baku rooftop art pilot

- Replaced the two water tanks with ribbed tanks on cross-braced stands and redrew the pitch-side XI mural. This changes the scenery only; the pitch, rebounds and scoring are unchanged.

## Authentic ODI replay prototype (local)

- Five 2011 knockout chases can be tried from the official record, including two South Africa checkpoints for comparison. The replay uses the 50-over limit; any balls beyond the recorded finish are simulated and go to an unnamed bowler. Official records, the fictional Cup and the 200-level campaign do not change.

## Tournament history (staged)

- The Cup screen links to a view-only record of the seven 2011 World Cup knockout matches. It does not change the fictional draw, unlock Story levels or award progress.

## Story Play numbered path (staged)

- Dallas is Level 1 of the U.S. Tour. A single scenario manifest orders verified levels across chapters; progress still reads the original Story Play save. This changes no rewards.

- Reno, Des Moines and Richmond join the U.S. Tour as fictional chases (Levels 29–31). When a selected badge sits away from its city, the map traces the link to the actual city location without moving or shrinking the buttons.

- Little Rock, Omaha and Indianapolis join the U.S. Tour as fictional chases (Levels 32–34). Atlas badge positions are adjusted to keep every existing touch target at full size.

- Cheyenne, Columbus and Jackson join the U.S. Tour as fictional chases (Levels 35–37), including a one-boundary finish in Jackson that can also bring up a century.

- Sioux Falls, Nashville and Greenville join the U.S. Tour as fictional chases (Levels 38–40). Greenville needs eight from the last over and only a win advances the campaign.

- Fargo, Wichita and Birmingham join Story Play (Levels 41–43). The U.S. Tour uses smaller number badges without shrinking their touch targets, so more of the states are visible.

- Charleston, Baltimore and Dover join Story Play (Levels 44–46). Baltimore and Dover keep distinct city anchors, badges and index entries.

- Newark, Providence and Burlington join Story Play (Levels 47–49). The Northeast view adds room for separate tap areas without increasing the size of the number badges.

- Hartford, Manchester and Portland, Maine join Story Play (Levels 50–52). Find a city lists the two Portlands with their state abbreviations.

- Anchorage and Honolulu join Story Play (Levels 53–54) with their own labeled maps. This brings the U.S. Tour to all 50 states, not to the eventual Level 200 finale.

- The ODI World Cup chapter brings three verified 50-over finishes into the campaign as Levels 55–57. Each is a standalone regulation challenge, separate from the real historical result and any tiebreak.

- Nagpur extends the ODI chapter at Level 58, then Sydney and Johannesburg continue the T20 chapter at Levels 59–60. The route keeps the existing tabs and saved numbers, switches back from a 50-over cap to 20 overs, and preserves Johannesburg's real last-pair finish beside the player's alternate result.

- Mumbai, Birmingham and Bridgetown extend the verified route through Level 63. Birmingham keeps a carried century quiet, allows a wide to win without another legal ball, and treats a scoreless last over as a non-clearing tie; Bridgetown brings in the last batter at nine down and only ends the chase on the tenth wicket.

## batch-113 (final play and training)

- #464 Win camera frames the squad coming together; a loss gets a quiet walk-off instead. Reduce Motion keeps the camera steady and skips movement.
- #465 Scene-aware sound levels keep contact above the crowd and whoosh, lower the ambience during practice and rain, and apply the sound setting to the positional crowd.
- #466 Easy gives newer players more margin on basic strokes; Hard tightens timing on riskier shots and moving balls; Normal keeps the core timing with slight help on defence.
- #467 New players see the name of the stroke their current aim would select during their first batting over.
- #468 Shot Trainer opens from the title, offers all 20 reference strokes, feeds a matching type, line and length, and grades the actual result of each attempt.

## batch-112 (pacing and feel)

- #449 Practice tutorial and result labels update only on changes; delivery trace formatting is opt-in on release builds.
- #450 Both batting and player-bowling use a bounded 120 Hz live physics clock independent of render cadence.
- #451 Debug mesh and label are created only on demand in debug builds; F3 cannot add them to the release scene.
- #452 Two fresh seeded match runs now give an identical bowling, batting and result trace. Automated bowling input no longer uses real-time tap debounce.
- #453 Web pack excludes site builds and duplicate icon/splash imports in generated directories.
- #454 Added a headless pacing gate with a p95 budget, stall ceiling and completed-delivery check.
- #455 Big hits get a bounded camera rise that follows the ball and stops with Reduce Motion.
- #456 Shortened the stump slow-motion beat and adjusted its speed so it doesn't hold the next setup as long.
- #457 Contacts distinguish a ground skid, loft sparks and a small nick, scaled by contact quality.
- #458 Play-and-miss and edges now have separate crowd reactions in both batting and bowling.
- #459 Individual 25, 50 and 100 scores get a named milestone and teammate reaction.
- #460 Shot timing feedback uses a family tint for drives, defence, risky strokes and edges.
- #461 Keeper and fielder calls use a HUD-edge chip, never floating over the players.
- #462 The camera briefly follows the incoming batter after a wicket; a tap or Reduce Motion skips it.
- #463 The over change stays on the field and overlaps the reset with a shorter handoff.

Separate scoring fix: when the user is bowling, a missed or pad-deflected ball can go straight to the keeper or be chased, picked up and returned. Opposition batters can run, with a direct-hit attempt at the striker's end using the runner's crease position. The card splits byes, leg-byes, wides and no-balls, and doesn't charge the bowler for leg-byes or award them run-outs.

## batch-111 (rules gate and first frame-cost pass)

- #434 Every match result now reports runs or wickets won by, with balls remaining on a chase win.
- #435 In a full six-player tape-ball innings, retirees return in order before going to the last batter, who must make it out and back to score two.
- #436 Title presets select Street, Tape-ball League or Laws-ish. The latter removes wall bonuses and enables a simplified straight-pad LBW call.
- #437 Confetti reuses up to 60 pieces with one shared mesh.
- #438 Bat, ball and review trail dots reuse bounded mesh instances and age without tweens.
- #439 Bounce dust uses a small reusable bank; golden motes and dusk fireflies each use a fixed MultiMesh.
- #440 Spin step-out uses timed movement instead of a tween in the frame loop; trail fades run on the same effect clock.
- #441 Catch and intercept selection share a ball forecast, with squared reach gates before the final exact distance.
- #442 A fixed-size trajectory ring keeps the last 1,200 samples in order and resets without reallocating.
- #443 Identical teen rigs use a typed shared animation library; fallback GLB rigs share normalized libraries without changing the imported versions.
- #444 Unchanged loop selections no longer reissue AnimationPlayer.play or disturb independent playheads.
- #445 Mobile/Web runs shorter, two-split shadows and skips spectator/small prop casters; low quality still disables them.
- #446 Distant spectators and the satellite dish switch to simple geometry, and off-screen rigs stop updating when their proxy is active.
- #447 Effects have tiered four/six/eight voice limits; stump and umpire cues can replace lower-priority sounds.
- #448 Score/ticker updates run only when match data changes. A stationary timing marker no longer redraws each frame.

## batch-110 (street scoring and innings presentation)

- #419 An unbacked overthrow adds a new running leg on top of completed runs, including after three; the score counts only grounded legs.
- #420 A six over the parapet loses the ball. The next delivery starts with a fresh, unscuffed replacement.
- #421 Optional retirement at 25 or 50 batter runs brings in the next batter without adding a wicket. A retiree can resume the same score when the bench empties.
- #422 The free-hit badge works when bowling too; wides, no-balls and dead balls do not consume it, and a run-out is still valid.
- #423 A wide now uses a proper two-arm signal and a spoken call.
- #424 A no-ball uses a distinct right-arm signal and a spoken call.
- #425 A leg-bye uses a raised knee and hand touch, separate from wides and no-balls.
- #426 A slow ball that lodges in a planter or the chai cart becomes dead and is re-bowled with no score change.
- #427 Very close direct hits trigger a dedicated, skippable run-out broadcast replay at the affected crease (outside reduced-motion mode).
- #428 Pause and result scorecards show each batter's runs, balls faced, fours, sixes and strike rate.
- #429 The scorecard shows each bowler's overs, charged runs and wickets, excluding run-outs from their wickets.
- #430 Need, balls left and required rate use the same calculation in chase HUDs, pause and innings breaks.
- #431 Extends the existing super over: the opponent's reply can now be bowled interactively; a tied reply starts another super over, with a draw after the third tied round.
- #432 Monsoon matches of two overs or more can lose one chase over and use a roof-cricket par table, not the official DLS method.
- #433 The innings-break card shows the top batter, best bowling figures and an available shot map before either chase.

## batch-109 (bowler reactions and optional street rules)

- #404 Bowling selections now suppress repeat-heavy overs and make rarer spin and change-of-pace deliveries available.
- #405 The bowler crosses the pitch with a continuous, two-step follow-through driven by the release action.
- #406 The follow-through slows into a recovery walk before the walk-back to the mark.
- #407 The held ball can be wiped against the bowler's shirt while he walks back.
- #408 At the mark, the bowler sometimes inspects and rolls the ball in his hand.
- #409 After a boundary, a pre-run-up glance and gesture acknowledge the keeper before the next ball.
- #410 The bowler covers the keeper-end throw from behind the stumps, even if a teammate owns the first backup lane.
- #411 A bowled or LBW ruling triggers the bowler's own appeal before the reaction gives way to the walk-back.
- #412 Conceding a six can give the bowler a turf scuff and hands-on-head reaction.
- #413 Settings can declare the first ball of either played innings a trial ball with no score, wicket or legal ball recorded.
- #414 gdUnit verifies all 13 delivery types have distinct, present approach and release clips.
- #415 The one-tip-one-hand setting permits a close one-handed catch after the first bounce.
- #416 The separate one-bounce setting permits either hand, with a wider gather and distinct two-handed scoop.
- #417 A wide or no-ball awards one and is re-bowled; a no-ball takes precedence over a wide. Batting and player bowling use the same rule.
- #418 Loose misses and pad deflections can produce live byes and leg-byes when batting. Keepers can run out either runner on the return, completed extras stay on the scorecard, and street play has no LBW.

## batch-108 (fielding gate and bowling actions)

- #389 Wet fielding raises the fumble chance and slows gathers and recovery.
- #390 The bowler's walk-back waits for the live return; only one movement owns the bowler at a time.
- #391 Fielders smoothly look toward the live ball even before their feet move, and relax their gaze once it is dead.
- #392 gdUnit now checks intercept reach and a reachable pickup before the boundary versus an impossible chase.
- #393 Spin run-ups are shorter and upright, with smaller steps.
- #394 Pace starts deeper, accelerates and bounds into the crease.
- #395 Fast delivery uses an over-the-top release; the launched ball starts in the animated hand.
- #396 Yorker and slower actions sling closer to shoulder height.
- #397 Off-spin cocks the wrist in the gather and rolls it over in a more front-on action.
- #398 Leg spin loads side-on; the googly turns the wrist in the opposite direction.
- #399 Carrom and doosra use their own wrist flick and release poses.
- #400 Bowling actions cycle jump-out, slide-through and quick-stride paths across each family.
- #401 Yorkers release earliest and lowest; bouncers release latest and highest.
- #402 Delivery speed scales the cadence and timing of the run-up in batting and player bowling.
- #403 The yorker uses the same approach and aiming marker as pace. Its lower arm action shows up late.

## batch-107 (fielding decisions and keeper play)

- #374 One fielder calls “Mine,” signals and takes the catch lane. Nearby teammates clear space.
- #375 Chasers visibly brake when a ground ball is too quick to catch before the roof edge.
- #376 Short returns fly flat; long throws loop higher, with a playable skip into the keeper on eligible throws.
- #377 Throw dispersion grows with distance, so deep throws have more overthrow risk.
- #378 On a routine striker-end return, the keeper lobs the same ball to the bowler before the next ball.
- #379 Fielders move back into position and plant for the next delivery instead of resetting into an idle pose.
- #380 A pickup feeds straight into the set and release poses; the throw leaves the hand at release.
- #381 The second chaser cuts behind and beside the lead fielder, giving a separate backup angle.
- #382 A hard ball can hit the fielder's lower body, deflect and stay live for a second gather.
- #383 The keeper stands up and uses a tighter stance for spin overs, and takes more depth for pace.
- #384 The keeper stays in play and chases a ball that gets past him before gathering and returning it.
- #385 Recent off-the-bat vectors, including dots, feed the wagon wheel and move one teammate toward the favored sector.
- #386 A low bat-pad or short chance in the inner ring can trigger a live scoop catch.
- #387 First chase assignment weighs approach angle and wicket return lane, favoring a fielder who can cut across the ball.
- #388 Late in longer innings, chasing speed drops and fielders jog in situations where they would sprint early.

## batch-106 (throws, live run-outs, boundary fielding)

- #359 The throw can go to the bowler when that end has the shorter window to beat the incoming runner.
- #360 The bowler moves back behind his wicket after following through, ready to take a fielder's return.
- #361 Every dead ball schedules a walk back to the run-up mark, including wickets and interactive bowling.
- #362 The keeper receives the ball and reaches the striker-end wicket before the crease decision.
- #363 The bowler receives and breaks his own end instead of reusing the keeper-end animation.
- #364 A flat throw must cross the actual wicket to score a direct hit. Only completed runs count on the dismissal.
- #365 Direct hits and close crease calls get a short camera beat and an out or not-out signal. Reduce Motion skips the camera beat.
- #366 The bowler or an available nearby fielder backs up the line behind the keeper's wicket.
- #367 A teammate in the mid-on or mid-off area can cover the return behind the bowler's wicket.
- #368 A throw that gets through the backup rolls live for another chase, and an additional completed run can count.
- #369 A deep throw can pass through a halfway teammate, who gathers and releases the second throw.
- #370 A fielder inside the roof edge can slide and flick a low ball back before it goes for a boundary.
- #371 A catch at the edge uses foot contact before and after the catch; out-of-bounds control gives six.
- #372 A descending high ball assigns a fielder to the predicted catch point, so they can set their feet before it arrives.
- #373 A catch within diving reach but outside standing reach plays a full-body dive and gathers to the hand.

## batch-105 (ball flight, ground fielding, keeper return)

- #344 The bat keeps moving through contact and follows through from the same playhead.
- #345 A miss carries through to a keeper take and visible return, with a ground gather for a ball that dies short.
- #346 Swing builds toward the end of the delivery so the lateral bend is visible.
- #347 The seam rotates on separate axes and at different speeds for pace and spin.
- #348 Mat, concrete, and grass change bounce and pace, with separate tuned settings for each ball type.
- #349 A mistimed loft climbs steeper and travels less horizontally, giving fielders an aerial chance.
- #350 A clean middled hit adds a brief camera nudge, disabled by reduce motion.
- #351 A chaser selects a reachable future point on the flight, not the ball's present position.
- #352 A rolling-ball forecast uses the same surface deceleration as gameplay.
- #353 Chasers walk, jog, or sprint by distance with matched clip speeds.
- #354 The ball stays in play until a visible reach and gather puts it in the fielder's hand.
- #355 A moving fielder can use a low, side-on attacking pickup.
- #356 A hard ground ball near the rope can trigger a knee-down long barrier.
- #357 A hard pickup can bobble, delaying the release and allowing an extra run.
- #358 A flat return crosses the striker's wicket and reaches the keeper's hand before scoring.

## batch-104 (last two shots, blade contact, edges)

- #329 Slog sweep uses a loaded rear knee and a high, full-body follow-through.
- #330 Slog sweep routes lofted spin toward deep midwicket, with a high risk on mistimed contact.
- #331 Ramp stays low, holds the head steady, and opens the blade into a short lift.
- #332 Ramp uses a full pace delivery on or just outside the stumps and a very fine lofted aim.
- #333 Added a numbered shot wheel with all 20 live shot sectors and triggers in `docs/shot-wheel.md`.
- #334 Automated selection matrix exercises all 20 reference shots.
- #335 Release now requires the incoming ball to touch the actual visible blade. A bounded reach adjustment moves the hitter, not the ball.
- #336 A middled hit uses a heavier layered crack at contact quality 0.90 or higher.
- #337 Edges play a separate short, high tick.
- #338 Contact with a shin pad uses the pad geometry and a separately synthesized low thump.
- #339 Outside edges now preserve the incoming pace toward slips/third instead of using one shared edge trajectory.
- #340 An inside edge can reach the pad, deflect to leg, or actually cross the wicket low for played-on.
- #341 Hook and ramp top edges rise steeply behind the batter and can fall into the keeper's reach.
- #342 Bottom edges go down hard with little forward speed so they can die beside the wicket.
- #343 Punches have a distinct pace ceiling, straight drives stay quick, and lofted drives trade horizontal pace for elevation.

## batch-103 (hook, deflections, sweeps, and straight loft)

- #314 Pull selection reads short waist/chest bounce and keeps the ball between midwicket and square leg.
- #315 Hook tucks the head away from the line and pivots into a high, two-handed swing.
- #316 Hook selection reads shoulder height and fine-leg aim; fast bowling raises the edge chance.
- #317 Leg glance turns the blade by the pads and yields the wrists with little follow-through.
- #318 Leg glance needs a low ball on the pads and deflects it softly toward fine leg.
- #319 Wristy flick keeps the head steady, then rolls the blade abruptly through midwicket.
- #320 Flick requires a full or good-length ball on middle/leg with a midwicket aim.
- #321 Sweep drops the rear knee and moves the blade in a low, flat arc.
- #322 Square-leg sweep requires a full spinner near the stumps and a square aim.
- #323 Reverse sweep changes the order of the hands on the grip and swings the other way from the knee-down pose.
- #324 Reverse sweep attacks behind point; a nearby point fielder lowers the aim threshold for that gap.
- #325 Paddle leans lower, shortens the swing, and opens the blade beyond the bent knee.
- #326 Paddle uses a full spinner on the pads and steers it very fine, with pace and non-boundary running capped.
- #327 Lofted straight drive follows the ball with a high leading elbow and an overhead extension.
- #328 The straight loft needs loft input and a full ball near the stumps; a clean strike can clear the roof for six.

## batch-102 (drives, cuts, and pull)

- #299 Cover drive: deeper front knee, longer stride, two-hand grip and an inside-out finish.
- #300 Full deliveries outside off select the cover drive through the cover/extra-cover sector.
- #301 Off drive: a straighter hitting arm and shorter, more upright follow-through than cover.
- #302 A full off-stump line has its own mid-off route between straight and cover.
- #303 On drive: closes the front shoulder, then carries both hands through the leg-side line.
- #304 Full middle/leg balls driven on the leg side stay in the mid-on channel.
- #305 Square drive: reaches across with the hips and throws both hands at the width.
- #306 A full wide ball takes the square-drive lane toward point instead of folding into cover.
- #307 Back-foot punch: loads the rear foot, hits with a short snap, and checks its follow-through early.
- #308 A rising delivery outside off with aim in front of square selects the punch toward cover-point.
- #309 Square cut: back-and-across position, nearly horizontal bat, and wrists rolling the face down.
- #310 Short wide balls aimed square go behind point in a tighter square-cut sector.
- #311 Late cut: deeper contact posture, shorter open-face steering action, and softer hands.
- #312 The late cut requires width and a fine off-side aim, and rejects head-high bouncers.
- #313 Pull: rotates from the hips and sweeps the bat horizontally toward square leg, then rolls over it.

Supporting fixes: externally clocked swings no longer get stuck in a paused crossfade; older timing-label fades cannot hide newer feedback.

## batch-101 (shot controls and three batting foundations)

- #284 Verified the grounded stance, taps, load step, and diagonal backlift mirror on the striker, including after a strike swap. The crease mark follows the mirrored blade.
- #285 Wet matches play a dedicated glove-on-shirt wipe before the bowler begins the run-up. All three taps still play on time.
- #286 Practice shows a stance cue in its existing tutorial bubble until delivery, then switches back to timing and aim guidance.
- #287 Live aim reads the delivery's line, length, height and spin, replacing the generic pre-contact selector.
- #288 A full-circle shot map gives the reference shots their own landing sectors with off and leg mirrored for left-handers.
- #289 Early contact opens the shot toward the front of square and late contact takes it finer, inside its own sector. Timing also affects lift.
- #290 The HUD timing strip and spoken shot call use the same executed name. No commentary captions or added pitch text.
- #291 Mistimed hooks and ramps carry more edge risk, especially against pace. Defensive shots and glances are safer; sweeps are penalized for poor fit against pace.
- #292 One chosen clip drives the swing, impact and follow-through. Changing aim after swing start no longer substitutes a different animation at contact.
- #293 Forward defence uses a braced, upright bat and soft hands. Clean contact drops the ball down at low speed.
- #294 A neutral unlofted tap on good length keeps the forward block straight and close.
- #295 Back-foot defence shifts back and across with higher hands, guiding the rising ball down instead of driving it.
- #296 A rising good-length or short ball can select the back-foot block, directed behind square off side.
- #297 Straight drive gets a forward plant, compact impact and a full above-shoulder follow-through.
- #298 A full ball on the stumps can be driven along the bowler's line, with small on/off deviations.

The complete reference shot map is selectable; individual execution refinements and exact bat-face contact continue in later batches.

## batch-100 (gameplay pass: striker setup)

- #269 Actual rig bat comes down to the crease beside the rear foot. It no longer waits in the raised pose.
- #270 Hips and shoulders set side-on while the head turns down the pitch.
- #271 Three synchronized bat lifts and ground taps on each batting delivery, indexed to run-up progress. Replaces the random two-beat clip and hidden old pivot tap (#114). This is a substantive rework, not another ambient fidget.
- #272 The striker makes a compact back-and-across trigger step as the bowler gathers.
- #273 The bat lifts diagonally toward slip for release, following the bat-down setup.
- #274 A physical crease mark appears where the striker takes guard on the first delivery of an innings and after a wicket. Distinct from #235's bat raise and umpire gesture.
- #275 Rear heel rocks up and settles while the bat stays grounded. Verified against the rig and paired close-up frames.
- #276 Pace pushes the striker deeper and spin draws them forward (0.30 units apart), with the keeper set at a different distance for each.
- #277 A striker who has stepped out walks back to their mark between balls.
- #278 After a wicket, the next run-up waits for the incoming batter to walk in, scratch their guard, and acknowledge the umpire.
- #279 The batter holds their sightline down the pitch through the last part of the gather and release.
- #280 After selected missed balls, the striker rehearses a shot matching the line and length rather than playing a random drive.
- #281 Separate glove and cap checks play on different dead balls.
- #282 The non-striker holds their actual bat inside the crease, grounded during the run-up.
- #283 The non-striker leaves the crease at the bowler's gather rather than at the beginning of the run-up.
- Supporting fixes (not counted): prevent setup tweens carrying a new striker away after a strike swap, prevent an interrupted one-shot from overriding a newer clip, and widen the camera's pre-delivery sightline.

## batch-79 (players/crowd cluster, ui-pass-45)

- #127 neighbouring-roof crowd stands on a six or wicket - the roof kids now watch quietly and jump up cheering when the moment lands (they used to dance nonstop)
- #128 crowd settles back down - about 3.5s after the moment everyone on the roofs goes back to watching
- #130 bowler run-up chalk mark - chalk dash with end ticks where the bowler marks his run
- #132 trudge-off variety - three exits for the dismissed batter: the standard drag left, a slower head-down trudge, or off to the right past the incoming batter
- #134 second stripe style per kit - kites and monsoon get stripe-colored cuff bands at the sleeve ends; sun and six keep plain raglans
- #136 hair styles balanced per squad - non-cap hair now cycles per kid made instead of by global index, so every squad shows mop, braid, band and wavy (the old stride repeated mop on the fielding side)

## batch-78 (players cluster, ui-pass-44)

- #117 bowler follow-through polish - after release the arm carries across to the opposite hip, the off arm tucks, and the head stays on the ball; each of the five delivery clips gets its own settle (bouncer keeps the glare, yorker stays low)
- #123 cap color variety within a kit - a third of capped kids wear the kit badge color (mesh cache keyed on the cap variant)
- #124 wrist bands - sweat bands on both wrists for half the kids, tinted the kit stripe color
- #125 bat grip color variety - black, maroon, navy or green grip per kid (was the same wood as the blade)
- #129 keeper pads distinct from batter pads - the keeper pads up too, slate blue vs the batter's white
- #131 walk-in variety - the new batter arrives three ways: brisk jog, easy jog with a bat twirl, or a slow swagger with a bat salute
- bugfix (not counted): #99 neon billboard slabs read dark at dusk/night - the dark frame sat on the roof side of the glow slab and hid it; frame moved behind the slab, signs glow again

## batch-77 (players cluster, ui-pass-43)

- #116 fielder throw-in to the keeper after ball death - nearest fielder under 6m turns and tosses the ball back, ball arcs to the keeper's gloves
- #118 fielder sliding stop near the boundary - a chase that dies by the rope finishes in a slide instead of a plain idle
- #119 stumps flash white on a hit - emission pulse 2.5 to 0 over 0.4s as they scatter
- #120 victory pile - on a match win the kids converge mid-pitch and celebrate together
- #121 high-five - batters meet mid-pitch for a high-five on a 50/100 milestone
- note: #114 crease tap drives an invisible bat_pivot under the teen models (pre-existing dead code); the item stands from batch-76, flagged for the record

## batch-76 (players cluster, ui-pass-42)

- #112 two more batting stances (open, crouch) - idle_alias picks per kid so batters no longer mirror each other
- #113 bat twirl flourish between deliveries (35% of balls, one-shot then back to stance)
- #114 crease tap between deliveries (25% of balls)
- #115 keeper appeal - arms shoot up on half of wickets before the celebration joins in
- #126 subtle height variety - kid models scale 0.94-1.06 by index
- #135 skin tones round-robin across all six tones (old stride used only three); kids offset so they do not mirror teens
- #122 verified pre-existing (head_look.gd already tracks the ball) - not counted

## batch-15 (in progress)

- batch-57: self-healing stale-build check - index.html now carries its build stamp and compares it against the live sw.js on load and on pageshow (covers frozen iOS tabs and evicted workers resurrecting an old page, Z phone report: menu showed batch-52 hours after batch-56 was verified live); one guarded reload brings the phone to the current build, no manual clearing
- batch-56: dusk blue shimmer fix - cool blue-white window emission is now warm across every facade kind (it was the brightest blue speckle on brick at dusk and shimmered when the camera moved, Z: 'moves when the camera moves'), concrete ribbon bands calmed from saturated blue-grey to slate, neon signs pushed from 5cm to 23cm proud of facades (z-fight range at skyline distance)
- batch-55: blue patches on brick towers (Z circled) - hero towers and the billboard base shared footprints with marching row buildings and the edge rows ran into the side rows, interpenetrating towers z-fought on the phone depth buffer. Row buildings now skip hero x-intervals, edge rows stop before the side rows begin, camera near/far tightened (0.05/4000 to 0.3/600). Plus a small build tag (b55) pinned to the bottom-left of every screen so screenshots self-identify (Z request)
- batch-54: glass tower texture de-shimmer - 2m panes (was 1m), 2px soft mullions, softened spandrel bands, diagonal sun glint removed, gentler per-pane variance. The high-frequency glass detail was minifying into dancing blue shimmer on the phone GPU (Z phone report on batch-52). Concrete ribbon cells also 2px
- batch-53: service worker now network-first with cache fallback - cache-first was serving the PREVIOUS build on the first load after each publish (stale-by-one-load), which is why phone verdicts lagged a reopen behind
- batch-52: nuclear facade flicker fix - all skyline facade materials unshaded (flat albedo + window emission, no lighting math for the phone GPU to flip), sun-facing sides get a baked warm albedo boost instead of the old darker anti-blow-out copy
- batch-51: D145 sunset clouds thinner and warmer (cover 0.6 to 0.42, cirrus 0.7 to 0.5, peach base instead of pink-purple)
- batch-50: side-face facade flicker round 3 - sky radiance map 32px to 256px (ambient/reflection source for the shaded sides), glass specular tamed (0.8 to 0.2, roughness 0.12 to 0.45), cornice lifted 4cm clear of roof faces (mobile z-fight)
- batch-49: facades no longer receive sun shadows either (disable_receive_shadows on every skyline material) - second round of the phone shadow-stripe fix
- batch-48: face details - bigger eyes and pupils, thicker brows clear of the cap brim, visible open smile with teeth (were embedded in the cheek geometry); new --face-test dev camera flag
- batch-47: CHOOSE YOUR TEAM picker on the title screen (four team chips with a check on the current one, replaces tap-to-cycle), result screen stats font/box fit so the career line stays inside the panel
- ui: more hair volume (back and crown) and a trim stripe down the trouser legs (C86, C87)
- fix: skyline buildings no longer cast sun shadows and shadow range cut to 50 (wedge/stripe artifacts on facades with the low sun, Z phone report)
- ui: sunset sky gradient from Z reference photo (teal top, orange band, purple below, yellow-white sun), fog warmth toned down, far skyline lower so more sky shows
- ui: deep orange sunset, bigger orange sun disc and warmer sky, haze and fog (Z: Bangladesh sunset)
- ui: sun in view. Low gap carved in the far skyline (heights only, rng unchanged) and the sunset sun lowered to 11 degrees so the disc shows between the towers (D141)
- ui: softer shadows, shadow opacity 0.82 to 0.7 (D143)
- ui: billboard signs get a dark frame and text bars (E)
- ui: skyline rows 18% lower, more sky like the mockup (A)
- ui: worn patches on the pitch at both creases and good length (B46), slightly denser warm haze (D141)
- fix: the bat vanished after a strike swap (odd runs). The new striker never got his bat and pads switched on. Added --swap-test flag
- ui: balconies with AC units and laundry lines on mid-rise buildings (hash placed, layout unchanged)
- qa: gdUnit4 tests (test/), Playwright+pixelmatch QA scripts (tools/qa), godot-ci workflow, export excludes; AGENTS.md documents all four tools
- docs: AGENTS.md section on using Forma/Sculta for 3D props
- ui: removed floating crowd reaction text (WOW/HUGE/OUT) over the field
- ui: bigger foreground flower pots with fuller foliage
- ui: fix opened MENU position (was overlapping the avatars), SHOT TIMING label spacing, softer sun shadows
- ui: BLOCK, LEAVE, BALL, EMOTE, REVIEW tucked behind one MENU button (Z: clean the screen)
- ui: SHOT TIMING label under the timing bar
- ui: contrast raglan sleeves (kit stripe colour) and chunkier sneakers on players
- ui: parapet cap stone, rooftop water tanks on mid-rise roofs
- ui: lower skyline (0.72x) and warm teal/ochre glass facades instead of blue-purple
- ui: UI pass task list (docs/design/ui-pass-200.md); billboard slabs only lit at sunset/dusk/night
- docs: art/mockups/ holds Z mockups as the visual target (ignored by the build)
- animation pass: bowler runs up and bowls overhand with its own action per delivery (fast, spin, yorker, bouncer, slower); every batting shot has its own clip (23 shots, none shared); ball carried to the bat plane at contact and pulled onto the bat blade in replays; bat now hangs blade-down in the grip. Test flags --bowler-test, --pose.
- docs: AGENTS.md with the standing development rules (GitHub repo, branches, PRs onto dev, original repo and live build untouched)
- removed the floating delivery text (type, km/h, length) on every ball; stale bowling camera/controls are cleared before batting starts (could leave bowl view stuck on a new match); replay side camera moved inside the field so walls and trees do not block it
- Full 360-degree shot direction and v1 shot variety: 17 batter poses (straight/cover/on drive, hook, glance, sweep, reverse sweep, scoop, helicopter, upper cut...), shots picked by name, plus behind-the-wicket shots (late cut, fine glance, ramp, dab), bat swish trail. Stick/swipe angle no longer clamped to the front 4 buckets.
- bowling view: the opponent score ticker no longer floats mid-screen, it shows in the top scoreboard (MON 2/0, over count, target/need); the batting-lineup strip refreshes while bowling
- replay: automatic broadcast-style slow-mo replay (side angle, then high or stumps cam) after a six, four or wicket in match mode; tap to skip; not in fast sim or auto-play (ported from the live rooftopxi replay.gd; --replay-test to force it headless)
- batter walk-off: an out batter trudges off the field and the next batter walks in to the crease (match mode; fast sim unchanged); --wicket-test debug flag
- 6-a-side squads: both teams are 6 (fielding side = bowler + keeper + 4 fielders, batting side = 6-batter lineup shown in the HUD strip, striker highlighted, out batters dimmed). Extra level-based fielders removed, default wickets 5, field presets cut to 4 fielders
- fielding: catches picked from the ball path - high = jump, low = slide, else the dive (upgrade #31)
- settings: MUSIC and SFX volume buttons, 100/75/50/25, saved (upgrade #119)
- visuals: gold sparks at bat contact (upgrade #67)
- visuals: monsoon bounce splashes on the pitch (upgrade #73)
- fix: removed a duplicate ambient player from batch-13 - meta.gd already owns the ambient loop
- verified already built: #113 (ambient loop in meta), #74 (day/night/sunset lighting presets)

## batch-14 (in progress)

- web: service worker caches the game - fast repeat loads, offline play (upgrade #158)
- perf: shadows tuned per quality - off on LOW, shorter range on MEDIUM (upgrade #154)
- feel: the win shower rains confetti in the team kit colour (upgrade #70)
- verified already built: #153 (particle budgets per quality), #155 (auto quality on fps dips)

## batch-13 (in progress)

- audio: ambient city bed under the match - traffic, horns, wind (upgrade #113)
- visuals: sixes launch fireworks - rockets rise and burst into confetti (upgrade #66)
- visuals: the parapet glows gold on fours and sixes (upgrade #71)
- visuals: bowled wickets kick up dust with the bails (upgrade #68)
- verified already built: #4 (stumps and bails break apart, bails fly one by one)

## batch-12 (in progress)

- feel: the ball shows a seam that spins and tilts with the turn - read the spinner out of the hand (upgrade #56)
- audio/feel: neighbor kids now shout on FOURS as well as sixes and wickets (upgrade #117)
- verified already built: #173 (kites and pigeons), #110 (bat sound variants via timing), #19 (fixed-seed determinism)

## batch-11 (in progress)

- street rules: low aerials rebound OFF THE WALL for +2; over the top stays a six (upgrades #5, #59)
- settings: WALLS on/off toggle for the street rebound rule
- visuals: the ball scuffs and darkens as the innings goes on (upgrade #57)
- feel: neon bat trail sweeps through every swing (upgrade #45)
- fix: pause menu re-stacked - buttons no longer overlap, settings in two columns

## batch-10 (in progress)

- match: weather per match - DEW skids the ball on, WIND helps swing, DRY turns (upgrade #15)
- match: pitch wear - the second innings turns more and kicks off the bounce (upgrade #16)
- batting: hold the bat button to charge a POWER SHOT - more distance, harsher timing (upgrade #52)
- fielding: missed run-out throws can be BACKED UP or cost OVERTHROW! +1 (upgrade #33)

## batch-09 (in progress)

- bowling: knuckle ball, doosra and carrom ball join the attack (upgrade #49)
- ui: PITCH MAP on the result screen - every ball's bounce spot on a little strip (upgrade #50)
- fielding: role names (SLIP, POINT, COVER, MID-ON, DEEP SQ, FINE LEG) on the field map (upgrade #23)
- settings: ASSIST toggle - a kinder read of your timing so any skill level can enjoy it (upgrade #60)
- verified already built: #25 (drag fielders on the top-down field map)

## batch-08 (in progress)

- ui: shot wheel overlay under the finger while swiping - five aim wedges, active wedge lit, gold loft ring (upgrade #129)
- bowling: teal landing marker on the pitch, slides with the direction slider, pulses with power (upgrade #48)
- fielding: catch reach extended, but stretched catches stick less often - chance model now includes a reach factor (upgrade #30)
- verified already built: #41 (360 swipe shots), #22 (fielders predict landing and run early)

## batch-07 (in progress)

- fielding: run-out throws scale with distance - the deep arm is less deadly (upgrade #27)
- fielding: keeper stands up to spin, back to pace (upgrade #29)
- fielding: "MINE!" calls over a fielder going for a catch (upgrade #32)
- ui: SENS setting (LOW/NORMAL/HIGH) next to LEFTY (upgrade #137)
- skip: #120 iPhone silent-switch mute - Safari exposes no silent-switch state to web pages
- verified already built: #14, #18, #20, #122, #123, #125, #128, #135, #136

## batch-06 (in progress)

- workflow: tools/physics_test.gd - standalone ball-physics harness with 9 regression checks (upgrades #194, #195)
- workflow: tools/gltfpack.sh - one-command meshoptimizer pass on models before import (upgrade #190)
- workflow: docs/bug-triage.md template (upgrade #184)
- fix: size_check.sh no longer needs bc (prints real numbers)
- verified already built: bat crack varies with timing (#58, meta.play_bat picks crack/thwack/thud by quality)

## batch-05 (in progress)

- audio: text commentary line after every ball (upgrade #115; voice is #116, later)
- ui: wagon wheel shot map on the result screen (upgrade #131)
- workflow: playtest checklist, per-screen and per-build (upgrades #140, #183)
- workflow: tools/size_check.sh fails builds over the size budget (upgrade #191)

## batch-04 (in progress)

- feel: dynamic difficulty inside the chosen level (upgrade #38)
- feel: wide camera cut on lofted shots (upgrade #55)
- ui: team 50 and 100 milestone banners (upgrade #133)
- access: BALL: HI-VIZ color-blind-safe ball toggle (upgrade #139)
- perf: all sounds converted WAV to OGG, pack slimmer (upgrade #149)
- verified already built: super over (#10), free hit (#11), difficulty levels (#17), field presets (#24), screen shake (#138)

## batch-03 (in progress)

- rules: six over the parapet is six AND out (house rule, toggle on the HUD) (upgrade #7)
- rules: LBW when a stump-bound ball is left into the pads; prediction line deferred to the #48 batch (upgrade #8)
- rules: umpire-signal banners for wides and no-balls (upgrade #12)
- rules: powerplay - first third of a match brings the field in, with a HUD chip (upgrade #13)
- feel: BLOCK and LEAVE buttons (upgrade #53)

## batch-02 (in progress)

- feel: timing feedback flash, gold/teal/rust on contact (upgrade #42)
- feel: hit-stop freeze on perfect and good contact (upgrade #43)
- feel: slow-motion beat on sixes (upgrade #44)
- ui: run callouts colored by value, no empty banner on dots (upgrade #132)
- ui: rotating tips on the title and web loading screens, build tag now per-batch (upgrade #134)

Numbered builds, newest first. On this repo builds are tagged `batch-N`
(the upstream repo ironzee/street-cricket used `integration-N`, latest
integration-30 at the fork point).

## batch-01 (in progress)

- docs: build-size baseline report (upgrade #141)
- docs: design-doc template and index (upgrade #181)
- docs: QA gate checklist (upgrade #182)
- docs: this changelog and batch tag policy (upgrade #185)
- docs: license log for every repo and asset (upgrade #197)

## Fork point

- Duplicated from ironzee/street-cricket @ main (integration-30 era), 2026-12-09.
  The live game keeps shipping from the original repo; all 200 upgrades land here.

## batch-16 (PR #16)
- #35 CPU batting adapts aggression to required run rate in chases (loft/err scale with runs-per-ball needed)
- #36 CPU bowling re-plans after conceding a boundary and avoids repeating the same variation
- #28 relay throws from the deep keep deep run-out chances alive (callout)
- #130 result screen shows Player of the Match from runs/wickets impact

## batch-17 (PR #17)
- #40 overnight bot playtests: tools/bot_playtest.sh plays N seeded headless matches and aggregates win rate, average and best innings
- #39 debug overlay (F3): FPS/state/score readout plus fielder-to-target lines for tuning
- #92 head look-at: fielders' heads track the ball after the animation pose
- #54 step-out footwork: LOFT against spin advances the batter and widens the timing window (callout)
- #72 drifting smoke/steam particles from rooftop vents

## batch-18 (PR #18) - verification sweep
- #11 free hit after a no-ball: VERIFIED - free_hit flag set on no-balls, wicket guard allows only run-outs, flow.set_free_hit drives the indicator
- #17 difficulty levels: VERIFIED - DIFFS/WINDOW_MULT/CATCH_MULT/PACE_MULT change timing windows, fielding and ball speed; diff_i feeds roll_delivery and kmh
- #24 field presets: VERIFIED - FIELD_PRESETS ATTACK/BALANCED/DEFENSIVE/BOUNDARY with repositioning
- #58 bat crack by timing: VERIFIED - meta.play_bat(q) picks bat_crack/bat_thwack/bat_thud from shot quality, called at contact
- #138 haptic-style screen shake: VERIFIED - shake_t camera shake on wickets, boundaries and impacts (iOS Safari has no vibration API)
- #159 per-build size report with budget that fails the build: VERIFIED - tools/size_check.sh prints per-build sizes and exits 1 over budget
- #160 keep Jolt physics: SKIP - the game runs a custom deterministic physics library (scripts/physics.gd) for web size; Jolt is not in the build and adding it would grow the download, against the item's own no-added-size premise

## batch-19 (PR #19) - verification sweep 2
- #135 designed landscape rotate prompt: VERIFIED - _build_rotate_overlay shows a styled portrait prompt, wired to viewport size_changed
- #128 pause menu quality choice: VERIFIED - pause panel quality button cycles LOW/MED/HIGH via apply_quality
- #112 stump hit and bail clatter: VERIFIED - stumps impact sound with break_stumps visual on bowled
- #108 music as short OGG loops at 64 kbps or lower: VERIFIED - ambient loop is an 8s OGG at ~40 kbps; sfx are sub-second one-shots

## batch-20 (PR #20)
- #76 volumetric-style light shafts: cheap additive cards under the wall lamps, night only
- #20 match stats saved on device: VERIFIED + completed - stats persist via ConfigFile (matches, wins, streaks, best, runs); added balls-faced tracking and a career strike-rate line on the result screen
- #10 super over tiebreaker: VERIFIED - finish_super_over plays a deciding over with its own result screen
- #69 neon glow pulses at night: VERIFIED - _flicker pulses facade emission and flickers neon, gated off day/golden
- #136 large touch targets: VERIFIED - 84px stick, oversized round bat button and padded pill buttons (checked against the mockup HUD)

## batch-21 (PR #21)
- #3 surfaces: rubber pitch mat (tuned baseline), skiddy concrete, dead grass patch with a visible lawn by the east planters; bounce liveliness and grip differ per surface
- #111 ball bounce sound per surface: bounce pitch shifts mat/concrete/grass
- #14 run-outs decided by throw distance AND crease position: batters short of their ground are run out more, home-safe less
- #6 real edge detection: VERIFIED - physics.gd resolve_shot decides outside/inside edges by contact timing with edge_side, caught behind exists
- #2 continuous collision: VERIFIED - stump line, pads and bat are plane-crossing tests over per-frame travel with a 2.5m contact window, so fast balls cannot tunnel through
- #178 achievements and badges: VERIFIED - meta.unlock with ACH names, toast, whistle, persistence; 10+ achievement hooks

## batch-22 (PR #22)
- #168 target practice mode: glowing tank and neon rings appear in practice; landing a hit inside a ring scores TARGET SMASHED with confetti (6s cooldown)
- #75 screen-space reflections on glass towers as a mobile-safe setting: SSR enabled only on HIGH quality
- #18 tutorial match with prompts for timing, swipe direction and loft: VERIFIED - practice tutorial walks three steps with live progress

## batch-23 (PR #23)
- #93 neighbor kids cheering with looped animations: four kids on the house roof playing the celebrate loop, desynced
- #94 crowd kids use one shared build with random color variants: shared teen build, four shirt colors, mixed caps
- #118 spatial audio: the neighbor roof cheers from its own position on the left on boundaries (AudioStreamPlayer3D)

## batch-24 (PR #24)
- #79 live city traffic far below: white headlight and red taillight streams drift along the three lit avenues and wrap, per skyline side
- #63 neon sign materials with emissive maps: VERIFIED - glow_mat/glow_c emission materials, fog-disabled, with night bloom
- #65 chalk stumps and crease lines as decal textures: VERIFIED - chalk lines baked into the ground texture (crease lines and return creases)
- #109 confirm ACE-Step terms before shipping music: VERIFIED as a standing gate in LICENSES.md - no AI track ships until weights/output terms are confirmed
- #187 Blender MCP never bundled: VERIFIED - LICENSES.md records GPL tool-only use, game ships no Blender MCP code

## batch-25 (PR #25)
- #51 left-handed batters: LEFTY in pause now mirrors the batter's rig and the whole aim map, not just the controls
- #177 street glossary: shots, fielding positions, deliveries and rules explained, one tap from pause
- #126 neon button styling made once and reused: VERIFIED - shared mk_btn/mk_pill neon builders draw every button
- #145 texture atlas for the skyline: VERIFIED - facade windows live in one shared generated emission texture per facade kind, not per-window meshes
- #147 texture size caps: VERIFIED - menu art is 854x480, procedural facades and roof are generated small; nothing ships over 1K
- #157 multimesh for crowd and windows: VERIFIED by design - windows are baked into the facade texture (zero per-window draw calls) and the crowd is four nodes

## batch-26 (PR #26) - documented skips
- #95 bake with ozz-animation only if built-in blending is too slow: SKIP - the item's own condition; built-in blending shows no bottleneck
- #96 lip-sync talking heads: SKIP - the list itself rejects it as too heavy for a web build (LICENSES.md)
- #114 duck music during commentary: SKIP - no commentary track exists; #116 is deferred by the list itself
- #116 commentary voice: SKIP - the item says "added later with small compressed clips"; deferred, not canceled
- #127 glass-style blurred panels: SKIP - the mockups are cream/teal with brush strokes; glass would fight the shipped look
- #151 keep Effekseer effect files small: SKIP - no Effekseer in the build; Godot particles fill the role (LICENSES.md)
- #152 check Effekseer wasm cost before adopting: SKIP - resolved by not adopting; native particles cost zero added size (LICENSES.md)
- #193 Effekseer effect library: SKIP - no Effekseer assets to library-ize
- #175 room-code online play: SKIP - the item's own condition is a paid server; deferred until one is funded (Z's call)
- #198 reject engine swaps: SKIP (as instructed) - Unreal skills and The Forge stay off (LICENSES.md)
- #199 revisit Terrain3D/Voxel only for a large open ground: SKIP - rooftop-only game, the condition never triggers (LICENSES.md)
- #200 revisit ozz/FastNoise2 only after a measured bottleneck: SKIP - no measured bottleneck (LICENSES.md)

## batch-27 (PR #27)
- #122 scoreboard: chase pill now shows the required rate per over, not just runs and balls
- #172 rooftop props: completed - clotheslines, water tank and kites already in; added the satellite dish on the parapet corner
- #123 analog stick plus round bat button as drawn in the mockup: VERIFIED - stick bottom-left, big round bat button bottom-right
- #176 photo-real AI imagery for menu art: VERIFIED - lobby and setup screens use the generated menu_bg art
- #121 HUD rebuilt to the mockups with team kit colors: VERIFIED - the whole mockup skin renders the HUD, team pill recolors per kit

## batch-28 (PR #28)
- #164 team stories: one-line intros for all four teams, cycled from a TEAM pill on the title screen; the choice persists and the badge pops
- #77 color grading per team kit: a subtle full-screen tint follows the selected kit (time-of-day grading stays on the environment)
- #125 players strip with AARAV, KABIR, REHAN: VERIFIED - the strip sits top-left per the mockup, with kit-colored portraits

## batch-29 (PR #29)
- #192 music prompt library for ACE-Step: docs/music-prompts.md - one shared style anchor, per-item prompts, lengths, loops, export spec (behind the #109 terms gate)
- #61 procedural rooftop textures, tileable and small: VERIFIED - the roof texture is generated in code (concrete blotches, slab seams, cracks), no Material Maker needed
- #62 glass-tower facades as one tiny tileable texture: VERIFIED - facade windows live in one generated emission texture per kind
- #85 four team kits as shared swaps, not four models: VERIFIED - kits are palette swaps on one shared character shader
- #156 occlusion culling on the skyline: SKIP - open rooftop sightlines; engine frustum culling already drops off-camera towers, and occluders would add setup cost for no measurable win

## batch-30 (PR #30)
- #171 bat and ball variety: the BALL pill now cycles leather, tennis and tape - tennis floats and bounces higher, tape zips and skids low, each with its own color
- #98 gear variants: batter now wears pads on both shins (caps and keeper gloves were already in)
- #64 parapet, tar paper and wet reflections: VERIFIED - parapet and tar-paper roof texture in place, wet shine sheet appears in the rain
- #91 foot IK on uneven roofs: SKIP - the roof is flat; there are no uneven surfaces for IK to solve
- #143 mesh simplification for far buildings: SKIP - the skyline is already built from low-poly boxes; nothing to simplify

## batch-31 (PR #31)
- #97 kit numbers: every kid wears a jersey number on the back (Label3D on the spine bone)
- #100 emotes: EMOTE button cycles celebrate, six pose and dejected on the batter, then settles back
- #90 blend trees for idle/walk/run/dive transitions: VERIFIED - Chars.play crossfades every clip change (0.12s blend); no AnimationTree needed at this clip count
- #87 face and hair upgrade: VERIFIED - procedural faces with hair variants (mop, braid, band, wavy, cap) per kid
- #146 Basis/VRAM texture compression: SKIP - only two small jpgs ship; all other textures are generated at runtime, so VRAM compression has nothing to compress

## batch-32 (PR #32) - documented skips
- #148 strip unused engine modules with a custom web export template: SKIP - needs an engine-source rebuild pipeline; the pck is 1.9MB of a 40MB total, the engine runtime is the bulk, and this stays on the table if Z wants the template build infra
- #150 lazy-load less common teams, grounds and music: SKIP - teams, ground and music are procedural or tiny; nothing heavy exists to defer
- #186 Blender sessions driven by MCP: SKIP - characters are procedural in code; no Blender asset sessions needed for this codebase
- #188 Material Maker project files in the repo: SKIP - no Material Maker assets are used; textures are generated in code (nothing to store)
- #189 Material Maker export presets: SKIP - same reason as #188

## batch-33 (PR #33) - navigation decisions + captain AI
- #34 captain AI: VERIFIED with note - the field re-sets from the user's hitting zones (extras adapt_field) and the bowling re-plans after boundaries (#36); the format has one bowler, so bowler rotation does not apply
- #21 fielders path around obstacles with the nav mesh: SKIP - the roof is open with fixed fielding spots; fielders run to intercept points, and a Recast bake would add build weight without changing play
- #26 fielders avoid bumping with crowd avoidance: SKIP - fielding spots are pre-spaced and a single chaser goes for the ball; collisions do not occur in play
- #37 live nav obstacles: SKIP - nothing moves on the roof during play except players and the ball
- #196 nav mesh bake step in the build: SKIP - no nav mesh after the #21 decision

## batch-34 (PR #34) - daily challenge
- #167 daily challenge: DAILY toggle on the title screen; when on, the match starts with that day's deterministic challenge (rotates MONSOON SIX-FEST, MIDNIGHT TAPE, DRY TURNER, WINDY LEATHER) forcing time of day, weather, ball kind and the 6=out rule, with a callout

## batch-35 (PR #35) - verification sweep: physics core, skyline, anims, teams, rooftop looks
- #1 ball physics tuned from real cricket data: VERIFIED - scripts/physics.gd header documents swing (late lateral drift), seam (kick at the bounce), spin, length-based bounce height and drag, all cricket-informed
- #80 AI-generated skyline backdrop: SUBSTITUTE - build_skyline() grows a procedural two-depth skyline with lit windows; zero texture weight and it matches the neon look better than a compressed photo
- #89 shared animation library retargeted across all kids: VERIFIED - every kid shares the teen.gd skeleton and the chars.gd clip set; retargeting is identity because there is one rig
- #124 animated team select with the four kits: VERIFIED - title TEAM button cycles all four teams with kit colors and story lines, lobby shows both kit panels with animated badges
- #162 day/night/sunset/monsoon rooftop versions: VERIFIED - TODS has day, golden, sunset, dusk and night lighting rigs and the rain/monsoon layer toggles on top

## batch-36 (PR #36) - documented skips: Blender pipeline, LODs, cloth maps, gltfpack
- #46 shot-specific bat animations via Blender MCP: SKIP - every character is procedural (teen.gd rig); there is no Blender pipeline and building one for six swings contradicts the procedural approach and the size budget. Batting motion is covered by the existing procedural swing set
- #47 bowling animations by type via Blender MCP: SKIP - same reasoning; pace/spin reads already differ through ball seam tilt, flight and the bowler's procedural action
- #82 automated Blender rig script: SKIP - no Blender assets exist to rig; the procedural rig is already shared by every kid (#89)
- #84 LOD versions of each character: SKIP - characters are low-poly procedural builds and at most a dozen render at once; LOD variants would add build weight for no measurable gain
- #86 cloth and fabric detail via normal maps: SKIP - the game is flat-shaded neon with no texture maps at all; normal maps would fight the look and add download weight
- #144 confirm Godot reads gltfpack output: SKIP - moot after the #142 decision (no glTF assets ship in the build; everything is generated in code)

## batch-37 (PR #37) - share card + seasonal dressing
- #180 share card: SHARE button on the result screen captures the scorecard as a PNG and downloads it in the browser (rooftop-xi-scorecard.png), with a SCORECARD SAVED callout
- #179 seasonal events: the rooftop dresses itself by calendar month - winter lights (Dec/Jan), holi colours (Mar), monsoon pennants (Jul/Aug), festive lanterns (Oct/Nov) - an emissive string along both side parapets, announced with a SEASON callout at innings start

## batch-38 (PR #38) - unlockables + character turntable
- #170 unlockable kits and bats: GOLD BAT (25 career sixes), NEON BAT (75 sixes), GHOST WHITES (10 wins), MIDNIGHT SILKS (25 matches) - unlocked from career stats with a toast, equipped from BAT/KIT buttons in settings, saved to the device
- #99 character select turntable: while the title screen is up, the batter slowly rotates under a warm spotlight

## batch-39 (PR #39) - music items disposition
- #101 menu music: SKIP for now - same #109 gate; the title screen keeps its ambient bed and sfx, and the prompt is ready in docs/music-prompts.md
- #102 night-mode soundtrack: SKIP for now - the #109 gate stands (ACE-Step weights/output terms unconfirmed), so no AI track can ship; the prompt is ready in docs/music-prompts.md the moment terms confirm. The ambient night city bed already plays at night
- #103 victory stingers per team: SKIP for now - same gate; wins already fire the confetti shower, cheer sfx and player-of-the-match
- #104 wicket and six stingers: SKIP for now - same gate; wickets and sixes already have distinct event sounds (stump hit, fireworks, crowd)
- #105 crowd chant loops: SKIP for now - same gate; neighbor kids already shout on fours, sixes and wickets (#117)
- #106 match intro theme under the toss: SKIP for now - same gate
- #107 results music: SKIP for now - same gate; the result screen already plays the win/loss moment with sfx and visuals

## batch-40 (PR #40) - review replay + replay depth of field
- #9 review button: REVIEW in the HUD replays the last delivery - every ball's flight is recorded, and a glowing guide ball retraces the full path with a gold marker trail, once per innings (REVIEW USED after)
- #78 depth of field on replays: a far-blur camera attribute applies during the replay only and is removed the moment it ends; normal play is untouched

## batch-41 (PR #41) - rooftop venues
- #161 more rooftops: the roof rotates through four venues per match - HOME ROOF, SCHOOL ROOF (basketball hoop and bench), WAREHOUSE (AC units and a pipe run), PENTHOUSE (planters and loungers) - announced with a VENUE callout at innings start

## batch-42 (PR #42) - neighborhood backdrops
- #163 neighborhood backdrops: three skylines built at startup and rotated per match - BROOKLYN (low brick and brownstone), MUMBAI (the original dense mixed skyline), DUBAI (tall glass towers) - each merges into its own batch group so only the active one draws; named in the VENUE callout

## batch-43 (PR #43) - bowling challenge
- #169 bowling challenge: BOWL: 3 STUMPS on the title screen drops you into the interactive bowling view - twelve balls, hit the stumps three times to win; the ticker tracks STUMPS x/3 and BALL x/12, and a win/lose callout ends it back at the title

## batch-44 (PR #44) - tournament mode
- #165 tournament mode: TOURNAMENT on the title screen seeds a four-team knockout - your team plus three others; you play the semi, the other semi is decided for you, and a win takes you to the FINAL. The bracket line lives under the title buttons, tournament matches use the bracket teams (a SIXAPPEAL kit joins KITS so all four teams have colors), and the bracket saves to the device so it survives a reload

## batch-45 (PR #45) - career mode
- #166 career mode: the kid grows across seasons - the settings panel now leads with SEASON n and a career level (ROOKIE, STREET REGULAR, GULLY STAR, ROOFTOP LEGEND at 100/500/2000 career runs), and the batters physically grow up to 12% taller as career runs pile up, re-applied with the kits every match

## batch-46 (PR #46) - local 2-player pass-and-play
- #174 local 2P: a "2P PASS & PLAY" button on the lobby starts a two-human match on one device - player 1 bats first, a PASS THE PHONE handoff screen shows player 1's score and the target, then player 2 bats the chase; the result screen names the winner (P1/P2/TIED). Same overs/wickets pickers as a normal match, same powerplay, extras and run-out rules; careers and stats stay untouched. Tested headless end-to-end with --2p

- Six-and-out house rule and the 6=OUT HUD toggle removed: a six is just a six (daily challenge modifier no longer sets it).
- Back and side buildings no longer twitch: the facade glow pulse and neon on/off flicker were removed (windows and neon hold steady; tower beacons still blink).

## batch-59 (ui-pass-25)
- Facade weathering: subtle rain-streak darkening under window sills on brick/concrete textures (A11-45 details). Deterministic per window column, fades down the cell; albedo only, emission untouched.
- D141 large sun disc investigated and deferred: the untilted batting view has no clear low-sky slot (HUD bar covers y 10-75, hero towers cover center to el ~25deg). Sun renders correctly (verified via --skycam) but every legal position lands behind HUD or towers. Revisit with the parked camera/skyline work.

## batch-60 (ui-pass-26)
- Fielders play the real "run" clip while chasing the ball instead of gliding with a legless bob (Z: "they need to actually run for the ball"). Run starts on chase, stops to idle on arrival, ball death and per-ball reset.
- Scoring now follows the ball's ACTUAL travel, not the contact-time prediction (Z: ball dies close but 3 runs; boundary-looking hit scores 1). Fielder stops and natural ball death both score clamp(int(rest_distance / 6), 0, 3) from the live position. decided_runs remains only as the trigger for the early batters-running animation; end_ball already reconciles positions and strike from the final value.

## batch-61 (ui-pass-27, first stacked batch: 6 items)
- B49 stumps: thicker (0.065 radius, wider spacing) and warm wood tone instead of pale cream
- B50 chalk: crease and boundary lines blended with the pitch grain instead of hard white, reads worn
- B46 ticked: pitch wear patches were already in (verified in render)
- A8 completed: satellite dishes added on some skyline roofs (hash-placed, deterministic) alongside existing tanks and antennas
- A10 ticked: lattice radio tower with blinking red beacon already in (verified in code + renders)
- D144: sunset haze tinted deeper orange toward the horizon (fog 1.0/0.70/0.40, density 0.0068)

## batch-62 (ui-pass-28: 3 verified ticks + 3 new props)
- A6 ticked: chunky window cells confirmed in make_facade_tex
- A7 ticked: window emission gated by time of day (day 0.0 -> night 1.8) in set_facade_glow
- D143 ticked: shadow_opacity 0.7 for softer lower-contrast shadows was already in
- B51-85 props: milk-crate stack by the bulkhead shed, a cat sitting on the right parapet, a kid's bike leaning on the shed. All fixed positions, no rng, skyline layout unchanged.

## batch-63 (ui-pass-29: verification sweep, doc-only, no republish)
- Verified already in from earlier batches and ticked: A9 hanging laundry (balcony laundry + roof lines), C87 four team kits (KITS table + apply_kit), C90 face eyes/brows (teen.gd), and in B51-85: crowd on neighbouring roof, pergola shade structure, string lights.
- No game code changed; no new build published (tag stays batch-62).

## batch-64 (ui-pass-30: 3 HUD ticks + golden/dusk tune + rooftop gardens)
- E176 ticked: score bar matches mockup (dark teal pill, team name, big score, overs)
- E177 ticked: LIVE pill top right (ping badge not included)
- E178 ticked: player list with avatars top left (crown-for-you not included)
- D146-175 partial: golden preset warmer haze (fog 1.0/0.80/0.52, d 0.0058), dusk horizon softened
- A11-45: rooftop garden planters on some skyline roofs (hash-placed, deterministic)

## batch-65 (ui-pass-31: facade variety sweep)
- A11-45 verified ticks: cornices (per-row stone caps), neon sign shapes (vertical + horizontal, dusk/night only), fire escapes on brick buildings - all already in from earlier batches
- A11-45 new: shop awnings over ground floors on some brick buildings (angled canvas strips, terracotta/teal)
- A11-45 new: street-level traffic glow strips at building bases on the far row, lit dusk/night via neon_nodes gating

## batch-66 (ui-pass-32: players)
- C86 partial: more hair volume across all teen-rig hair styles (cap/braid/band/wavy scaled up ~10%); per-character hair variety confirmed (4 styles + colors)
- C89: baggier trousers on the teen rig (thigh 0.078->0.088, shin 0.060->0.068), closer to the mockup kids
- C91-140 partial tick: fielder/keeper ready stances verified (keeper visibly crouched in ready stance at reset and between balls)
- C87-group verified: contrast raglan sleeves on kits (teen.gd), ticked with the kits entry

## batch-67 (ui-pass-33: characters)
- D142: warm fresnel rim light on all characters in the teen palette shader (rim_col 1.0/0.72/0.42, amount 0.30) so the kids read against the sunset
- C91: bat blade flatter and wider (0.115 x 0.038 x 0.55) like a real cricket bat
- C91-140 verified: keeper gloves exist (bone-attached), partial tick
- C91-140 verified: 6 skin tones in the SKINS palette, partial tick
- C86 verified: back/crown hair volume work confirmed in teen.gd, per-character styles confirmed

## batch-68 (ui-pass-34: HUD pages + lighting ticks)
- E181-200 real: pause screen now shows "NEED x OFF y" when chasing a target
- E181-200 ticked: pause menu and result screens verified styled (rounded panels, REMATCH/RESUME)
- D146-175 ticked: lamp glow halos on shed/pergola/bulkhead verified (night_nodes)
- D146-175 ticked: bloom at dusk/night verified (set_facade_glow glow_enabled)
- A11-45 ticked: haze layering by distance covered by env fog (fog_density per tod)

## batch-69 (ui-pass-35: light shafts + grading ticks)
- D146-175 real: soft additive light shafts over the skyline, gated to golden/sunset/dusk (3 slanted quads, alpha 0.09, deliberately subtle)
- D146-175 ticked: color grading already in (env adjustments: contrast 1.08, saturation 1.16)
- D146-175 ticked: per-tod ambient tint already in (amb color per preset)
- E181-200 ticked: custom font (Bungee) loaded and applied across HUD
- E181-200 ticked: match setup page (overs/wickets steppers) + toss flow verified in flow.gd

## batch-70 (ui-pass-36: lineup marker + player ticks)
- E178 real: the (YOU) marker on the lineup label survived squad_update (was overwritten after the first wicket)
- C91-140 ticked: batting pads (#98, bone-attached to shins, role-gated to the batter)
- C91-140 ticked: jersey numbers on backs (#97, name badges)
- C91-140 ticked: caps (cap hair kind) and celebrations (celebrate/dejected clips, varied offsets)

## 200-task UI pass wrap (2026-12-10, batch-70 final)
- 27/35 checklist lines fully ticked; 6 partial with named residuals; A11-45 edge darkening held; A4 blue bands + skyline/camera parked by Z; D141 sun disc deferred (geometry-blocked).
- E181-200 safe areas code-verified: env() inset probe (web/inject.js window.rxiInsets) applied to ui_root offsets, viewport-fit=cover on the served page, portrait shows a rotate prompt. Real-device inset behavior needs Z's phone check.
- Final live build: batch-70, md5-verified, on https://rooftopxi-200-eb1ad210.surge.sh

## batch-71 (ui-pass-37: skyline life, real-200 items 75, 76, 82, 83, 90, 94)
- #75: paper kites over the skyline with a gentle bob (3, hash-free fixed positions, animated in _flicker)
- #76: prayer-flag strings along some front parapets
- #82: rooftop tank size variety (hash-sized radii/heights)
- #83: yagi TV antennas on some roofs
- #90: neon signs get 2 more hues (purple, warm orange)
- #94: pigeons perched on some parapet caps

## batch-71 fix: kite duplication reverted
- skyfx.gd already had 4 animated kites (day/golden/sunset profiles); the batch-71 kite add was a duplicate and is reverted. Ledger #75 marked verified-existing, not counted. Real-200 count: 78 of 200.

## batch-72 (ui-pass-38: facade variety, real-200 items 77, 78, 79, 81, 84, 98)
- #77: sandy brick facade kind added to the mix (new texture kind + brooklyn/standard kind picks)
- #78: curtain variation on brick windows (cloth band on some upper window halves, emission dimmed behind curtains)
- #79: plant pots on some balconies
- #81: stairwell bulkheads with lit doorways (night-gated)
- #84: construction crane landmark over the far row with a blinking red beacon
- #98: cornice color variety (two profiles, hash-picked)

## batch-73 (ui-pass-39: silhouettes + street details, real-200 items 85, 86, 87, 88, 89, 91)
- #85: distant minaret silhouette (fixed landmark, far row)
- #86: temple dome silhouette (fixed landmark, far row)
- #87: helipad circle + H on some tall flat roofs
- #88: small graffiti pieces low on some mid-rise walls
- #89: corner shop annexes with lit sign strips (dusk/night)
- #91: zigzag stair variant on alternating fire escapes

## batch-74 (ui-pass-40: sky life + greenery, real-200 items 95, 96, 97, 99, 104, 106)
- #95: pigeon flock crossing the sky in a loose V (wraps, follows the birds visibility flag)
- #96: steam wisps rising from rooftop vents (slow loop, fades as it climbs)
- #97: glass facades pick up a warm tint at golden/sunset, cool at night
- #99: billboard style variety (badge disc, extra stacked bar, heavy top border)
- #104: street trees poking up between mid-row buildings
- #106: flowering krishnachura at the pitch corner
- corrections: #93 clothesline colors and #100 traffic streaks verified already in (6 garment colors; moving headlights/taillights), not counted

## batch-75 (ui-pass-41: (YOU) duplicate fix + QA evidence camera + ledger reconciliation)
- fix: lineup label showed "(YOU) (YOU)" after squad_update when the name already carried the marker (regression from b70); now idempotent
- QA: --cam=px,py,pz,rx,ry pins the camera for targeted evidence stills (flag-gated, no effect without the flag)
- docs: ledger deduplicated (73 lines -> 57 distinct baseline), hidden items flagged; total distinct shipped 80 of 200

## batch-80 (ui-pass-46: lighting and atmosphere pass)
- #133: player shadows soften toward evening and go faint at night (per-tod shadow blur and opacity)
- #137: skyline and standalone windows light up one after another at dusk/night instead of all at once
- #139: night windows burn brighter against the dark facades (emission 1.8 -> 2.3)
- #140: warm pools of light on the roof floor under the lamps at night
- #141: dust motes drift in the golden light shafts over the skyline
- #142: fireworks volley on a match win (win path had confetti only; sixes already had them)
- corrections: #138 moon and stars verified already in (moon_node + 70 star spheres shown at night), not counted

## batch-89 (ui-pass-55)

- #198 Frame-rate adaptive effect scaling - the one-shot quality drop is now bi-directional: sustained fps under 40 steps effects down a tier (toasts PERF: EFFECTS BALANCED), sustained recovery over 55 restores a tier (PERF: EFFECTS RESTORED), never above the player's configured cap and never while BATTERY saver is on
- #199 Branded loading splash - the web build's loading splash is now Rooftop XI art (skyline, shield and logo fading to navy) instead of the default engine image; iOS PWA startup image added for portrait and landscape; both cached by the service worker
- #200 tod palette audit - code-level audit across day/golden/sunset/dusk/night: sun elevation descends and halo strength follows the sun down consistently; the two apparent outliers check out as intentional (sunset cloud cover is the D145 thinning, dusk sun disc sizing stays per the D141 deferral). No change shipped; annotated in the ledger, not counted

## batch-97 (players cluster, ui-pass-78)

- #248 Shadow practice - beaten by a ball, the striker replays the shot he should have played (full drive clip) once the ball is dead - NOT COUNTED: reads like the ordinary batting stance behind the keeper at normal view (parent ruling); code stays as uncounted ambient
- #249 Keeper glove-clap - after a dot ball the keeper rises and claps his gloves twice in encouragement (new clap clip; kept exclusive with the #247 point so only one keeper gesture plays per ball)
- #250 Keeper lob to the bowler - when no fielder is near the dead ball, the keeper underarms it back to the bowler, who takes it at his mark (return direction is the reverse of #116's fielder throw-in to the keeper; release reads, ball flight and catch not verified in stills)
- #251 Umpire waves the four - the standing umpire sweeps his right arm horizontally across his body on a four (new signal_four clip; distinct from the #227 appeal finger, which is vertical) - NOT COUNTED: hard to spot at the far stumps at normal view (parent ruling); code stays as uncounted ambient
- #252 Square-leg umpire tracks the ball - the #246 umpire swivels to watch the ball off the bat, then turns back to the pitch once it is dead - NOT COUNTED: reads mostly as the existing lean at normal view (parent ruling); code stays as uncounted ambient
- #253 Broadcast push-in - the batting camera eases in and tightens while the bowler runs in, releasing back at the delivery (camera_rig update; reduced-motion keeps the static frame)
- #254 Field jog-out - on the first ball of an innings the fielders jog out from behind the bowler to their marks as the run-up begins (staggered tween + run clip, timed to land in the batting view after the intro; the #241 close-ring edge-in yields to it on ball 1; reduced-motion keeps the field set)
- #255 Wicket mob - on a wicket the bowler and the three nearest fielders run in and mob mid-pitch, then jog back to their marks (#120's pile is the match win only, #115 is appeal arms in place; reduced-motion keeps the in-place celebrate)

## batch-99 (bigger changes pass)

- #268 Rangoli at the house door - a colorful rangoli (gold center, multicolor petals, dotted outer ring) brightens the roof floor in front of the house door (the mural #256 is on the wall face; the floor has only the boundary markings; static presence, off the field)
- #267 Peepal overhang - a neighbor's peepal canopy overhangs the right parapet, its branches and big leaf clusters intruding into the top-right of the frame (palms #201 stand in planters, the krishnachura #106 is at the pitch corner; no overhanging canopy; gentle sway, reduced-motion holds)
- #266 Pitch roller - a heavy red pitch roller with its pull frame parked at the left edge of the roof, ready to roll the deck (no groundskeeping gear exists as props; static presence, off the field)
- #265 Team flag over the crowd roof - a big gold team flag with a teal band flies from a pole on the crowd roof's pitch-side corner, waving in strips (#234 is small pennant triangles on the far skyline wires, #211 a hanging lantern; static presence plus a wave visible in stills; reduced-motion holds a slight ripple)
- #264 Kit bags by the chairs - the teams' coffin kit bags (one teal, one maroon) dumped by the pitchside chairs with bats sticking out, the player's gear pile every street match has (the #262 camera case is broadcast gear; no player's kit exists as props; static presence, off the field)
- #263 Chai thela - a wooden tea cart with a striped canopy, kettle, lined-up glasses and a vendor in a cream kurta (towel over shoulder, glass in hand) stands at the right boundary edge beside the #262 cameraman (shop awnings and lit sign strips #89 live on skyline facades; no food stall on the roof itself; static presence, off the field)

## batch-98 (bigger changes pass)

- #256 Practice-wall mural - the near house wall facing the pitch gets a big hand-painted mural: cream canvas, teal field, orange sun with rays and an XI mark (distinct from #88's 0.7m graffiti stamps on far mid-rise walls; static set dressing, off the field)
- #257 Sight screen - a bedsheet sight screen on a wood frame stands at the far end behind the bowler's arm, dragged to the other side at each over break (plain backdrop behind the far stumps; reduced-motion keeps it parked)
- #258 Visible wind gusts - in WIND weather a slow gust envelope swells every sway together (palms, laundry, pennants, bushes), so the WIND callout is seen and not just felt in swing physics (reduced-motion holds the calm base) - NOT COUNTED: the gust/lull pair is nearly identical in stills, only slight laundry and pennant angle changes, and it is gated to WIND matches (parent ruling); code stays as uncounted ambient polish
- #259 Dry pitch dust - in DRY weather the pitch bursts a tan dust cloud at the bounce, the dry counterpart of #73's monsoon splash (the ordinary bounce puff is a single small ghost)
- #261 Street dog asleep by the chairs - a tan street dog dozes curled up beside the elder's chair, flank rising and falling as it breathes (the first ground animal; the others are all birds - mynas #222, perched birds #208, the #239 crow, parapet pigeons - plus the parapet cat; static presence, off the field; reduced-motion holds the breath)
- #262 Broadcast cameraman - a cameraman with a tripod-mounted camera, tally light and equipment case films the match from the right boundary edge at mid-pitch (pairs with #253's broadcast push-in; no other broadcast crew or gear exists; static presence, off the field)
- #260 Elder in the plastic chair - a white-bearded elder in a cap and kurta sits in the pitchside plastic chair watching the match, slowly wafting a palm-leaf fan (the roof crowd #93 stands and the #226 bench sits at the far parapet; nobody sits pitchside; static presence, off the field; reduced-motion holds the fan)

## batch-96 (players cluster, ui-pass-61..70)

- #235 Guard ritual - the incoming batter takes guard with a bat raise while settling at the crease (COUNTED: batter motion)
- #236 Appeal chorus - the close fielders join the bowler's appeal on a big shout (COUNTED)
- #240 Non-striker shadow drive - between deliveries the non-striker shimmies across and plays a full practice drive (strengthened in ui-pass-70 after the plain in-place swing proved unreadable from the batting cam)
- #241 Close ring edges in - the three nearest fielders walk in with the bowler's run-up, legs moving (strengthened in ui-pass-70: run clip during the walk after the plain glide proved unreadable)
- #242 Bowler ball-toss - reaching the top of his mark between deliveries, the bowler tosses the ball up and takes it again
- #232 Kid-flown kite over the crowd roof - NOT COUNTED: reads as another bobbing kite at normal view; #75 already has the skyline kites (see the batch-71 note). Code stays as uncounted ambient
- #239 Crow on the roof rail - NOT COUNTED: the perch-to-perch flight is not distinguishable from the gulls at normal view
- #233 Floodlight warm-up - NOT COUNTED: marginal
- #234 Pennant flutter - NOT COUNTED: sub-visible
- #244 Keeper up for spin, back for pace - NOT COUNTED, reverted: upgrade #29 already positions the keeper by delivery type (scripts/main.gd keeper stands up to spin, back to pace); the b96 pair showed the pre-existing #29 behavior
- #246 Square-leg umpire - a second umpire in white stands square of the striker's crease, leans in hands-on-knees while the ball is live, straightens up between balls
- #247 Keeper directs the field - between balls the keeper points into the field (new point clip) and a fielder shuffles to a new spot, holding it for the next ball - NOT COUNTED: the point gesture does not read distinctly enough from the batter and bat at normal view in ordinary play (paired stills and a dense-frame clip reviewed); code stays as uncounted ambient
- #245 Boundary bat-twirl flourish - the striker twirls the bat after a four or six (distinct from #113 between-delivery twirl and #131 walk-in twirl: trigger is the striker's own boundary)

## batch-95 (players and skyline cluster, ui-pass-60)

- #227 Standing umpire - an umpire in white stands behind the bowler's-end stumps and raises his arms in an appeal signal on wickets, wides and no-balls
- #228 Non-striker backs up - the non-striker steps out of his crease as the bowler runs in and drifts back once the ball is live
- #229 Metro train - an elevated track on pillars crosses the far skyline, and a three-car train with a lit window strip runs along it at dusk and night
- #230 Rooftop garden - planter boxes, green tufts and a watering can on the neighbor roof behind the clothesline
- #231 Tyre swing - a tyre swing hangs from a rope off the krishnachura tree and sways gently

## batch-94 (rooftop life cluster, ui-pass-59)

- #222 Field mynas - three mynas peck around the outfield between deliveries, scatter when the bowler starts his run, and wander back once things settle
- #223 Rooftop dog - a dog dozes by the charpai, head lifting now and then, tail thumping; substitutes for a solar-panel array dropped pre-ship (every candidate roof spot was occluded from the gameplay camera)
- #224 Coconut clusters - all five palms now carry a cluster of coconuts under the crown
- #225 Hot air balloon - a balloon drifts across the far skyline at golden hour and sunset only
- #226 Dugout bench - a bench with two seated subs near the far parapet; they hop up cheering on a six
- fix (not counted): #213 whirlybird vent moved to the far parapet cap - its original neighbor-roof spot was buried behind a blank facade at all gameplay angles, so it never earned its point; the point stays suspended until the vent is seen rotating in the live build

## batch-93 (ui-pass-58)

- #217 Lantern moths - tiny specks orbit the lantern strings at dusk and night
- #218 Planter bushes bob - the potted bushes along the parapets bob gently in the wind, rain-amplified, LOW MOTION softened
- #219 Cycling ad panel - one rooftop ad panel on the neon sign face slowly drifts through a color palette at dusk and night (smooth drift, no flicker)
- #220 Crane beacon sweep - a soft light beam rotates slowly from the construction crane beacon at night
- #221 Bowler walk-back - between deliveries the bowler jogs back to his mark (skipped when the #209 heat wipe plays or a new batter is walking in)

## batch-92 (ui-pass-57)

- #212 Diya row - a line of small steady oil lamps along the far and right parapet caps at dusk and night (no flicker)
- #213 Whirlybird roof vent - a spinning turbine vent on the left house roof; spins faster in wind and rain, LOW MOTION softened
- #214 Monsoon gutter drips - thin water streaks fall off the tank rim and far parapet while it rains
- #215 Waving spectator - a kid on the left house roof pumps an arm when a six is hit
- #216 Shooting star - a rare brief streak crosses the night sky, sparse and subtle
- cleanup (not counted): the toast banner moved to center-top under the scoreboard; at top-left it covered the PTR readout (parent catch)

## batch-91 (ui-pass-56)

- #207 Keeper anticipation shuffle - while the bowler runs in, the keeper does a small side-to-side crouch shuffle (softened under LOW MOTION)
- #208 Perching birds at dusk - small birds settle on the laundry lines at dusk, rock and hop, and flutter off when night falls
- #209 Bowler heat wipe - on day and golden afternoons the bowler sometimes wipes his brow with his forearm after his delivery (new code-authored wipe clip)
- #210 Lit-window silhouette - at dusk and night a figure drifts slowly past the hut's warm lit window
- #211 Lantern string sway - the lantern strings bob gently in the wind, rain-amplified and LOW MOTION softened like the palms
- cleanup (not counted): the PERF effects toast parked over the score strip; it now drops below it
- dropped after code audit (not counted): star twinkle (#205) and laundry sway (#206) already existed from the original integration (shader twinkle tw at shaders_sky.gdshader:88, cloths rotation in main.gd); substituted #210 and #211 from the approved proposal list

## batch-90 (ui-pass-55)

- #201 Gentle palm sway - the five pergola palms now sway in the breeze with per-frond phase, wind-scaled (1.7x in rain), softened to 0.3x under LOW MOTION
- #202 Blossom petals - petals drift off the pergola vine and the krishnachura tree at golden and sunset, drifting away from the pitch so the ball line stays clear; capped at 12 (6 at the lowest quality tier)
- #203 Moon halo - a soft ring around the moon in the dusk and night sky shader
- #204 Fielder warm-ups - at the over change, once the skyline cut hands back, two fielders loosen up with a warm-up catch or bowl before settling
- repair (not counted): #137 dusk lit-window ramp - the steady-glow tick was stomping the staggered ramp; the steady write now holds off until the ramp finishes (same pattern as the #121/#173 repairs)
- diagnosis (not counted): facade color twitch ("building shimmer") - fixed-moment matched captures show facades stable (<2% changed); the prior fixes (unshaded facades, metallic 0, specular 0.2, no facade pulse) hold; device verification left open per Z's phone report

## batch-88 (ui-pass-54)

- #191 Share card layout refresh - the share image is now a designed 1080x1350 card (SubViewport render): header band with ROOFTOP XI, gold rule, result title, score lines, stats block, career line, and the build-tagged footer (was a plain text overlay)
- #192 Share card typography pass - merged into #191 (same artifact, counted once)
- #193 CONTRAST toggle in settings - high-contrast mode: stronger label outlines (+4), deeper shadows, and a top contrast strip; persists via cfg
- #194 BIG TEXT toggle in settings - text scale 1.25 across HUD and menu labels; persists via cfg
- #195 LOW MOTION toggle in settings - disables cinematic camera cuts (close-up, establish, skyline, catch/stump cuts) and zeroes shake for motion-sensitive players; persists via cfg
- #197 BATTERY toggle in settings - drops render quality to 0 and caps 30 fps while on, restores the previous quality and 60 fps when off; persists via cfg
- Settings panel layout compressed to fit the four new toggle chips in a 2x2 grid (rows tightened, CLOSE refit); visually checked for collisions
- bugfix (not counted): #121 high-five tween froze when a slow-mo lingered into the BETWEEN window - tween now runs at 1/maxf(Engine.time_scale, 0.1) so it plays in real time

## batch-87 (ui-pass-53)

- #181 2P handoff recount: go-button label shortened to TAP TO BAT, fits inside the button
- #187 Batter close-up camera on the mid-pitch high-five after a milestone
- #188 Cinematic pre-match rooftop pan: establishing skyline shot holds the first ball 2s
- #189 Between-overs skyline beauty shot, skippable with a tap, skipped in fast mode
- #190 Golden-hour chip under SHARE on the result screen (golden/sunset hours only)
- Title screen timing tip no longer crosses the BACKDROP control (stale override removed; not counted)

## batch-86 (ui-pass-52)

- #173 First-match hint overlay layout fix: centered rows, side margins, tap line inside the bottom safe area, dim layer restored (counted here; shipped broken-layout in b85 and was uncounted)
- #180 Cinematic letterbox bars during the ball-tracking review
- #181 2P handoff screen dressing: gold brush, PLAYER 1 >> PLAYER 2 chips, renamed go button
- #182 Daily challenge badge on the title (today's challenge named even when the mode is off)
- #183 Career stats framed as a card with an accent bar in the settings panel

## batch-85 (ui-pass-51)

- #173 First-match how-to hint overlay (one-time, tap to dismiss, saved)
- #175 Slow cinematic camera drift behind the title screen
- #176 Volume sliders replace the 100/75/50/25 step buttons (music + sfx)
- #177 Speaker state icons beside the sliders (waves by level, slash when muted)
- #179 Replay playback eases into slow-mo over the first 0.6s of each angle

## batch-84 (ui-pass-50)

- #164 Partnership counter (PTR) under the squad strip
- #165 Over-summary card between overs under the score bar
- #166 Ball-by-ball mini ticker on the pause page
- #168 Per-over run graph on the result screen
- #172 Target chip pulses when the chase gets close (need <= 12)

## batch-83 (ui-pass-49)

- #157 Per-tod vignette (corner darkening tuned per preset)
- #159 Score bug pulse on runs
- #160 Wicket flash on the score bar
- #161 FOUR/SIX edge pill on the score bar
- Pipeline: untracked out/ so exports cannot be reverted to a stale committed build; publish now includes sw.js and verifies the live RXI_BUILD stamp after publish

## batch-82 (ui-pass-48)

- #149 Golden-hour god rays brighter (shaft alpha 0.16 vs 0.09)
- #150 AMBIENT tod auto-cycle toggle on the title screen (cycles 5 tods every 8s)
- #151 Floodlight rigs on 4 roof corners + 2 SpotLights (night)
- #152 Lens-flare streak quads on the floodlight heads
- #153 Sunset glint sweep streak across the skyline
- #154 Circling birds at dusk (orbit in skyfx)

## batch-81 (ui-pass-47: weather and atmosphere pass)
- #143: fireflies drift and pulse over the back planter row at dusk
- #144: soft cloud-shadow patches drift across the skyline facades on sunny hours
- #145: rare distant lightning flashes over the skyline during monsoon matches
- #146: glossy puddles spread on the roof while it rains, dry off after
- #147: rainbow arc over the skyline when the sun is out in a monsoon match
- #148: heat shimmer rises off the pitch on hot days
