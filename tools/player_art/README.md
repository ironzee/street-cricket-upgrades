# Beach Cricket player art conversion

The input GLBs are matched by Git object SHA to upstream commit `1a83ee7c0072afe463e3f7001f32090b12a15da4`. See `source-assets.tsv` and the [pinned license ledger](https://github.com/mohitkale/cricket97-and-2027/blob/1a83ee7c0072afe463e3f7001f32090b12a15da4/ASSETS.md). The supplied filenames are aliases. The game uses mesh derivatives only; the input animation clips are not played or shipped. No Three.js application code is shipped. The supplied and upstream notices are in `character/beach/`.

In a scratch directory, put the 20 GLBs under `input/` using the first column names in the TSV. Copy `decode.mjs` there. Install the offline decoder (`npm install --no-save @gltf-transform/core@4.5.1 @gltf-transform/extensions@4.5.1 meshoptimizer@0.25.0`) and run `node decode.mjs input`. Then run `python /path/to/repo/tools/player_art/build.py /path/to/repo/character/beach` with NumPy and Pillow installed. The conversion applies source inverse binds and quantization transforms, folds and remaps the existing weights to Rooftop XI joints, and writes quantized gzip render meshes and reduced head textures. Runtime never loads the source Meshopt GLBs. The jersey atlas uses the bundled Bungee font under SIL OFL 1.1.

`tools/qa/player_pose_parity.gd` compares the authored animation poses and contact geometry against a baseline checkout: run the same script against both worktrees and compare the `POSE_SHA` lines. Also run the native match trace across fresh profiles and visually inspect both kits, keeper, bat and running in a web or native build.

## Follow-up packs

`companion-audit.tsv` covers all 18 Blender-friendly companion GLBs. `compare-companion.mjs` matches their decoded accessors, materials' mesh slots, images, transforms, joints and animation channels against the originals. These are de-compressed equivalents, so the smaller files already in the pipeline remain the sources.

`master-audit.tsv` records the four 4K Blender masters. The bodies use the lightweight `body_lod0` positions and the same joint names, with duplicated UV vertices for texture baking, not extra sculpted detail. Ironzee made the new color and normal maps with Blender AI on the CC0 models and supplied them for this upgrade. Raw 4K files and full-color maps are not shipped.

To regenerate the small detail masks, copy `extract_master.mjs` to the scratch directory with the npm dependencies above. Run `node extract_master.mjs /path/to/masters /tmp/master-dumps` followed by `python /path/to/repo/tools/player_art/kit_detail.py /tmp/master-dumps /path/to/repo/character/beach`. The Python step uses NumPy, Pillow and SciPy. It projects the color and normal detail onto front/back torso tiles, removes the original shading/color bias and the baked ink zones, then writes 320 × 256 detail tiles per source view into two WebP atlases. The player shader layers them under the live jersey number and multiplies the existing team color rather than replacing it. Original in-game procedural fabric, stitching and side panels add close-up detail around the reprojected maps.

## Ironzee Mixamo players (b133)

The four full-quality originals belong in the separately authorized private archive, never in this public working tree. In a scratch Godot 4.7.2 project with the three FBX files, flame-bat GLB and `export_mixamo.gd`, run `godot --headless --import --quit`, then `godot --headless -s export_mixamo.gd`. Run `python tools/player_art/normalize_mixamo.py /path/to/scratch character/mixamo` from the public working copy. The decoder does not change triangle counts or atlas pixels. Commit the runtime GLBs and the matching images Godot extracted losslessly from them, together with their `.import` files. The embedded source choreography is preserved for reference and not played by the game. Its equivalent cricket motion is read one way from the existing game pose.

The right-hand bone stores the supplied flame-bat transform in normalized local units. `scripts/mixamo_players.gd` solves the visible hands and the held-ball display without feeding any values back to the old blade, hand markers or game clocks. Bench models and officials are unchanged. Only kit-region vertices combined with cloth hues are eligible for tinting. The old on-field art is always available via the project setting `rooftop_xi/rigged_players`, `--legacy-players` on desktop or `?players=legacy` on web.

Proof capture: `godot --audio-driver Dummy --resolution 1056x594 --path . -s res://tools/qa/b133_models.gd -- --proof=/tmp/b133-proof`. The proof script chooses close inspection angles outside the normal game camera and exercises the original hand, impact and keeper routines.

For b134's bowler forearm and keeper pad tint, from the repository root run
`python3 tools/player_art/b134_kit_masks.py` on the normalized files. It only
updates per-vertex region weights. The material preserves texture resolution.
`tools/qa/b134_motion.gd` samples the existing touch and chase mechanics with
the Mixamo render rig. `--proof=/path` writes close-up proof frames when run
with a display.

### Orthodox v2 animation-only retarget

Run `python tools/player_art/extract_orthodox_anims.py /path/to/Orthodox-Batsman-v2.glb` (NumPy and SciPy), then `godot --headless --path . --script tools/player_art/bake_orthodox_address.gd`. The clip reader selects only the named stance and straight drive. It reads the joint and bat-attachment animation channels and writes quantized 60 Hz pose data. Nothing from the source meshes, skin, materials, textures, or image buffers is written to the game. Keep the supplied GLB outside the Godot project. The ready transition bake stores only target-rig arm rotations, grip poses and elbow guides. Do not replace the current batter model or bat.
