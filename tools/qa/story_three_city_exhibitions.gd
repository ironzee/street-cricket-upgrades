extends SceneTree
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const KOLKATA := "wi-eng-2016-kolkata-final"
const DATA := [
	["exhibition-id-boise", [170.09,157.69], 128,4,102,151,"golden","Orvel","Yevric","Varkel",178,"Foothill Comets vs Cinder Swifts", "COM"],
	["exhibition-il-chicago", [637.94,226.78], 155,7,114,167,"night","Sovrix","Rellun","Vezlan",183,"Lakefront Foundry vs Prism Foxes", "FND"],
	["exhibition-ga-atlanta", [714.97,405.12], 139,6,108,156,"sunset","Bavrik","Temzel","Jorvix",188,"Peachline Arrows vs Ember Cranes", "ARR"],
]
var m: Node
var map: Control
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func press(text: String) -> bool:
	for node in m.story.btn_row.get_children():
		if node.text == text and not node.is_queued_for_deletion():
			node.pressed.emit()
			return true
	return false

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--out="): continue
		for i in range(2): await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))

func finish(score: int, added: int) -> void:
	m.runs = score
	m.balls = 119
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(added, false, "single" if added else "dot")
	for i in range(150):
		if m.story.settled: return
		await process_frame

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	var campaign = map._campaign
	var visual := "--visual-only" in OS.get_cmdline_user_args()
	ck(campaign.route_length() >= 13 and map._pins.keys().slice(7,10) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One interleaved route: the three city additions and World Cup stages are preserved")
	for id in map._venue_marker_ids:
		ck((is_instance_valid(map._tour_index) or map._atlas.has_node("CityLabel_" + id)), "Every city caption has room without covering another pin: " + id)
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and map._action.disabled and campaign.level_number(id) == i + 11 and map._levels[id].map.pin == d[1] and map._pins[id].position + Vector2(25,23) == map._display_marker_center(map._levels[id]), "Locked preview and verified city-only position: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11], "Fictional card has no venue claim: " + id)
	for i in range(1,10):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing global level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "World Cup gate prevents skipping Kolkata")
	ck(campaign.record_result({"scenario_id":KOLKATA,"outcome":"win"}) and campaign.coin_balance() == 1468, "Clearing Level 10 unlocks only Boise and preserves total 1468")
	m.ui.open_story_map({"scenario_id":KOLKATA,"outcome":"win"}, true)
	ck(map._chapter == T20 and map._current == KOLKATA and not map._atlas.visible, "Kolkata returns to tournaments; city stops are only on the atlas")
	map._tabs[TOUR].pressed.emit()
	var total := 1468
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(not map._action.disabled and campaign.first_clear_coins(id) == d[10], "Chase unlocks in sequence with expected payout: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 11))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		await shot("story-exhibition-%d-intro-844" % (i + 11))
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if i == 0:
			m.balls = 108
			ck(m.story.active_participants().bowler == "Yezzin", "Boise rotates the invented middle-over bowler")
			m.balls = 114
			ck(m.story.active_participants().bowler == "Orvax", "Boise rotates the invented final-over bowler")
		elif i == 2:
			m.balls = 114
			ck(m.story.active_participants().bowler == "Calvren", "Atlanta rotates the invented final-over bowler")
		if visual:
			m.story.abort()
			campaign.record_result({"scenario_id":id,"outcome":"win"})
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			if i == 0:
				await finish(int(d[5]) - 1, 0)
				ck(m.story.result_saved and campaign.coin_balance() == total and not campaign.is_unlocked(DATA[1][0]) and press("RETRY"), "Boise tie pays nothing and leaves Chicago locked")
				await process_frame
			await finish(int(d[5]) - 1, 1)
			total += d[10]
			ck(m.story.result_saved and campaign.coin_balance() == total and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text and press("MAP"), "Actual win pays once and omits fictional historical finish: " + id)
		ck(map._chapter == TOUR and map._current == id and map._atlas.visible, "Result returns to the corresponding U.S. city card: " + id)
	ck(campaign.coin_balance() == 2017, "All 13 first clears total 2017 coins")
	print("THREE CITY EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
