# Build size baseline (upgrade #141)

Measured 2026-12-09 on the `dev` branch export (Godot 4.7.2, Web preset,
`--export-release`, after `web/post_export.py`). This is the "before" picture
every performance upgrade is measured against.

## out/ breakdown

| File | Bytes | What it is |
|---|---|---|
| index.wasm | 39,514,754 | The Godot engine itself (release, no threads) |
| index.pck | 1,970,216 | All game code, scenes, sounds, art, character model |
| index.js | 279,815 | Engine JS loader |
| icons + html + worklets + inject.js | ~75,000 | Shell, PWA icons, audio worklets |
| **Total** | **~41.9 MB** | |

## What this tells us

- The engine (wasm) is ~94% of the build. Game content is under 2 MB.
- Asset-side wins (meshoptimizer #142-144, texture caps #147, audio trim #149)
  keep the pck lean but cannot move the total much.
- The only big lever on the total is a custom export template with unused
  modules stripped (#148, L effort). That is the only item that can cut the
  wasm itself.
- Budget rule going forward: the pck must stay under 3 MB and the total under
  45 MB. A build that breaks the budget fails the QA gate (#182, #159).

## Source asset inventory (what feeds the pck)

- character/rooftop-char.glb - 1.7 MB source model (candidate for gltfpack #83/#142)
- sounds/*.wav - 836 K of wavs (candidates for OGG trim #149)
- art/*.jpg - 84 K menu backgrounds
- fonts/ - 260 K
