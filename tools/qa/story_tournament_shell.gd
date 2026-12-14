extends SceneTree
var failures := 0
var checks := 0
const Main := preload("res://scenes/main.tscn")
func _initialize() -> void:
	run.call_deferred()
func ck(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL " + label)
func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--out="): continue
		for i in range(8): await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))
func run() -> void:
	var m := Main.instantiate()
	root.add_child(m)
	m.fast = true
	await process_frame
	m.ui.pick_team("six")
	m.ui.open_tournament()
	ck(m.ui.cur_screen == "tournament" and m.ui.tourn_primary.text == "START CUP" and not m.meta.tourn.on, "bracket opens without starting or resetting a cup")
	m.ui.tourn_primary.pressed.emit()
	# Seed the exact reported fixture, independent of presentation RNG.
	m.meta.tourn.opp = "kite"
	m.meta.tourn.semi_opp = "kite"
	m.meta.tourn.other = "mon"
	m.meta.tourn.other2 = "sun"
	m.meta.save_all()
	m.ui.refresh_tournament_bracket()
	var first: Dictionary = m.meta.tournament_preview()
	ck(first.running and first.round == 0 and m.ui.tourn_primary.text == "PLAY SEMIFINAL" and first.team != first.semi, "start saves a four-team bracket for the selected team")
	ck(first.semi != first.other and first.semi != first.other2 and first.other != first.other2, "draw contains each team exactly once")
	await shot("rxi-tournament-semi")
	m.ui.goto("title")
	m.ui.pick_team("mon")
	m.meta.save_all()
	m.meta.load_all()
	m.ui.open_tournament()
	ck(m.meta.tournament_preview() == first, "reopen and load do not reroll an active bracket")
	m.flow.force_defaults(true)
	m.flow.launch_match()
	m.meta.on_match_end(true, false)
	ck(m.meta.tournament_preview() == first, "ordinary match does not advance the open cup")
	m.ui.open_tournament()
	m.ui.tourn_primary.pressed.emit()
	ck(m.meta.tournament_playing and m.ui.cur_screen == "" and m.flow.mode == "match", "explicit bracket button launches its match")
	m.ui.sync_scoreboard(true)
	ck(m.ui.s_team.text == "SIX" and m.ui.shield_s.kind == "six" and m.bat_team == "six" and m.field_team == m.meta.kit_id(first.semi), "resumed Cup uses frozen Sixappeal fixture despite title Monsoon selection")
	m._on_pause()
	ck("SIXAPPEAL" in m.pause_score.text, "Cup pause uses fixture identity")
	m._on_pause()
	m.bowl.start(31, "chase")
	m.ui.sync_scoreboard(true)
	ck(m.ui.s_team.text == "KITE" and m.ui.shield_s.kind == "kite" and "MIDNIGHT KITES" in m.chase_ticker.text, "Cup bowling shows the actual batting opposition")
	m.bowl.abort_if_stuck()
	m.runs = 30
	m.balls = 18
	m.target = 31
	m.ai_runs = 20
	m.ai_balls = 18
	m.finish_match()
	for _i in range(3): await process_frame
	ck("SIXAPPEAL" in m.result_lines.text and "MIDNIGHT KITES" in m.result_lines.text and not "Sun Chasers" in m.result_lines.text and m.ui.result_primary.text == "BRACKET", "actual Cup result names fixture teams and offers bracket")
	await shot("rxi-tournament-result")
	m.ui.result_primary.pressed.emit()
	m.meta.load_all()
	await process_frame
	ck(m.flow.cup_match.is_empty() and m.bat_team == "monsoon" and m.field_team == "kites" and m.ui.shield_s.kind == "mon", "bracket exit restores ordinary team kits and badge")
	ck(m.ui.cur_screen == "tournament" and m.state == m.FLOWMENU, "post-match bracket remains open in the menu state")
	var final: Dictionary = m.meta.tournament_preview()
	ck(final.running and final.round == 1 and final.semi == first.semi and final.final in [first.other,first.other2] and m.ui.tourn_primary.text == "PLAY FINAL", "semi win persists final opponent and the original bracket")
	await shot("rxi-tournament-final")
	m.flow.force_defaults(true)
	m.flow.launch_match()
	m.ui.sync_scoreboard(true)
	ck(m.ui.s_team.text == "MON" and m.bat_team == "monsoon" and m.field_team == "kites" and not m.meta.tournament_playing, "next friendly uses ordinary presentation and cannot advance Cup")
	m.ui.open_tournament()
	m.ui.tourn_primary.pressed.emit()
	m.meta.on_match_end(true, false)
	m.meta.load_all()
	m.ui.open_tournament()
	ck("Champion:" in m.ui.tourn_summary.text and m.meta.tournament_preview().result == "champion", "champion displays after save/reload")
	m.meta.tourn = {"on":true,"round":1,"opp":"kite","other":"kite","other2":"mon"}
	m.ui.open_tournament()
	ck(m.ui.tourn_primary.text == "PLAY FINAL" and "TBD" in m.ui.tourn_rows[0].text and m.meta.tournament_preview().final == "kite", "legacy final resumes without inventing the other semifinalist")
	print("TOURNAMENT SHELL: %d/%d passed" % [checks-failures,checks])
	quit(1 if failures else 0)
