extends SceneTree
var m: Node
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func ck(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)
func press(label: String) -> bool:
	for b in m.story.btn_row.get_children():
		if b.text == label:
			b.pressed.emit()
			return true
	return false
func hashes() -> Dictionary:
	var state := {}
	for file in DirAccess.get_files_at("user://"):
		state[file] = FileAccess.get_sha256("user://" + file)
	return state
func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			for i in range(4): await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))
func ball(runs: int, wicket: bool = false) -> void:
	m.cur_wide = false
	m.cur_noball = false
	m.running_extra = ""
	m.trial_live = false
	m.contacted = runs >= 4
	m.end_ball(runs, wicket, "BOWLED" if wicket else "runs")
	m.next_ball()
func finish() -> void:
	for _i in range(130):
		if m.story.settled: return
		if m.state == m.RESULT and m.story.settle_t > 0: m.story.settle_t = 1.61
		await process_frame
func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	await process_frame
	m.meta.start_tournament(false)
	var state := hashes()
	var cup: Dictionary = m.meta.tournament_preview()
	var normal: Array = [m.TOTAL_BALLS, m.TOTAL_WICKETS]
	for spec in [["C",95,0,108,113,125],["E",239,5,270,261,286],["F-35",141,7,210,222,260],["F-41",161,8,246,222,260],["D",211,0,222,230,237],["SF1",196,5,270,218,287]]:
		var k: String = spec[0]
		m.ui.open_tournament_history()
		var history_rows: Node = m.ui.screens["tournament_history"].get_node("stage/OfficialFixtures").get_child(0)
		var replay_buttons := []
		for row in history_rows.get_children():
			if row is HBoxContainer: replay_buttons.append_array(row.get_children())
		var key_index: int = ["C", "E", "F-35", "F-41", "D", "SF1"].find(k)
		ck(replay_buttons.size() == 6, "five missing fixtures have six replay buttons, including two SA starts")
		replay_buttons[key_index].pressed.emit()
		ck(not m.story.credit_row.visible and m.story.credit_row.get_child_count() == 0 and "Recorded attempts" not in m.story.card_body.text, k + " replay intro does not inherit Story credits or attempt counters")
		if k == "F-41":
			await process_frame
			var body: ScrollContainer = m.story.card_body.get_parent()
			ck("Mirpur, Mirpur" not in m.story.card_sub.text and not body.get_v_scroll_bar().visible and "coins stay unchanged" in m.story.card_body.text, "compact intro reads in full without doubled venue or scrolling")
			await shot("rxi-auth-odi-intro-compact")
		ck(m.story.is_authentic_replay() and "simulated and unnamed" in m.story.card_body.text and press("PLAY"), k + " playable from official bracket")
		ck([m.runs,m.wickets,m.balls,m.flow.chase_target,m.TOTAL_BALLS,m.TOTAL_WICKETS] == [spec[1],spec[2],spec[3],spec[4],300,10], k + " source checkpoint and regulation deadline")
		ck(not m.ui.shield_s.visible and not m.ui.banner.visible and not m.ui.oc_pill.visible and not m.ui.bnd_pill.visible, k + " no fictional shield or stale callout at entry")
		ck(not m.story.is_simulated_over(spec[5]-1) and m.story.is_simulated_over(spec[5]), k + " uncredited tail begins at exact historical delivery")
		ck(m.story.bowler_index(spec[5]) == m.match_card.bowl_names.size()-1 and m.match_card.bowl_names[-1] == "Simulated" and m.match_card.bowl_names[m.story.bowler_index(spec[5]-1)] != "Simulated", k + " no real bowler receives invented deliveries")
		if k == "F-35":
			m.field_bark.show()
			m.spawn_call(m.keeper, "MINE!")
			await shot("rxi-auth-odi-sa-35")
			for _i in range(3): ball(0,true)
			await finish()
			var visible_callouts := get_nodes_in_group("field_callout_3d").filter(func(node): return node.visible)
			ck(not m.field_bark.visible and visible_callouts.is_empty(), "legacy field bark and 3D field calls hidden at result")
			ck("New Zealand won by 49 runs" in m.story.card_body.text and "141/10" in m.story.card_body.text and not m.story.result_saved and m.story.last_result.outcome == "loss", "your replay result and unchanged official result remain distinct")
			m.story._save_result()
			ck(not m.story.result_saved and hashes() == state and not m.story.credit_row.visible, "replay result cannot write through regular Story settlement or show source links")
			await process_frame
			await process_frame
			var viewport := root.get_visible_rect()
			ck(viewport.encloses(m.story.panel.get_global_rect()), "replay result panel fits viewport after deferred credits-card layout")
			await shot("rxi-auth-odi-sa-result")
			ck(press("RETRY") and m.runs == 141 and m.wickets == 7 and m.balls == 210, "retry restores the exact source checkpoint")
			for _i in range(13): ball(6)
			ball(3)
			await finish()
			ck(m.story.last_result.outcome == "win" and "New Zealand won by 49 runs" in m.story.card_body.text and press("BRACKET"), "counterfactual SA win does not rewrite the record")
			ck(m.ui.cur_screen == "tournament_history" and not m.story.is_authentic_replay(), "official bracket is the result return route")
		else:
			if k == "F-41":
				await shot("rxi-auth-odi-sa-41")
				for _i in range(54): ball(0)
				await finish()
				ck(m.balls == 300 and m.wickets == 8 and int(m.match_card.figures[-1].b) == 40 and "after the recorded finish was simulated" in m.story.card_body.text and press("RETRY"), "42-44 recorded prefix, 40 neutral deliveries, ends exactly at ODI cap")
			m._on_pause()
			await process_frame
			ck(m.ui.story_pause_exit.text == "BRACKET", k + " pause names history return")
			m.ui._exit_pause_menu()
			ck(m.ui.cur_screen == "tournament_history" and not m.story.is_active(), k + " pause exit restores record screen without settlement")
		ck([m.TOTAL_BALLS,m.TOTAL_WICKETS] == normal, k + " restores original rules")
	ck(hashes() == state and m.meta.tournament_preview() == cup and m.ui.story_map._campaign.coin_balance() == 0, "no write to saves, coins or Cup across replay outcomes and exits")
	m.ui.open_story_map()
	ck(m.story.start("usa-pak-2024-dallas") and not m.story.is_authentic_replay() and m.story.credit_row.visible and m.story.credit_row.get_child_count() == 4, "ordinary Story still opens its credited intro after replay")
	ck(press("PLAY") and m.ui.story_map._campaign.level_stats("usa-pak-2024-dallas").attempts == 1, "ordinary Story retains attempt-at-Play contract after replay")
	m._on_pause()
	await process_frame
	ck(m.ui.story_pause_exit.text == "MAP", "ordinary Story pause still points to Map")
	m.ui._exit_pause_menu()
	var after_story := hashes()
	m.ui.open_tournament()
	ck(m.story.start_bonus("defend") and not m.story.credit_row.visible and press("PLAY"), "fictional drill switches back without inheriting replay attribution")
	m._on_pause()
	await process_frame
	ck(m.ui.story_pause_exit.text == "CHALLENGES", "fictional drill keeps its own pause button")
	m.ui._exit_pause_menu()
	ck(m.ui.cur_screen == "tournament" and hashes() == after_story and m.meta.tournament_preview() == cup, "fictional drill returns to Cup menu and does not write since the earlier Story attempt")
	print("AUTHENTIC ODI REPLAY: %d/%d passed" % [checks-failures,checks]); quit(1 if failures else 0)
