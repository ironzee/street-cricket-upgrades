# UI pass (200 tasks) against art/mockups

Target: `art/mockups/` (hero: warm hazy sunset, LOW skyline of mid-rise buildings, clean pitch, chunky readable characters, slim HUD). Work in batches on branches `ui-pass-N`; each batch: regression, screenshot, PR, merge, republish, report. Tick items as they land.

## A. Buildings and skyline (1-45)
1. [x] Mipmaps and anisotropic filter on facade textures (shimmer) (#58)
2. [x] Billboard slabs only light up at sunset/dusk/night (no rainbow blocks by day)
3. [x] Lower the skyline: cap tower height so the horizon reads mid-rise like the hero mockup
4. [parked: skyline rebuild parked by Z, batch-70 wrap] Remove the dense blue-purple glass towers from the camera-facing band
5. [x] (glass retinted teal and ochre) Warm, desaturated facade palette (teal, ochre, cream, terracotta) like the mockup
6. [x] (batch-62, was already in) Fewer, larger window cells
7. [x] (batch-62) Window emission only at dusk and night, soft not flat
8. [x] (batch-61, dishes added) Add water tanks, antennas, satellite dishes on mid-rise roofs
9. [x] (batch-63, was already in: balcony laundry + roof lines) Hanging laundry lines on near buildings
10. [x] (batch-61, was already in) Distant tall tower silhouette with a red beacon
11-45. [partial: most done; haze ticked batch-68; edge darkening HELD - tiled texture risk, no safe version] Per-building variety (rooftop props, balconies, AC units, awnings), haze layering by distance, edge darkening, roof trim, parapet detail, facade dirt/streaks, neon sign shapes, rooftop gardens, billboards as flat signs, tower beacons, traffic glow tuning (tasks detailed when batch starts)

## B. Pitch, roof, props (46-85)
46. [x] (batch-61, was already in) Pitch surface: warm concrete with subtle wear, no tiling visible
47. [x] (cap added) Parapet wall with cap and shadow like the mockup (grey, thick)
48. [x] Potted plants larger and in the foreground corners
49. [x] (batch-61) Wooden stumps with warmer wood, thicker
50. [x] (batch-61) Crease and boundary chalk softer
51-85. [partial: crates, cat, bike batch-62; crowd, pergola shade, string lights verified batch-63] Chairs, laundry, tank, crates, bunting, bikes, cats, grass patch, crowd on neighbouring roofs, rooftop shade structure, string lights

## C. Players and kits (86-140)
86. [partial: hair volume batch-66; per-character styles confirmed] Head and hair: bigger head, hair volume, per-character hair style
87. [x] (batch-63, was already in: KITS table sun/kites/monsoon/six + apply_kit) Four team kits
88. [x] Shoes: chunky sneakers like the mockup
89. [x] (batch-66, baggier trousers) Trousers/shorts shape
90. [x] (batch-63, was already in teen.gd: eye whites + brows) Face: simple eyes, brows
91-140. [partial: stances b66, bat+gloves+tones b67, pads+numbers+caps+celebrations b70; pose polish open] Pose polish, bat model, pads and gloves, caps, skin tones, fielder stances, celebrations, name badges

## D. Lighting and sky (141-175)
141. [deferred: geometry-blocked, hero towers occlude the disc from the batting view; bundle with parked camera/skyline work] Warm sunset gradient with large soft sun disc in view like the hero
142. [x] (batch-67, fresnel rim in palette shader) Sun-side rim light on characters
143. [x] (batch-62, was already in) Softer long shadows, lower contrast
144. [x] (batch-61) Atmospheric haze tinted orange toward the horizon
145. [x] Sky clouds (thin, warm)
146-175. [partial: nearly all done; light shafts added batch-69] Time-of-day presets, bloom, color grading, ambient tint, light shafts, lamp glow

## E. HUD (176-200)
176. [x] (batch-64) Score bar: dark teal pill with team name, big score, overs
177. [x] (batch-64, LIVE pill; ping badge not done) LIVE pill and player count top right
178. [x] (batch-70, (YOU) marker kept) Player list with avatars top left
179. [x] (label added) Shot timing bar: PERFECT! callout above bar, label SHOT TIMING under it
180. [x] Hide the left debug-style buttons behind a menu
181-200. [partial: fonts, setup page, pause/result done batch-69; safe areas code-verified batch-70 (env() inset probe + ui_root offset + viewport-fit=cover), needs phone check] Fonts, spacing, safe areas on iPhone, team select, match setup pages

## Z gameplay items (added 2026-12-09, phonemsg-01M9F27M4F5ESEFJWQ1W54DJRZ)
- [x] G1 fielders run (not glide) when chasing - batch-60
- [x] G2 score matches actual ball travel - batch-60


## Pass status (wrapped at batch-70, 2026-12-10)
27 of 35 checklist lines fully ticked across batches 1-70. 6 lines partial with named residuals
(pose polish taste-level; safe areas code-verified, phone check pending; light shafts done, residual
grading is taste-level; prop/crowd shading mostly ticked). Held: A11-45 edge darkening (tiled texture
risk). Parked by Z: A4 blue bands, skyline rebuild + camera tilt-up (covers line 4), D141 sun disc
deferred geometry-blocked until camera moves. Live: batch-70 on https://rooftopxi-200-eb1ad210.surge.sh
