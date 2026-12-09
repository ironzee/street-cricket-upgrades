# Batch 44 - tournament mode

- #165: meta owns the bracket (tourn: on/round/opp/other/other2, saved in the tournament cfg section). flow.launch_match applies bracket kits via a KIT_IDS map (sun/six/monsoon/kites). meta.tournament_match_end advances: loss knocks you out, semi win sets the final against a decided other-semi winner, final win crowns champions. A "six" kit (crimson) was added so all four teams have colors.
QA: headless regression to a result (a null-meta guard fixed), web export + post_export + size_check (39.98MB, pck 1.92MB), title screenshot verified.
