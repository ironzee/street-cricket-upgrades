extends SceneTree
## Regression for title spacing and Match > Pause > Menu > Bowling Challenge.
var m: Node
var failures := 0
var proof_dir := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok: failures += 1

func button(scope: Node, caption: String, property := "text") -> Control:
	for c in scope.get_children():
		if c is Control and property in c and c.get(property) == caption and c.has_signal("pressed"):
			return c
		var child := button(c, caption, property)
		if child != null: return child
	return null

func capture(name: String) -> void:
	if proof_dir.is_empty() or DisplayServer.get_name() == "headless": return
	RenderingServer.force_draw(true)
	var img := root.get_texture().get_image()
	check(img.save_png(proof_dir.path_join(name + ".png")) == OK, "Saved " + name)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof-dir="): proof_dir = arg.trim_prefix("--proof-dir=")
	if not proof_dir.is_empty(): DirAccess.make_dir_recursive_absolute(proof_dir)
	RenderingServer.render_loop_enabled = false
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.bowl.set_process(false)
	m.head_look.set_process(false)
	m.meta.hints_seen = true
	m.meta.trial_ball = false
	m.force_calm_weather = true
	await process_frame
	await process_frame
	var title: Control = m.ui.screens["title"]
	var daily: Control = m.ui.daily_btn
	var today: Control = m.ui.daily_badge
	var trainer := button(title, "SHOT TRAINER")
	var ambient: Control = m.ui.amb_btn
	var backdrop: Control = m.ui.art_btn
	var peers := [ambient, daily, today, trainer, backdrop, m.ui.story_entry]
	for i in range(peers.size()):
		for j in range(i + 1, peers.size()):
			check(not peers[i].get_global_rect().intersects(peers[j].get_global_rect()), "%s clear of %s" % [peers[i].text, peers[j].text])
	capture("title-daily-today")
	m.flow.force_defaults()
	m.flow.launch_match()
	m.runs = 27
	m.wickets = 2
	m.balls = 9
	m.flow.chasing = true
	m.flow.chase_target = 35
	m.update_score_hud()
	await process_frame
	await process_frame
	var side_menu := button(m.ui.get_node("top_l"), "MENU")
	side_menu.pressed.emit()
	m.ui.over_card(1, ["4", "6", "0", "1", "2", "W"])
	m.ui.boundary_pill("FOUR")
	m.flow.set_free_hit(true)
	m.show_timing("LAST MATCH ONLY")
	await process_frame
	check(m.ui.score_pill.is_visible_in_tree() and m.ui.s_score.text == "27/2" and side_menu.text == "CLOSE", "Abandoned match really had score and an open side panel")
	m._on_pause()
	m.ui.story_pause_exit.pressed.emit()
	await process_frame
	await process_frame
	check(m.ui.cur_screen == "lobby" and not m.ui.score_pill.is_visible_in_tree() and not side_menu.is_visible_in_tree(), "Pause > Menu hides match HUD in lobby")
	check(side_menu.text == "MENU" and not m.ui.oc_pill.visible and not m.ui.bnd_pill.visible and not m.flow.fh_lbl.visible and m.hud_timing.text.is_empty(), "Old options, over, boundary, free-hit, and feedback state cleared")
	button(m.ui.screens["lobby"], "back", "icon").pressed.emit()
	await process_frame
	await process_frame
	check(m.ui.cur_screen == "title", "Lobby Back returns to title")
	button(title, "BOWL: 3 STUMPS").pressed.emit()
	await process_frame
	await process_frame
	check(m.bowl.active and m.bowl.challenge and m.ui.challenge_pill.is_visible_in_tree() and m.ui.challenge_pill.text.contains("STUMPS 0/3") and m.chase_ticker.modulate.a == 0.0, "Challenge starts with its own fresh tally")
	check(not m.ui.score_pill.is_visible_in_tree() and not side_menu.is_visible_in_tree(), "Challenge shows neither the old match score nor the old side panel")
	check(m.ui.bowl_group.is_visible_in_tree() and m.ui.bowl_release.is_visible_in_tree() and m.ui.pause_btn.is_visible_in_tree(), "Challenge retains bowling and pause controls")
	m.ui.banner.hide()
	capture("bowling-challenge-clean-hud")
	m._on_pause()
	await process_frame
	await process_frame
	check(m.pause_score.text.contains("STUMPS 0/3") and not m.pause_overs.is_visible_in_tree(), "Challenge pause also shows its own tally, never the old over strip")
	m.ui.story_pause_exit.pressed.emit()
	await process_frame
	m.flow.force_defaults()
	m.flow.launch_match()
	await process_frame
	await process_frame
	check(m.ui.score_pill.is_visible_in_tree() and m.ui.s_score.text == "0/0" and side_menu.is_visible_in_tree() and side_menu.text == "MENU", "A new match gets a fresh score and closed side menu")
	m.queue_free()
	await process_frame
	await process_frame
	print("MENU CHALLENGE HUD FAILURES ", failures)
	quit(1 if failures else 0)
