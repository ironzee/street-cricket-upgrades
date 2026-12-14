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
	m.ui.open_tournament()
	ck(m.ui.cur_screen == "tournament" and m.ui.tourn_primary.text == "START CUP" and not m.meta.tourn.on, "bracket opens without starting or resetting a cup")
	m.ui.tourn_primary.pressed.emit()
	var first: Dictionary = m.meta.tournament_preview()
	ck(first.running and first.round == 0 and m.ui.tourn_primary.text == "PLAY SEMIFINAL" and first.team != first.semi, "start saves a four-team bracket for the selected team")
	ck(first.semi != first.other and first.semi != first.other2 and first.other != first.other2, "draw contains each team exactly once")
	await shot("rxi-tournament-semi")
	m.ui.goto("title")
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
	m.meta.on_match_end(true, false)
	m.meta.load_all()
	m.ui.open_tournament()
	await process_frame
	ck(m.ui.cur_screen == "tournament" and m.state == m.FLOWMENU, "post-match bracket remains open in the menu state")
	var final: Dictionary = m.meta.tournament_preview()
	ck(final.running and final.round == 1 and final.semi == first.semi and final.final in [first.other,first.other2] and m.ui.tourn_primary.text == "PLAY FINAL", "semi win persists final opponent and the original bracket")
	await shot("rxi-tournament-final")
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
