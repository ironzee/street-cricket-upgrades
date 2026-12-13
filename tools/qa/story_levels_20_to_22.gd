extends SceneTree
const TOUR := "us-tour"
const NEW_ORLEANS := "exhibition-la-new-orleans"
const PORTLAND_BOWLERS := ["Onzrek", "Talvek", "Vorzun", "Revenix", "Golvyn"]
const DATA := [
	["exhibition-or-portland", [79.48,90.12],114,2,90,150,"sunset","Osmarik","Velzor","Onzrek",211,"Rainwheel Martens vs Mossglass Sparks","MAR","Evening"],
	["exhibition-ut-salt-lake-city", [228.50,235.26],138,6,108,158,"day","Brovix","Krelzin","Felvor",216,"Saltloom Vipers vs Sunstone Bells","VIP","Daylight"],
	["exhibition-mi-detroit", [713.20,207.25],150,7,114,158,"night","Senvik","Vailrek","Xavrek",221,"Gearlight Owlets vs Arcstrand Drakes","GOW","Night"],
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
	ck(campaign.route_length() >= 22 and map._pins.keys().slice(16,19) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One interleaved route: Portland through Detroit remain in order plus the original three World Cup stages")
	var targets := {}
	var captions: Array[Rect2] = []
	for id in map._venue_marker_ids:
		ck((is_instance_valid(map._tour_index) or map._atlas.has_node("CityLabel_" + id)), "Every city caption has room without covering another pin: " + id)
		var label: Label = map._atlas.get_node_or_null("CityLabel_" + id)
		if label: captions.append(Rect2(label.position, label.size))
		var button: Button = map._pins[id]
		var layer := button.get_parent()
		if not targets.has(layer): targets[layer] = []
		var hitbox := Rect2(button.position, button.size)
		ck(not targets[layer].any(func(other: Rect2) -> bool: return hitbox.intersects(other)), "Pin touch target is independently reachable: " + id)
		targets[layer].append(hitbox)
	for i in captions.size():
		var rect := captions[i]
		ck(not targets.get(map._overview, []).any(func(other: Rect2) -> bool: return rect.intersects(other)) and not captions.slice(0,i).any(func(other: Rect2) -> bool: return rect.intersects(other)), "Atlas caption %d does not overlap captions or badges" % i)
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and map._action.disabled and campaign.level_number(id) == i + 20 and map._levels[id].map.pin == d[1] and map._pins[id].position + Vector2(25,23) == map._display_marker_center(map._levels[id]), "Locked preview and verified city-only position: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card shows expected lighting and no venue claim: " + id)
	for i in range(1,19):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing global level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "The global gate prevents skipping New Orleans")
	ck(campaign.record_result({"scenario_id":NEW_ORLEANS,"outcome":"win"}) and campaign.coin_balance() == 3220, "Clearing Level 19 unlocks Portland and preserves total 3220")
	m.ui.open_story_map({"scenario_id":NEW_ORLEANS,"outcome":"win"}, true)
	ck(map._chapter == TOUR and map._current == NEW_ORLEANS and map._atlas.visible, "New Orleans returns to its U.S. Tour card")
	map._tabs[TOUR].pressed.emit()
	var total := 3220
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(not map._action.disabled and campaign.first_clear_coins(id) == d[10], "Chase unlocks in sequence with expected payout: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 20))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		if i == 0: ck("8 wickets in hand" in m.story.card_body.text, "Portland intro identifies the eight wickets remaining")
		await shot("story-exhibition-%d-intro-844" % (i + 20))
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if visual:
			m.story.abort()
			campaign.record_result({"scenario_id":id,"outcome":"win"})
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			if i == 0:
				ck(m.TOTAL_BALLS - m.balls == 30, "Portland begins with five full overs")
				for over in PORTLAND_BOWLERS.size():
					var expected: String = PORTLAND_BOWLERS[over]
					ck(m.balls == 90 + over * 6 and m.story.active_participants().bowler == expected, "Portland begins over %d with %s" % [16 + over, expected])
					for delivery in range(6):
						m.cur_wide = false
						m.cur_noball = false
						m.trial_live = false
						m.end_ball(0, false, "dot")
					ck(m.match_card.figures[over].b == 6, "All six legal deliveries charged to %s" % expected)
				for frame in range(150):
					if m.story.settled: break
					await process_frame
				ck(m.story.result_saved and m.story.last_result.get("outcome") == "loss" and not campaign.is_unlocked(DATA[1][0]) and campaign.coin_balance() == total and press("RETRY"), "Portland loss pays nothing and offers Retry")
				await process_frame
				ck(m.balls == 90 and m.runs == 114 and m.wickets == 2 and m.flow.chase_target == 150 and m.story.active_participants() == {"striker":"Osmarik","partner":"Velzor","bowler":"Onzrek"} and m.match_card.figures.all(func(row: Dictionary) -> bool: return row.b == 0), "Retry restores the first over, batting pair, score and wickets")
				m.balls = 96
				ck(m.story.active_participants().bowler == "Talvek", "Retry retains Portland's bowler rotation")
			await finish(int(d[5]) - 1, 1)
			total += d[10]
			ck(m.story.result_saved and campaign.coin_balance() == total and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text and press("MAP"), "Actual win pays once and omits fictional historical finish: " + id)
		ck(map._chapter == TOUR and map._current == id and map._atlas.visible, "Result returns to the corresponding U.S. city card: " + id)
	ck(campaign.coin_balance() == 3868, "All 22 first clears total 3868 coins")
	print("LEVELS 20–22 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
