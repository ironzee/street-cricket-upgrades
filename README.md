# Rooftop XI

Street cricket on a city rooftop at sunset, built in Godot 4 and playable in the
browser on a phone. Free, no ads, no accounts.

> **AI agents:** read [AGENTS.md](AGENTS.md) before doing anything. All development goes through GitHub branches and PRs onto `dev`.

## Play

- Live game (GitHub Pages): https://ironzee.github.io/street-cricket/
- Preview build (newest integration branch): https://rooftopxi-a6167cb728e6.surge.sh

Rooftop XI replaced the old game on `main` in December 2026 with the owner's
go. The old game is kept at the tag `old-game-backup` if it is ever needed.

## Where the work is

`main` is the current game. New work lands on numbered `integration-N`
branches and tags first (latest: `integration-30`), gets tested on the Surge
preview link, and only then merges to `main`.

## Build

Requirements: Godot 4.7.2 (Linux/macOS/Windows editor or headless binary) with
the Web export templates installed.

1. Open the project: `godot --path .` (or import `project.godot` in the editor).
2. Generate the Story data pack, then export the Web Release preset:
   `python3 tools/story/build_data_pack.py`
   `godot --headless --path . --export-release "Web Release" out/index.html`
   (create `out/` first; the preset is in `export_presets.cfg`)
3. Patch the export for phones (manifest, icons, safe-area CSS, iOS hints):
   `python3 web/post_export.py out/`
4. Verify the release size with `bash tools/size_check.sh out/`.
5. Serve `out/` over any static host and open `index.html`. A local check:
   `cd out && python3 -m http.server 8080`

Desktop test run (auto-plays a match, headless):

```
godot --headless --path . --quit-after 40000 -- --auto --fast --quit-at-result
```

Screenshots for visual checks (needs a display, e.g. xvfb):

```
mkdir -p /tmp/shots
xvfb-run -a -s "-screen 0 1140x640x24" godot --path . --resolution 1140x640 \
  --quit-after 6000 -- --auto --fast --shots=/tmp/shots --shot-times=6.0,9.0 --tod=sunset
```

Useful flags and URL params: `--tod=day|golden|sunset|dusk|night` (web: `?tod=night`),
`--bat-team=sun|kites|monsoon`, `--banner`, `--perf`, `--bowled-test`,
`--catch-test` (web: `?bowledtest=1`, `?catchtest=1`), `--ui=toss|setup|settings`.

## Branch policy

Work happens on numbered `integration-N` branches and matching tags, never on
`main`. Tags mark published builds; `integration-14` and later are kept as
rollback points. The Surge preview is published only after a build passes the
desktop regression and a web pass, and is checksum-verified after upload.

## Upgrade line (this repo)

This repo is the upgrade duplicate: all 200 upgrades from the numbered list
land here in batches (`batch-N` branches, PRs into `dev`), while the live game
keeps shipping from ironzee/street-cricket. Process docs live in docs/:
design docs (docs/design/), the QA gate (docs/qa-checklist.md), the build-size
baseline (docs/build-size-baseline.md), the changelog (CHANGELOG.md) and the
license log (LICENSES.md).
