# License log (upgrade #197)

Every repo, tool, engine and asset used by Rooftop XI, with its terms.
Update this in the same PR that brings anything new in.

## Engine

| What | License | Notes |
|---|---|---|
| Godot Engine 4.7.2 | MIT | Engine and official export templates. |

## Reviewed repos (from the 2026-12-09 review of Z's 15 repos)

| Repo | License | Verdict | How it is used here |
|---|---|---|---|
| meshoptimizer (zeux) | MIT | Use | Offline gltfpack step on models before import (#83, #142). Tool only, nothing bundled. |
| Effekseer | MIT | Use | Particle effects via its Godot 4 web plugin (#45, #66-73). Check wasm size before adopting (#152). |
| Jolt Physics | MIT | Use | Built into Godot 4.4+ as a physics option; settings toggle (#2, #160). |
| ACE-Step 1.5 | MIT (code) | Use, check terms | Local music generation (#101-107). Confirm weights/output terms before shipping any track (#109). |
| Material Maker | MIT | Use | Offline procedural textures (#61-65, #85-87). Tool only. |
| MCP for Blender | GPL v3 (tool) | Maybe | Drives Blender for asset work (#81-82, #88-89). GPL covers the tool; never bundle its code in the game (#187). Exported models are unaffected. |
| Claude Code Game Studios | MIT | Mine for ideas | QA gates, design docs, playtest checklists (#40, #181-185). No code imported. |
| Recast Navigation | zlib | Built in | Ships inside Godot's NavigationServer (#21, #26, #37, #39, #196). Nothing to install. |
| ozz-animation | MIT | Later | Only if built-in animation blending is measured too slow (#95, #200). |
| FastNoise2 | MIT | Later | Only after a measured need (#200). |
| Terrain3D | MIT | Skip | No web need on a rooftop (#199). |
| godot_voxel (Voxel Tools) | MIT | Skip | No web support (#199). |
| The Forge | Custom (evaluation) | Skip | No web target; would mean leaving Godot (#198). |
| Unreal Engine Skills | MIT | Skip | Unreal-only (#198). |
| NVIDIA Audio2Face-3D | NVIDIA license | Skip | GPU talking heads, too heavy for web (#96). |

## Game assets

| What | Source | Status |
|---|---|---|
| Rooftop XI NYC Environment Pack | Ironzee, user-supplied | Original art. 14 GLBs and two 4K plates. Archive and source checksums documented in `docs/nyc_environment/`. |
| Game code and scenes | Written for this project | Original, ours |
| character/rooftop-char.glb | Z's art via AI image-to-3D + Blender scripts in character/ | Ours; re-verify if regenerated |
| sounds/*.wav | Created for this project | Ours |
| art/menu_bg_*.jpg | Created for this project | Ours |
| fonts/ | Bundled fonts | Verify per-font license before release |
| Z's mockups and art sheets | Z | His, the target look |
| b133 rigged players and flame bat | Ironzee, user-supplied; rigged with Mixamo | Runtime meshes used in Rooftop XI. Untouched originals are preserved privately. The game uses Rooftop XI cricket choreography on the Mixamo skeletons. |
| story/data/raw/*.json | Cricsheet ball-by-ball records (https://cricsheet.org/) | [ODC-BY 1.0](https://opendatacommons.org/licenses/by/1-0/) (JSON), attribution required; [raw data notice](story/data/raw/NOTICE.md) |

## Rooftop audio replacement

| Files | Recording | Terms and edits |
|---|---|---|
| `sounds/ambient.ogg` | [Calm Loop](https://opengameart.org/content/calm-loop), wipics | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Level adjusted, mono Vorbis, crossfaded loop seam. |
| `sounds/bounce.ogg` | [Cricket (Sport)](https://freesound.org/people/OroborosNZ/sounds/141249/), OroborosNZ on freesound.org | CC0 1.0. Isolated cricket-nets pitch contact, filtered and encoded as mono Vorbis. |
| `sounds/bat_crack.ogg`, `sounds/bat_thwack.ogg`, `sounds/bat_thud.ogg`, `sounds/edge_tick.ogg` | [Cricket ball bouncing on a bat](https://freesound.org/people/GH0STY_XD/sounds/594342/), GH0STY_XD on freesound.org | CC0 1.0. Real taps with a 135 g match ball on English willow. The three bat-face grades use the same source contact at 22.677 s in the HQ preview. The edge uses a shorter tap at 12.276 s. Trimmed, graded with EQ and gain, given an original synthetic room reflection, and encoded as mono Vorbis. |

## Beach Cricket fitted players

The new player bodies, heads, hairstyles and equipment in `character/beach/` are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The 20 supplied GLBs match the [upstream asset ledger and tree](https://github.com/mohitkale/cricket97-and-2027/blob/1a83ee7c0072afe463e3f7001f32090b12a15da4/ASSETS.md): Grab3D bases, Quaternius skeleton and library motion, MakeHuman heads and hair, Grab3D cap, and equipment and additional motion authored by the upstream contributors. This build fits the meshes to Rooftop XI's rig and keeps Rooftop XI's clips and gameplay. It does not ship the supplied Three.js assembly code or separate animation files. The [package attribution](character/beach/PLAYER-LICENSE.txt), [upstream MIT notice](character/beach/UPSTREAM-MIT.txt), [asset audit and rebuild steps](tools/player_art/README.md), and [Bungee OFL notice](character/beach/BUNGEE-OFL.txt) are preserved.

The follow-up 18 companion GLBs are verified de-compressed equivalents of the earlier CC0 inputs. The four 4K Blender masters retain those bodies and add baked color and normal artwork by Ironzee, made with Blender AI on the CC0 base and provided for use in Rooftop XI. The original masters and full baked maps are not redistributed. The game uses only compact, neutral derivatives of Ironzee's fabric and surface detail over Rooftop XI's own kit colors and on-the-fly numbering. See the accompanying audits in `tools/player_art/`.

## Ironzee Rooftop XI Asset Pack

Ironzee created and supplied the 27-piece Rooftop XI Asset Pack for this game. The compact mesh derivatives are credited to Ironzee. They are used for scenery, sidelines gear, spectator portraits/poses, and the neighboring-rooftop kite duel, not as a replacement for the on-field rig or collision meshes. The master GLBs are not redistributed. [Per-file provenance and rebuild steps](tools/rooftop_art/README.md).
