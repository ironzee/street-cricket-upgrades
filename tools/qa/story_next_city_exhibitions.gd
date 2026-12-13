extends SceneTree
const TOUR := "us-tour"
const ATLANTA := "exhibition-ga-atlanta"
const DATA := [
	["exhibition-co-denver", [342.94,273.89],121,3,102,140,"day","Zavrik","Pelmor","Rovzel",190,"Ridgeline Kites vs Quartz Jackals","KIT"],
	["exhibition-mn-minneapolis", [541.87,160.95],154,8,114,164,"dusk","Hexren","Davric","Belnix",195,"Frostglass Owls vs Northlight Moths","OWL"],
	["exhibition-ma-boston", [908.67,167.13],135,6,108,151,"golden","Lorzun","Maevik","Kavrel",200,"Harbor Ciphers vs Copper Terns","CIP"],
]
const OFFSETS_AT_34 := [Vector2(-12, 0), Vector2(-10, -17), Vector2(0, -21)]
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
	ck(campaign.route_length() >= 16 and map._pins.keys().slice(10,13) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One interleaved route: Denver through Boston remain in order plus the original three World Cup stages")
	var targets := {}
	for id in map._venue_marker_ids:
		ck((is_instance_valid(map._tour_index) or map._atlas.has_node("CityLabel_" + id)), "Every city caption has room without covering another pin: " + id)
		var button: Button = map._pins[id]
		var layer := button.get_parent()
		if not targets.has(layer): targets[layer] = []
		var hitbox := Rect2(button.position, button.size)
		ck(hitbox.size.is_equal_approx(Vector2(50, 46)) and not targets[layer].any(func(other: Rect2) -> bool: return hitbox.intersects(other)), "Full-size pin touch target is independently reachable: " + id)
		targets[layer].append(hitbox)
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and map._action.disabled and campaign.level_number(id) == i + 14 and map._levels[id].map.pin == d[1], "Locked preview preserves the exact sourced city anchor: " + id)
		var button: Button = map._pins[id]
		var layer := button.get_parent()
		if not targets.has(layer): targets[layer] = []
		var hitbox := Rect2(button.position, button.size)
		var anchor: Vector2 = map._marker_center(d[1])
		ck(hitbox.get_center().is_equal_approx(map._display_marker_center(map._levels[id])) and map.MAP_PANEL.encloses(hitbox), "Badge matches current placement and remains within map bounds: " + id)
		# Pin down the authored layout for this tour size, without freezing it for later layouts.
		if campaign.route_length() == 34:
			ck(hitbox.get_center().is_equal_approx(anchor + OFFSETS_AT_34[i]) and hitbox.has_point(anchor), "34-level layout keeps the actual city beneath the correct badge: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11], "Fictional card has no venue claim: " + id)
	for i in range(1,13):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing global level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "The global gate prevents skipping Atlanta")
	ck(campaign.record_result({"scenario_id":ATLANTA,"outcome":"win"}) and campaign.coin_balance() == 2017, "Clearing Level 13 unlocks Denver and preserves total 2017")
	m.ui.open_story_map({"scenario_id":ATLANTA,"outcome":"win"}, true)
	ck(map._chapter == TOUR and map._current == ATLANTA and map._atlas.visible, "Atlanta returns to its U.S. Tour card")
	map._tabs[TOUR].pressed.emit()
	var total := 2017
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(not map._action.disabled and campaign.first_clear_coins(id) == d[10], "Chase unlocks in sequence with expected payout: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 14))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		await shot("story-exhibition-%d-intro-844" % (i + 14))
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if i == 0:
			m.balls = 108
			ck(m.story.active_participants().bowler == "Mezzar", "Denver rotates the invented middle-over bowler")
			m.balls = 114
			ck(m.story.active_participants().bowler == "Tivren", "Denver rotates the invented final-over bowler")
		elif i == 2:
			m.balls = 114
			ck(m.story.active_participants().bowler == "Jezvon", "Boston rotates the invented final-over bowler")
		if visual:
			m.story.abort()
			campaign.record_result({"scenario_id":id,"outcome":"win"})
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			if i == 0:
				await finish(int(d[5]) - 1, 0)
				ck(m.story.result_saved and campaign.coin_balance() == total and not campaign.is_unlocked(DATA[1][0]) and press("RETRY"), "Denver tie pays nothing and leaves Minneapolis locked")
				await process_frame
			await finish(int(d[5]) - 1, 1)
			total += d[10]
			ck(m.story.result_saved and campaign.coin_balance() == total and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text and press("MAP"), "Actual win pays once and omits fictional historical finish: " + id)
		ck(map._chapter == TOUR and map._current == id and map._atlas.visible, "Result returns to the corresponding U.S. city card: " + id)
	ck(campaign.coin_balance() == 2602, "All 16 first clears total 2602 coins")
	print("NEXT THREE CITY EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
