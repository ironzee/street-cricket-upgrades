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

## Shipped (73)

### Era 1: ui-pass-1..24 + the flicker war (batches 47-58)
1. Billboard slabs lit only at sunset/dusk/night (ui-pass-1)
2. Skyline lowered 0.72x (ui-pass-2)
3. Warm teal/ochre facade palette replaces blue-purple (ui-pass-2)
4. Parapet cap stone (ui-pass-3)
5. Rooftop water tanks on mid-rise (ui-pass-3)
6. Contrast raglan sleeves on kits (ui-pass-4)
7. Chunkier sneakers (ui-pass-4)
8. SHOT TIMING label under the timing bar (ui-pass-5)
9. BLOCK/LEAVE/BALL/EMOTE/REVIEW behind one MENU button (ui-pass-6)
10. Opened MENU position fix (was overlapping avatars) (ui-pass-7)
11. Label spacing fixes (ui-pass-7)
12. Softer sun shadows, first pass (ui-pass-7)
13. Bigger foreground flower pots with fuller foliage (ui-pass-8)
14. Floating crowd reaction text removed (ui-pass-9)
15. Balconies on mid-rise buildings (ui-pass-10)
16. AC units on balconies (ui-pass-10)
17. Laundry lines (ui-pass-10)
18. Bat visibility fix after strike swap (ui-pass-11)
19. Pitch wear patches at creases and good length (ui-pass-12)
20. Denser warm haze (ui-pass-12)
21. Skyline rows 18% lower, more sky (ui-pass-13)
22. Billboard dark frames (ui-pass-14)
23. Billboard text bars (ui-pass-14)
24. Shadow opacity 0.82 to 0.7 (ui-pass-15)
25. Low skyline gap carved for the sun (ui-pass-16)
26. Sun lowered to 11 degrees into the gap (ui-pass-16)
27. Deep orange sunset palette (ui-pass-17)
28. Bigger orange sun disc (ui-pass-17)
29. Sunset gradient rebuilt from Z's reference photo (ui-pass-18)
30. Fog warmth toned down (ui-pass-18)
31. Far skyline lowered for more sky (ui-pass-18)
32. Hair volume at back and crown (ui-pass-19)
33. Trouser trim stripe (ui-pass-19)
34. Skyline shadow casting off + shadow range 50 (flicker fix)
35. CHOOSE YOUR TEAM picker on the title screen (ui-pass-20)
36. Result screen stats text fit (ui-pass-20)
37. Face details: bigger eyes/pupils, brows, open smile (ui-pass-21)
38. Facades stop receiving sun shadows (ui-pass-23)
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
58. Sunset haze tinted deeper orange (b61)
59. Milk-crate stack by the bulkhead shed (b62)
60. Cat sitting on the right parapet (b62)
61. Kid's bike leaning on the shed (b62)
62. Golden preset warmer haze (b64)
63. Dusk horizon softened (b64)
64. Rooftop garden planters (b64)
65. Shop awnings over ground floors (b65)
66. Street-level traffic glow strips (b65)
67. Hair volume +10% across all styles (b66)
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
86. [x batch-73] Temple dome silhouette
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
112. Two more batting stance variants
113. Bat twirl between deliveries
114. Batter taps crease between balls
115. Keeper arm-raise appeal on close calls
116. Fielder throw-in to the keeper after ball death
117. Bowler follow-through polish
118. Fielder sliding stop near the boundary
119. Stumps flash on a direct hit
120. Celebration pile on match win
121. High-five between batters on a milestone
122. Batter head tracks the ball after a shot
123. Cap color variety within a kit
124. Wrist bands on some players
125. Bat grip color variety
126. Subtle player height variety
127. Neighbouring-roof crowd stands on a six or wicket
128. Crowd settles back down after the moment
129. Keeper pads distinct from batter pads
130. Bowler run-up chalk mark
131. Walk-in variety for the new batter
132. Trudge-off variety for the out batter
133. Player shadow softness per tod
134. Second stripe style per team kit
135. Skin tones balanced per squad (fewer duplicates)
136. Hair styles balanced per squad

### Lighting and atmosphere (137-158)
137. Dusk: windows light up one by one
138. Night: moon and stars
139. Night: stronger window glow contrast
140. Night: lamp pools of light on the pitch roof
141. Golden: dust motes in the light shafts
142. Fireworks burst on match win
143. Fireflies at dusk near the planters
144. Drifting cloud shadows on facades, subtle
145. Monsoon tod: rare distant lightning
146. Monsoon tod: puddle reflections
147. Monsoon tod: rare rainbow after rain
148. Noon: subtle heat haze
149. Stronger golden-hour god rays (careful: shimmer-safe intensity)
150. Ambient tod auto-cycle demo option
151. Night match under roof floodlights
152. Floodlight flare streaks, subtle
153. Single low-frequency sun glint sweep on glass at sunset (careful)
154. Birds circling at dusk (birds exist in skyfx, straight flight; this item = circling variant only)
155. Shadow direction shifts subtly per tod preset
156. Warm bounce light on player undersides at sunset
157. Vignette tune per tod
158. Horizon fog color harmony pass per preset

### HUD and menus (159-183)
159. Score bug pulse on runs
160. Wicket flash on the score bar
161. FOUR/SIX edge pill on the score bar (not floating over the field)
162. Milestone callout pill (50!, 100!)
163. Required run rate chip when chasing
164. Partnership counter
165. Over-summary card between overs
166. Ball-by-ball mini ticker in the pause page
167. Wagon wheel on the result screen
168. Per-over run graph on the result screen
169. Player of the match card
170. Confetti burst on win
171. Coin flip toss animation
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
191. Share card layout refresh
192. Match summary share image v2
193. High-contrast HUD option
194. Larger text option
195. Reduced-motion option
196. Rotate-screen art polish
197. Battery-saver visual mode
198. Frame-rate adaptive effect scaling
199. iOS PWA splash screen art
200. Final palette consistency audit across all tod presets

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
