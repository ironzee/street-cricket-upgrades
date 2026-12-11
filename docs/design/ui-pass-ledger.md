---
id: ui-pass-ledger
type: index
---
# UI upgrade ledger: the real 200

Audited 2026-12-10 after the grouped checklist (ui-pass-200.md) was found to be
35 lines, not a count of individual upgrades. This ledger counts only distinct
UI/visual changes that actually shipped (merged to dev and published).
Verification ticks of pre-existing work, doc-only entries, gameplay-logic fixes
and infra/QA changes are listed at the bottom and do NOT count toward the 200.

## Shipped baseline (57 distinct, deduplicated 2026-12-10)

Merged same-feature iterations (each merge noted inline); the original 73-line
list counted repeated tuning passes as separate upgrades.

### Era 1: ui-pass-1..24 + the flicker war (batches 47-58)
1. Billboard slabs lit only at sunset/dusk/night (ui-pass-1)
2. Skyline lowered toward the mockup, three passes incl. #21 #31 (ui-pass-2)
3. Warm teal/ochre facade palette replaces blue-purple (ui-pass-2)
4. Parapet cap stone (ui-pass-3)
5. Rooftop water tanks on mid-rise (ui-pass-3)
6. Contrast raglan sleeves on kits (ui-pass-4)
7. Chunkier sneakers (ui-pass-4)
8. SHOT TIMING label under the timing bar (ui-pass-5)
9. BLOCK/LEAVE/BALL/EMOTE/REVIEW behind one MENU button (ui-pass-6)
10. Menu overlay layout fixes, incl. #11 (ui-pass-7)
11. [merged into #10] Label spacing fixes (ui-pass-7)
12. Softer sun shadows, two passes incl. #24 (ui-pass-7)
13. Bigger foreground flower pots with fuller foliage (ui-pass-8)
14. Floating crowd reaction text removed (ui-pass-9)
15. Balcony dressing: balconies, AC units, laundry, incl. #16 #17 (ui-pass-10)
16. [merged into #15] AC units on balconies (ui-pass-10)
17. [merged into #15] Laundry lines (ui-pass-10)
18. Bat visibility fix after strike swap (ui-pass-11)
19. Pitch wear patches at creases and good length (ui-pass-12)
20. Warm haze tuned per preset, incl. #58 #62 #63 (ui-pass-12)
21. [merged into #2] Skyline rows 18% lower, more sky (ui-pass-13)
22. Billboards dressed as signs: frames + text bars, incl. #23 (ui-pass-14)
23. [merged into #22] Billboard text bars (ui-pass-14)
24. [merged into #12] Shadow opacity 0.82 to 0.7 (ui-pass-15)
25. Sun disc visible over a low skyline gap, incl. #26 #28 (ui-pass-16)
26. [merged into #25] Sun lowered to 11 degrees into the gap (ui-pass-16)
27. Sunset sky gradient from Z's reference, incl. #29 #30 (ui-pass-17)
28. [merged into #25] Bigger orange sun disc (ui-pass-17)
29. [merged into #27] Sunset gradient rebuilt from Z's reference photo (ui-pass-18)
30. [merged into #27] Fog warmth toned down (ui-pass-18)
31. [merged into #2] Far skyline lowered for more sky (ui-pass-18)
32. Hair volume passes, incl. #67 (ui-pass-19)
33. Trouser trim stripe (ui-pass-19)
34. Skyline sun-shadow artifacts removed, cast + receive, incl. #38 (flicker fix)
35. CHOOSE YOUR TEAM picker on the title screen (ui-pass-20)
36. Result screen stats text fit (ui-pass-20)
37. Face details: bigger eyes/pupils, brows, open smile (ui-pass-21)
38. [merged into #34] Facades stop receiving sun shadows (ui-pass-23)
39. Sky radiance map 32 to 256px (ui-pass-22)
40. Glass specular tamed (ui-pass-22)
41. Cornice lifted clear of roof faces (ui-pass-22)
42. Thinner warmer sunset clouds (ui-pass-24)
43. Mipmaps + anisotropic filter on generated textures (shimmer root fix)
44. Unshaded skyline materials + baked warm sun-side boost (b52)
45. Glass tower texture de-shimmer: 2m panes, soft mullions, calmer bands (b54)
46. Hero/row tower footprint separation (blue patch z-fight fix) (b55)
47. Camera near/far tightened 0.05/4000 to 0.3/600 (b55)
48. Corner build tag on every screen (b55)
49. Warm window emission across every facade kind (b56)
50. Concrete ribbon bands calmed to slate (b56)
51. Neon signs lifted 23cm proud of facades (b56)
52. Profile-group ownership fix: escaped facade boxes no longer co-render (b58)

### Era 2: ui-pass-25..36 (batches 59-70)
53. Facade rain-streak weathering under sills (b59)
54. Fielders play the real run clip when chasing (b60)
55. Stumps thicker with warm wood tone (b61)
56. Chalk lines blended into the pitch grain (b61)
57. Satellite dishes on skyline roofs (b61)
58. [merged into #20] Sunset haze tinted deeper orange (b61)
59. Milk-crate stack by the bulkhead shed (b62)
60. Cat sitting on the right parapet (b62)
61. Kid's bike leaning on the shed (b62)
62. [merged into #20] Golden preset warmer haze (b64)
63. [merged into #20] Dusk horizon softened (b64)
64. Rooftop garden planters (b64)
65. Shop awnings over ground floors (b65)
66. Street-level traffic glow strips (b65)
67. [merged into #32] Hair volume +10% across all styles (b66)
68. Baggier trousers (b66)
69. Warm fresnel rim light on characters (b67)
70. Bat blade flatter and wider (b67)
71. Pause screen NEED x OFF y chase line (b68)
72. Additive light shafts over the skyline (b69)
73. (YOU) lineup marker survives squad_update (b70)

## Remaining backlog (127 items, 74-200)

### Buildings and rooftops (74-103)
74. Kite-flying kid silhouettes on distant roofs
75. [verified existing: skyfx.gd kites (4, animated, day/golden/sunset) - batch-71 dup reverted, NOT counted] Kites in the sky, gentle bob
76. [x batch-71] Prayer-flag strings between rooflines
77. [x batch-72] Facade palette expansion: 3 more warm variants
78. [x batch-72] Window curtain variation
79. [x batch-72] Balcony plants and pots
80. Lit-window ratio ramps up through dusk
81. [x batch-72] Lit stairwell bulkhead doorways on a few roofs
82. [x batch-71] Water tank size variety
83. [x batch-71] Antenna variety (yagi, pole, small dish)
84. [x batch-72] Construction crane with blinking light, far row
85. [x batch-73] Distant minaret silhouette
86. [x batch-73] [HIDDEN at batting angle: occluded by nearer rows] Temple dome silhouette
87. [x batch-73] Helipad on the tallest hero tower
88. [x batch-73] Graffiti piece on one blank mid-rise wall
89. [x batch-73] Corner shop with lit sign, ground row, dusk/night
90. [x batch-71] Neon sign color variety, 2 more hues
91. [x batch-73] Second fire escape style
92. Rooftop party group on one far roof
93. [verified existing: clothesline has 6 garment colors in build_palms, NOT counted] Clothesline garment color variety
94. [x batch-71] Pigeons perched on parapets
95. [x batch-74] Occasional pigeon flock fly-by
96. [x batch-74] Steam wisps from a rooftop vent
97. [x batch-74] Glass facades pick up warm sunset tint
98. [x batch-72] Cornice style variety
99. [x batch-74] Billboard content variety, 3 ad styles
100. [verified existing: _build_traffic has moving headlights/taillights, NOT counted] Lit traffic streak layer at the base of the far row
101. Monsoon tod: wet roof sheen
102. Monsoon tod: rain streak overlay
103. Dawn tod: low mist band between far towers

### Trees and greenery (104-111)
104. [x batch-74] More trees between mid-row buildings
105. Tree canopy gentle wind sway
106. [x batch-74] Flowering krishnachura tree near the pitch
107. Potted plant variety on the pitch roof
108. Vines on the bulkhead wall
109. Hanging planters from the pergola
110. Leaf litter in roof corners
111. Planter soil color variation

### Players (112-136)
112. [x batch-76] Two more batting stance variants
113. [x batch-76] Bat twirl between deliveries
114. [x batch-76] Batter taps crease between balls
115. [x batch-76] Keeper arm-raise appeal on close calls
116. [x batch-77] Fielder throw-in to the keeper after ball death
117. [x batch-78] Bowler follow-through polish
118. [x batch-77] Fielder sliding stop near the boundary
119. [x batch-77] Stumps flash on a direct hit
120. [x batch-77] Celebration pile on match win
121. [x batch-77] High-five between batters on a milestone
122. [verified-existing] Batter head tracks the ball after a shot (head_look.gd already tracks it; not counted)
123. [x batch-78] Cap color variety within a kit
124. [x batch-78] Wrist bands on some players
125. [x batch-78] Bat grip color variety
126. [x batch-76] Subtle player height variety
127. [x batch-79] Neighbouring-roof crowd stands on a six or wicket
128. [x batch-79] Crowd settles back down after the moment
129. [x batch-78] Keeper pads distinct from batter pads
130. [x batch-79] Bowler run-up chalk mark
131. [x batch-78] Walk-in variety for the new batter
132. [x batch-79] Trudge-off variety for the out batter
133. [x batch-80] Player shadow softness per tod
134. [x batch-79] Second stripe style per team kit
135. [x batch-76] Skin tones balanced per squad (fewer duplicates)
136. [x batch-79] Hair styles balanced per squad

### Lighting and atmosphere (137-158)
137. [x batch-80] Dusk: windows light up one by one
138. [verified existing: moon_node + 70 star spheres at night in set_time_of_day, NOT counted] Night: moon and stars
139. [x batch-80] Night: stronger window glow contrast
140. [x batch-80] Night: lamp pools of light on the pitch roof
141. [x batch-80] Golden: dust motes in the light shafts
142. [x batch-80] Fireworks burst on match win
143. [x batch-81] Fireflies at dusk near the planters
144. [x batch-81] Drifting cloud shadows on facades, subtle
145. [x batch-81] Monsoon tod: rare distant lightning
146. [x batch-81] Monsoon tod: puddle reflections
147. [x batch-81] Monsoon tod: rare rainbow after rain
148. [x batch-81] Noon: subtle heat haze
149. Stronger golden-hour god rays (careful: shimmer-safe intensity)
150. Ambient tod auto-cycle demo option
151. Night match under roof floodlights
152. Floodlight flare streaks, subtle
153. Single low-frequency sun glint sweep on glass at sunset (careful)
154. Birds circling at dusk (birds exist in skyfx, straight flight; this item = circling variant only)
155. Shadow direction shifts subtly per tod preset (verified ALREADY SHIPPED: TODS sun_rot applied in set_time_of_day)
156. Warm bounce light on player undersides at sunset (DROPPED b83: on/off pixel diffs ~0 at gameplay distance - sun+ambient saturate the channel and undersides are a handful of pixels; omni and directional variants both imperceptible)
157. Vignette tune per tod
158. Horizon fog color harmony pass per preset (verified ALREADY SHIPPED: fog_light_color set per tod)

### HUD and menus (159-183)
159. Score bug pulse on runs
160. Wicket flash on the score bar
161. FOUR/SIX edge pill on the score bar (not floating over the field)
162. Milestone callout pill (50!, 100!)
163. Required run rate chip when chasing (verified ALREADY SHIPPED: #122 NEED x OFF y (r.r/OV) label)
164. Partnership counter
165. Over-summary card between overs
166. Ball-by-ball mini ticker in the pause page
167. Wagon wheel on the result screen (verified ALREADY SHIPPED: extras show_summary wheel)
168. Per-over run graph on the result screen
169. Player of the match card (verified ALREADY SHIPPED: PLAYER OF THE MATCH line on the result screen)
170. Confetti burst on win (verified ALREADY SHIPPED: #70 win shower + #142 fireworks)
171. Coin flip toss animation (verified ALREADY SHIPPED: flow.gd coin tween)
172. Target chip pulses when the chase gets close
173. First-launch hint overlays
174. Loading screen with rotating tips
175. Animated skyline behind the title
176. Settings sliders instead of 100/75/50/25 buttons
177. Sound icon state polish
178. Replay watermark
179. Replay slow-mo ease-in ramp
180. Review screen frame polish
181. 2P handoff screen visual polish
182. Daily challenge badge on the title
183. Career stats page visual polish

### Presentation and options (184-200)
184. Six-cam cutaway: ball sailing over the skyline
185. Stump-cam shake on a direct hit
186. Catch cam zoom on a diving catch
187. Batter close-up after a milestone
188. Cinematic pre-match rooftop pan
189. Between-overs skyline beauty shot, skippable
190. Auto share-card moment at golden hour
191. [x batch-88] Share card layout refresh
192. [merged into #191, batch-88, same artifact] Match summary share image v2
193. [x batch-88] High-contrast HUD option
194. [x batch-88] Larger text option
195. [x batch-88] Reduced-motion option
196. [shipped batch-88 in inject.js, NOT counted: web-shell, code-verified only] Rotate-screen art polish
197. [x batch-88] Battery-saver visual mode
198. [x batch-89] Frame-rate adaptive effect scaling
199. [x batch-89: branded loading splash + iOS startup image] iOS PWA splash screen art
200. [audited batch-89, no change shipped, NOT counted: outliers are intentional per D145/D141] Final palette consistency audit across all tod presets
201. [x batch-90] Gentle palm sway (wind-scaled, LOW MOTION softened)
202. [x batch-90] Blossom petals drifting at golden/sunset (clear of the ball line)
203. [x batch-90] Moon halo ring at dusk/night
204. [x batch-90] Fielder warm-ups between overs
205. [DROPPED batch-91, not counted: star twinkle already existed, shaders_sky.gdshader tw term] Star twinkle variation
206. [DROPPED batch-91, not counted: laundry sway already existed, cloths rotation in main.gd] Laundry sway in wind
207. [x batch-91] Keeper anticipation shuffle before the delivery
208. [x batch-91] Perching birds on the laundry lines at dusk (flutter off at night)
209. [x batch-91] Bowler heat wipe on day/golden afternoons
210. [x batch-91] Lit-window silhouette drifting past the hut window
211. [x batch-91] Lantern string sway in the wind
212. [x batch-92] Diya row along the parapet caps at dusk and night (steady)
213. [x batch-92] Whirlybird roof vent spinning with the wind
214. [x batch-92] Monsoon gutter drips off the tank rim and parapet
215. [x batch-92] Balcony kid waves after a six
216. [x batch-92] Rare shooting star on night skies
217. [x batch-93] Lantern moths orbiting the strings at dusk and night
218. [x batch-93] Planter bushes bob in the wind
219. [x batch-93] Rooftop ad panel cycles its glow color at dusk and night
220. [x batch-93] Crane beacon light sweep at night
221. [x batch-93] Bowler jogs back to his mark between deliveries

## Not counted
- Gameplay-logic changes shipped during the pass: score from actual ball
  travel (b60), bat-after-swap was counted as a visual fix (18) since the bug
  was a missing visual.
- Infra: service worker network-first (b53), stale-build self-heal (b57),
  gdUnit/Playwright/CI setup.
- ~25 doc ticks of pre-existing work (verified, not shipped by the pass):
  kits, faces, laundry, crowd, pergola, string lights, chunky windows,
  emission gating, shadow opacity, HUD bar/LIVE pill/avatars, cornices,
  neon shapes, fire escapes, keeper gloves, skin tones, lamp halos, bloom,
  haze layering, grading, ambient tint, Bungee font, setup page, pads,
  jersey numbers, caps, celebrations, pause/result styling, safe-area
  plumbing.

## Held or parked (not in the 200; decisions gated)
- A11-45 edge darkening: HELD (tiled-texture z-fight risk, no safe version)
- A4 blue bands: parked by Z
- Skyline rebuild + camera tilt-up: parked by Z (covers checklist line 4)
- D141 large sun disc in view: deferred, geometry-blocked until camera moves


## Reconciliation 2026-12-10 (before the halfway milestone)
- Baseline deduplicated: 73 counted lines -> 57 distinct upgrades (16 same-feature
  tuning iterations merged inline above). No fabricated removals: every merge is
  the same feature shipped in several passes.
- New distinct since the audit: b71 5, b72 6, b73 6, b74 6, b76 6, b77 5, b78 6, b79 6, b80 6, b81 6, b82 6, b83 4, b84 5, b85 4, b86 4, b87 5, b88 5, b89 2, b90 4, b91 5, b92 5, b93 5 = 112.
  (b85 counted 4: #173's hint overlay shipped with a layout bug flagged by Z's side; it was
  uncounted until the fixed layout shipped in b86, where it is counted once.)
  (b86 counted 4: #181 shipped in b86 but was held out for the go-button fit fix; it is
  counted once in b87.)
- Verified-existing, never counted: #75 kites, #93 clothesline colors, #100 traffic, #122 head tracking,
  #174 loading tips (index.html already rotates rx-tip every 4s), #178 replay watermark
  (replay overlay already shows REPLAY + TAP TO SKIP, scripts/replay.gd), #184 six-cam cutaway
  (loft_cut + big_hit_beat + highlight('six')), #185 stump-cam shake (cam_rig.stump_cut on bowled),
  #186 catch cam zoom (cam_rig.catch_cut).
  (b87 counted 5: #181 recount after the go-button fit fix, plus #187, #188, #189, #190.)
  (b88 counted 5: #191 share card refresh (#192 typography merged into it, same artifact), plus
  #193 CONTRAST, #194 BIG TEXT, #195 LOW MOTION, #197 BATTERY settings toggles. #196 portrait
  (b89 counted 2: #198 adaptive effect scaling, #199 branded loading splash. #200 palette audit
  shipped no change: the two outliers found are intentional (D145 sunset cloud thinning, D141
  deferral on sun disc sizing); audited and annotated, not counted. Backlog exhausted at #200.)
  (b90 counted 4: #201 palm sway, #202 blossom petals, #203 moon halo, #204 fielder warm-ups.
  The #137 dusk window-ramp repair and the facade-twitch diagnosis shipped uncounted; device
  verification of the twitch stays open per Z's phone report.)
  (b91 counted 5: #207 keeper shuffle, #208 perching birds, #209 bowler heat wipe, #210 window
  silhouette, #211 lantern sway. #205 star twinkle and #206 laundry sway DROPPED: both already
  existed from the original integration; substituted #210/#211 from the approved proposal list.
  The PERF toast scoreboard overlap fix shipped uncounted.)
  (b92 counted 5: #212 diya row, #213 whirlybird vent, #214 gutter drips, #215 six wave
  spectator, #216 shooting star. The toast PTR-readout overlap fix shipped uncounted.)
  (b93 counted 5: #217 lantern moths, #218 bush bob, #219 ad panel cycle, #220 beacon
  sweep, #221 bowler walk-back. #208 vs #94 reconciled as distinct: wires vs skyline
  parapets, dusk-timed vs six-startled.)
  rotate-overlay shipped in web/inject.js but is not counted: no device evidence, code-verified only,
  and it is web-shell rather than in-game UI - flagged, not counted.)
  (b94 counted 5: #222 field mynas, #223 rooftop dog, #224 coconut clusters, #225 hot air
  balloon, #226 dugout bench with subs. The planned solar-panel array was dropped pre-ship
  (never committed): the shed-roof spot was parapet-occluded, the palm-corner spot was
  palm-occluded, and the right-edge spot had no traceable sightline; #223 the dog
  substitutes for it. #226 took three placements to earn visibility: (12.5,-18.6) blocked
  by the right laundry line, (-8.5,-18.6) hidden behind the parapet, final (-8.5,-16.8)
  clear in the default frame. Tally ruling (parent, Dec 10): the b92 #213 whirly vent
  point is suspended - 169 becomes 168 - until the relocated vent (now on the far parapet
  cap at (-2.0,1.07,-19.9)) is visibly rotating from a normal gameplay camera in the live
  b94 build. With the live proof and the b94 five the tally becomes 174.)
  (b95 counted 5: #227 standing umpire in white at the bowler's end with an appeal signal
  on wickets/wides/no-balls, #228 non-striker backing up during the run-up, #229 metro
  train on an elevated skyline track at dusk/night, #230 rooftop garden on the neighbor
  roof, #231 tyre swing off the krishnachura. Whirly restoration confirmed in live b94
  (parent accepted Dec 10), so the live tally entering b95 was 174.)
- TOTAL DISTINCT SHIPPED: 179 of 200 (174 live tally + 5 new in b95).
- Hidden at all normal angles (flagged, not counted as player-visible): #86 dome,
  #87 helipad. Sub-pixel but present: #76 flags, #94 pigeons, #82 tanks.
- Remaining to 200: 21. Numbered backlog slots left: 0 - all 200 numbered items resolved;
  the rest are new items defined within the scope Z set (players, buildings, trees,
  lighting; meaningful and visible from normal play).
