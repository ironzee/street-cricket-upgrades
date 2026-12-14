# Numbered Story Play campaign

Dallas is Level 1. The long-term route can reach Level 200. Those are player-facing levels, not the work task numbers. Only connected, approved content should appear. Do not reserve gaps for hypothetical real matches.

## Manifest and save seam

The tournament data owner supplies the canonical `story/manifest.json`; do not invent a second route or use display order as identity. Its v1 `chapters[].levels[]` entries have a stable `id` and a globally unique integer `campaign_level` starting at 1. Keep existing IDs and numbers when adding content. Future matches may explicitly use `tie_clears: true` if a tie satisfies their objective. Dallas counts a tie already. Level 1 must be `usa-pak-2024-dallas` in `us-tour`. Numbering errors do not create playable placeholders. The old Dallas-only manifest can omit the already pinned Level 1 number during rollout.

The progress model reads the current `user://story_play_v1.cfg`, including its `passed` and `outcomes` sections keyed by scenario ID. It writes no wallet balance or equipment grants. A loss changes the last result but does not remove a previous clear. A quit or unknown/locked ID changes nothing. Sequential clears unlock the next available verified level across chapters. A future map and chapter picker can use this one model without changing stored IDs.

The UI in this slice only exposes and labels Dallas. Chapter selection, later markers, reward display and first-clear currency integration are separate work. Choose one award owner, using the existing approved economy path; do not give coins from both map return and result screen.
