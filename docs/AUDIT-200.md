# Final audit: all 200 upgrades accounted for

Every ID from the 200-upgrade list lands in exactly one bucket. Per-item detail and reasons live in CHANGELOG.md and docs/design/.

| # | upgrade | status |
|---|---|---|
| 1 | Ball physics tuned from real cricket data: seam, swing, bounce and drag | verified pre-existing |
| 2 | Continuous collision on the ball so fast shots never pass through the bat or stumps | verified pre-existing |
| 3 | Different bounce and grip per surface: concrete, rubber mat, grass patch | implemented |
| 4 | Stumps and bails break with real physics, bails fly off one by one | verified pre-existing |
| 5 | Ball hits the parapet, water tank or AC unit and rebounds, with house rules for runs | implemented |
| 6 | Real edge detection: nick, top edge, under edge, decided by the contact point | verified pre-existing |
| 7 | Ball lost off the roof counts as six and out, a street-cricket house rule | implemented |
| 8 | LBW check from the ball path and a stump-hit prediction line | implemented (prediction-line half deferred) |
| 9 | Review button, once per innings, with a ball-tracking replay | implemented |
| 10 | Super over tiebreaker | verified pre-existing |
| 11 | Free hit after a no-ball | verified pre-existing |
| 12 | Wides and no-balls with an umpire signal | implemented |
| 13 | Powerplay and fielding restrictions per format | implemented |
| 14 | Run-outs decided by throw timing and crease position | verified pre-existing |
| 15 | Weather changes play: dew makes the ball slick, wind helps swing | implemented |
| 16 | Pitch wear across innings: more turn and uneven bounce late | implemented |
| 17 | Difficulty levels that change AI, timing windows and ball speed | verified pre-existing |
| 18 | Tutorial match with ghost prompts for swipe direction and timing | verified pre-existing |
| 19 | Deterministic ball replay from a seed, groundwork for fair online play | verified pre-existing |
| 20 | Match stats saved on device: strike rate, economy, partnerships | verified pre-existing |
| 21 | Fielders path around vents, tanks and ladders using the navigation mesh | skipped-deferred |
| 22 | Fielders predict where the ball will land and run to meet it | verified pre-existing |
| 23 | Role-based positions: slip, point, cover, mid-on, deep square, fine leg | implemented |
| 24 | Field presets: attacking, defensive, T20 death overs | verified pre-existing |
| 25 | Drag fielders around on a top-down field map | verified pre-existing |
| 26 | Fielders avoid bumping into each other with crowd avoidance | skipped-deferred |
| 27 | Throw accuracy depends on fielder skill and distance | implemented |
| 28 | Relay throws from the deep to the keeper | implemented |
| 29 | Keeper stands up to spinners and back to pace | implemented |
| 30 | Catch chance model using height, speed and distance | implemented |
| 31 | Diving, sliding and jumping catches picked from the ball path | implemented |
| 32 | Fielder calls like \ | implemented |
| 33 | Backing up the throw at the stumps | implemented |
| 34 | Captain AI changes bowler and field from the match state | verified pre-existing |
| 35 | CPU batting that attacks or defends from the required run rate | implemented |
| 36 | CPU bowling that varies line, length and pace to find weaknesses | implemented |
| 37 | Live nav obstacles when something moves on the roof | skipped-deferred |
| 38 | Dynamic difficulty: AI reacts slower when you are struggling | implemented |
| 39 | Debug overlay showing nav mesh and fielder targets for tuning | implemented |
| 40 | Overnight bot playtests that play thousands of overs to find balance bugs | implemented |
| 41 | Swipe-direction shots with a full 360 degree shot wheel | verified pre-existing |
| 42 | Timing feedback flash: early, perfect, late | implemented |
| 43 | Hit-stop, a 2 to 3 frame freeze on big hits | implemented |
| 44 | Slow motion on wickets and sixes | implemented |
| 45 | Bat swing trails with neon color | implemented |
| 46 | Shot-specific bat animations: cover drive, pull, sweep, reverse sweep, helicopter, scoop | skipped-deferred |
| 47 | Bowling animations by type: pace, off-spin, leg-spin | skipped-deferred |
| 48 | Drag a landing marker on the pitch, with a swing and spin curve preview | implemented |
| 49 | Variations: slower ball, knuckle ball, doosra, carrom ball | implemented |
| 50 | Pitch map showing where each ball bounced | implemented |
| 51 | Left-handed batters by mirroring the rig | implemented |
| 52 | Hold to charge a power shot, with more risk of a mistimed hit | implemented |
| 53 | Defensive block and leave options | implemented |
| 54 | Step-out footwork against spinners | implemented |
| 55 | Camera cuts to a wide view for lofted shots | implemented |
| 56 | Visible ball seam so spin and swing can be read | implemented |
| 57 | Ball scuffs and darkens as the innings goes on | implemented |
| 58 | Bat crack sound that changes with timing quality | verified pre-existing |
| 59 | Rooftop Rules mode: bonus runs for rebounds off walls | implemented |
| 60 | Aim assist slider so any skill level can enjoy it | implemented |
| 61 | Procedural concrete, brick and tile textures for the rooftop, tileable and small | verified pre-existing |
| 62 | Glass-tower facades with lit windows made as one tiny tileable texture | verified pre-existing |
| 63 | Neon sign materials with emissive maps for glow | verified pre-existing |
| 64 | Roof parapet, tar paper and puddle materials with wet reflections | verified pre-existing |
| 65 | Chalk-drawn stumps and crease lines as decal textures | verified pre-existing |
| 66 | Sixes trigger fireworks and confetti bursts | implemented |
| 67 | Ball hit sparks and dust puffs on the pitch | implemented |
| 68 | Wicket explosion with flying bails and dust | implemented |
| 69 | Neon glow pulses on the skyline in night mode | verified pre-existing |
| 70 | Win celebration confetti shower in team colors | implemented |
| 71 | Boundary rope light-up when the ball crosses it | implemented |
| 72 | Drifting smoke and steam from rooftop vents | implemented |
| 73 | Rain and splash effects for monsoon mode | implemented |
| 74 | Sunset, day and night lighting presets using Godot sky and glow | verified pre-existing |
| 75 | Screen space reflections on glass towers (mobile-safe setting) | implemented |
| 76 | Volumetric-style light shafts faked with cheap cards | implemented |
| 77 | Color grading per team kit and per time of day | implemented |
| 78 | Depth of field on replays and cutscenes only | implemented |
| 79 | Live city traffic and lights drifting far below, baked into a loop | implemented |
| 80 | AI-generated skyline backdrop painted with realistic imagery and compressed hard | substitute |
| 81 | Clean up AI image-to-3D characters in Blender, fixing topology and UV seams | implemented |
| 82 | Automated Blender script to rig each new kid with the same skeleton | skipped-deferred |
| 83 | Run every character glTF through gltfpack before Godot import | implemented |
| 84 | LOD versions of each character, picked by camera distance | skipped-deferred |
| 85 | Four team kits as shared texture swaps, not four models | verified pre-existing |
| 86 | Cloth and fabric detail on kits via normal maps | skipped-deferred |
| 87 | Face and hair upgrade with painted expressive textures | verified pre-existing |
| 88 | Aarav, Kabir and Rehan get unique stances and celebrations | implemented |
| 89 | Shared animation library retargeted across all kids | verified pre-existing |
| 90 | Blend trees for idle, walk, run and dive transitions | verified pre-existing |
| 91 | Foot IK so runners stay planted on uneven roof surfaces | skipped-deferred |
| 92 | Head look-at so fielders watch the ball | implemented |
| 93 | Neighbor kids on nearby roofs cheering with looped animations | implemented |
| 94 | Crowd kids use one shared mesh with random color variants | implemented |
| 95 | Bake complex animation sampling only if Godot's built-in blending proves too slow | skipped-deferred |
| 96 | Lip-sync talking heads, rejected as too heavy for a web build | skipped-deferred |
| 97 | Kit number and name decals on jerseys | implemented |
| 98 | Gear variants: caps, gloves, pads as optional meshes | verified pre-existing |
| 99 | Character select turntable with spotlight | implemented |
| 100 | Emote wheel: bow, dance, bat flip | implemented |
| 101 | Original menu music in a lo-fi city-rooftop style | skipped-deferred |
| 102 | Night mode soundtrack with a softer synth mood | skipped-deferred |
| 103 | Victory stinger for each of the four teams | skipped-deferred |
| 104 | Wicket and six stingers, 2 seconds each | skipped-deferred |
| 105 | Crowd chant beats from rooftop kids, short loops | skipped-deferred |
| 106 | Match intro theme under the toss | skipped-deferred |
| 107 | Results screen music that matches win or loss | skipped-deferred |
| 108 | Ship all music as short OGG loops, 64 kbps or lower | verified pre-existing |
| 109 | Confirm weights and output terms for ACE-Step before shipping any track | verified pre-existing |
| 110 | Bat-on-ball sound set with several variants | verified pre-existing |
| 111 | Ball bounce sound per surface | implemented |
| 112 | Stump hit and bail clatter | verified pre-existing |
| 113 | Ambient city bed: traffic, distant horns, wind | verified pre-existing |
| 114 | Dynamic mix that ducks music during commentary | skipped-deferred |
| 115 | Commentary lines for every run, wicket and milestone, text first | implemented |
| 116 | Commentary voice added later with small compressed clips | skipped-deferred |
| 117 | Neighbor kids shout and clap on boundaries | implemented |
| 118 | Spatial audio: crowd on the left roof sounds left | implemented |
| 119 | Audio sliders for music, effects and voice in settings | implemented |
| 120 | Mute-on-silent-switch behavior respected on iPhone | implemented |
| 121 | Rebuild the HUD to match Z's mockups exactly, with team kit colors | verified pre-existing |
| 122 | Scoreboard with neon style, wickets, overs, required rate | verified pre-existing |
| 123 | Analog stick plus round bat button, as drawn in the mockup | verified pre-existing |
| 124 | Animated team select screens with the four kits | verified pre-existing |
| 125 | Players strip across the top: AARAV, KABIR, REHAN | verified pre-existing |
| 126 | Neon button textures made once and reused | verified pre-existing |
| 127 | Glass-style panels with blurred backdrop | skipped-deferred |
| 128 | Pause menu with quality choice High, Medium, Low | verified pre-existing |
| 129 | Shot wheel overlay that shows direction as you swipe | implemented |
| 130 | Result screen with highlights and player of the match | implemented |
| 131 | Wagon wheel chart of where shots went | implemented |
| 132 | Run callouts as big animated text: 1, 2, 3, FOUR, SIX | implemented |
| 133 | Milestone banners for 50 and 100 | implemented |
| 134 | Loading screen with tips and the build tag | implemented |
| 135 | Landscape rotate prompt that looks designed, not default | verified pre-existing |
| 136 | Large touch targets checked on small phones | verified pre-existing |
| 137 | Settings screen with sensitivity and left-hand layout | implemented |
| 138 | Haptic-style feedback through screen shake, since iOS Safari has no vibration API | verified pre-existing |
| 139 | Accessibility: color-blind safe ball and text size option | implemented |
| 140 | Playtest checklist for every screen before each build | implemented |
| 141 | Measure what is in the 42MB build before changing anything | implemented |
| 142 | Run gltfpack on every glTF: mesh compression and vertex cache | implemented |
| 143 | Mesh simplification for far-off buildings and props | skipped-deferred |
| 144 | Confirm Godot reads gltfpack's compressed output before adopting it | skipped-deferred |
| 145 | Texture atlas for the skyline to cut draw calls | verified pre-existing |
| 146 | Compress textures with Basis or VRAM formats suited to the web | skipped-deferred |
| 147 | Cap texture sizes: 1K for hero items, 512 for the rest | verified pre-existing |
| 148 | Strip unused engine modules with a custom web export template | skipped-deferred |
| 149 | Trim audio to OGG at low bitrate and cut silence | implemented |
| 150 | Lazy-load the less common teams, grounds and music after first play | skipped-deferred |
| 151 | Keep Effekseer effect files small and reuse them | skipped-deferred |
| 152 | Check the Effekseer web plugin wasm cost before adopting it | skipped-deferred |
| 153 | Particle budgets per quality level | verified pre-existing |
| 154 | Shadow resolution and distance tuned for phones | implemented |
| 155 | Auto quality that drops settings when the frame rate dips | verified pre-existing |
| 156 | Occlusion culling on the skyline | skipped-deferred |
| 157 | Use multimesh for crowd kids and windows | verified pre-existing |
| 158 | Service worker caching so repeat loads and offline play stay fast | implemented |
| 159 | Per-build size report and a size budget that fails the build above it | verified pre-existing |
| 160 | Keep Jolt as the physics engine: it is a setting, no added size | skipped-deferred |
| 161 | More rooftops: residential, penthouse, school roof, warehouse | implemented |
| 162 | Day, night, sunset and monsoon versions of each rooftop | verified pre-existing |
| 163 | Neighborhood backdrops: Brooklyn, Mumbai skyline, Dubai towers | implemented |
| 164 | Team stories with short intros for the four teams | implemented |
| 165 | Tournament mode with groups and knockouts | implemented |
| 166 | Career mode with a kid growing across seasons | implemented |
| 167 | Daily challenge, such as chase 18 off 6 balls | implemented |
| 168 | Target practice mode: hit the water tank, smash the neon sign | implemented |
| 169 | Bowling challenge mode: hit the stumps three times | implemented |
| 170 | Unlockable kits and bats earned by playing | implemented |
| 171 | Bat and ball variety: tennis ball, tape ball, leather | implemented |
| 172 | Rooftop props: clotheslines, water tanks, satellite dishes, kites | verified pre-existing |
| 173 | Kite and pigeon background life | verified pre-existing |
| 174 | Local two-player on one phone, pass and play | implemented |
| 175 | Room-code online play with friends, once a server is paid for | skipped-deferred (needs a paid server - Z's call) |
| 176 | Photo-realistic AI imagery used for menu art and loading screens | verified pre-existing |
| 177 | Real cricket data: field names, shots, fielding positions in a glossary | implemented |
| 178 | Achievements and badges | verified pre-existing |
| 179 | Seasonal events with new rooftop dressings | implemented |
| 180 | Share card: a screenshot of the scorecard to send friends | implemented |
| 181 | Adopt a design doc for each feature before coding it | implemented |
| 182 | QA gate checklist run on every integration build | implemented |
| 183 | Playtest checklist with pass and fail notes per build | implemented |
| 184 | Bug triage template: repro steps, device, build tag | implemented |
| 185 | Keep numbered build tags and a changelog | implemented |
| 186 | Blender sessions driven by the MCP for Blender add-on to speed asset work | skipped-deferred |
| 187 | Keep Blender MCP as a tool only and never bundle its GPL code in the game | verified pre-existing |
| 188 | Material Maker project files stored in the repo so textures can be regenerated | skipped-deferred |
| 189 | Texture export presets at the right sizes for the web | skipped-deferred |
| 190 | Pre-import script: gltfpack all new models automatically | implemented |
| 191 | Size check script before each deploy | implemented |
| 192 | Music prompt library for ACE-Step so new tracks match the same style | implemented |
| 193 | Effect library of reusable Effekseer effects | skipped-deferred |
| 194 | Physics test scene to tune the ball on its own | implemented |
| 195 | Regression tests for ball physics so changes never break shots | implemented |
| 196 | Nav mesh bake step in the build | skipped-deferred |
| 197 | License log listing every repo and asset with its terms | implemented |
| 198 | Reject engine swaps: Unreal skills and The Forge stay off the list | skipped-deferred |
| 199 | Revisit Terrain3D and Voxel Tools only if a large open ground is ever added | skipped-deferred |
| 200 | Revisit ozz-animation and FastNoise2 only after measuring a real bottleneck | skipped-deferred |

## Totals

- implemented: 104
- verified pre-existing: 56
- approved substitutes: 1 (#80 procedural skyline)
- skipped-deferred: 39 (each with a recorded reason; #101-107 wait on the #109 ACE-Step terms gate with prompts ready in docs/music-prompts.md; #175 waits on server funding)

Build at audit: ~39.98MB total, index.pck ~1.92MB, dev branch of ironzee/street-cricket-upgrades, tags batch-01..batch-46.
