extends SceneTree
const TOUR := "us-tour"
const BOSTON := "exhibition-ma-boston"
const DATA := [
	["exhibition-az-phoenix", [197.24,399.76],110,4,96,140,"day","Osvak","Zelvik","Darvix",202,"Sunspoke Rooks vs Cobalt Skimmers","ROK","Daylight"],
	["exhibition-mo-kansas-city", [522.81,295.69],171,9,114,178,"night","Urvex","Sovrik","Selvor",207,"Crosswind Weavers vs Indigo Sails","WEV","Night"],
	["exhibition-la-new-orleans", [614.31,501.24],150,5,108,165,"sunset","Venrik","Zarnel","Varnex",209,"Riverglass Herons vs Lantern Tides","HER","Evening"],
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
	ck(campaign.route_length() >= 19 and map._pins.keys().slice(13,16) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One interleaved route: Phoenix through New Orleans remain in order plus the original three World Cup stages")
	var targets := {}
	for id in map._venue_marker_ids:
		ck((is_instance_valid(map._tour_index) or map._atlas.has_node("CityLabel_" + id)), "Every city caption has room without covering another pin: " + id)
		var button: Button = map._pins[id]
		var layer := button.get_parent()
		if not targets.has(layer): targets[layer] = []
		var hitbox := Rect2(button.position, button.size)
		ck(not targets[layer].any(func(other: Rect2) -> bool: return hitbox.intersects(other)), "Pin touch target is independently reachable: " + id)
		targets[layer].append(hitbox)
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and map._action.disabled and campaign.level_number(id) == i + 17 and map._levels[id].map.pin == d[1] and map._pins[id].position + Vector2(25,23) == map._display_marker_center(map._levels[id]), "Locked preview and verified city-only position: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card shows expected lighting and no venue claim: " + id)
	for i in range(1,16):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing global level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "The global gate prevents skipping Boston")
	ck(campaign.record_result({"scenario_id":BOSTON,"outcome":"win"}) and campaign.coin_balance() == 2602, "Clearing Level 16 unlocks Phoenix and preserves total 2602")
	m.ui.open_story_map({"scenario_id":BOSTON,"outcome":"win"}, true)
	ck(map._chapter == TOUR and map._current == BOSTON and map._atlas.visible, "Boston returns to its U.S. Tour card")
	map._tabs[TOUR].pressed.emit()
	var total := 2602
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(not map._action.disabled and campaign.first_clear_coins(id) == d[10], "Chase unlocks in sequence with expected payout: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 17))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		if i == 1: ck("1 wicket in hand" in m.story.card_body.text, "Kansas City intro identifies the last wicket")
		await shot("story-exhibition-%d-intro-844" % (i + 17))
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if visual:
			m.story.abort()
			campaign.record_result({"scenario_id":id,"outcome":"win"})
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			if i == 1:
				ck(m.TOTAL_WICKETS == 10 and m.match_card.next_index == 11 and not m.flow.innings_done() and "Last wicket" in map._levels[id].map.prompt, "Kansas City starts with the last pair and six legal balls")
				m.cur_wide = false
				m.cur_noball = false
				m.trial_live = false
				m.end_ball(0, true, "BOWLED")
				ck(m.wickets == 10 and m.balls == 115 and m.flow.innings_done(), "The first legal dismissal ends the innings with five balls unused")
				for frame in range(150):
					if m.story.settled: break
					await process_frame
				ck(m.story.result_saved and m.story.last_result.get("outcome") == "loss" and not m.flow.super_over and campaign.coin_balance() == total and not campaign.is_unlocked(DATA[2][0]) and press("RETRY"), "All out saves a loss, no reward or New Orleans access, and offers Retry")
				await process_frame
				ck(m.wickets == 9 and m.balls == 114 and m.runs == 171 and not m.flow.innings_done(), "Retry restores the nine-wicket checkpoint")
			await finish(int(d[5]) - 1, 1)
			total += d[10]
			ck(m.story.result_saved and campaign.coin_balance() == total and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text and press("MAP"), "Actual win pays once and omits fictional historical finish: " + id)
		ck(map._chapter == TOUR and map._current == id and map._atlas.visible, "Result returns to the corresponding U.S. city card: " + id)
	ck(campaign.coin_balance() == 3220, "All 19 first clears total 3220 coins")
	print("LEVELS 17–19 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
