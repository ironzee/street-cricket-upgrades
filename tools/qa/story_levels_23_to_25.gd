extends SceneTree
const TOUR := "us-tour"
const DETROIT := "exhibition-mi-detroit"
const DATA := [
	["exhibition-nm-albuquerque", [302.37,376.87],118,3,96,144,"golden","Veskal","Navilor","Akselor",223,"Sandglass Crickets vs Mirage Larks","SGC","Golden hour"],
	["exhibition-pa-pittsburgh", [770.68,242.16],139,8,108,158,"dusk","Nayvex","Jorlen","Orzvik",228,"Rivetlight Badgers vs Spireglass Voles","RLB","Dusk"],
	["exhibition-ky-louisville", [678.36,305.52],161,4,114,171,"day","Sevrax","Drevon","Osvorn",230,"Bluecoil Wrens vs Thunderloom Minks","BCW","Daylight"],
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
	ck(campaign.route_length() >= 25 and map._pins.keys().slice(19,22) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One interleaved route: Albuquerque through Louisville remain in order plus the original three World Cup stages")
	var targets := {}
	for id in map._venue_marker_ids:
		var button: Button = map._pins[id]
		var layer := button.get_parent()
		if not targets.has(layer): targets[layer] = []
		var hitbox := Rect2(button.position, button.size)
		ck(not targets[layer].any(func(other: Rect2) -> bool: return hitbox.intersects(other)), "Pin touch target is independently reachable: " + id)
		targets[layer].append(hitbox)
	ck(is_instance_valid(map._tour_index), "The dense atlas has a named stop list")
	map._tour_index.pressed.emit()
	ck(map.venue_chooser_is_open(), "Find a city opens the index")
	for id in map._pins:
		ck(map._chooser.find_child(id, true, false) is Button, "Index includes " + id)
	var locked_row: Button = map._chooser.find_child(DATA[1][0], true, false)
	locked_row.grab_focus()
	await process_frame
	var scroller: ScrollContainer = map._chooser.find_child("VenueScroll", true, false)
	scroller.ensure_control_visible(locked_row)
	ck(scroller.scroll_vertical > 0, "The index scrolls to late-campaign rows")
	await shot("story-tour-index-844")
	locked_row.pressed.emit()
	ck(not map.venue_chooser_is_open() and map._current == DATA[1][0] and map._action.disabled, "Index previews a locked city without bypassing its gate")
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and map._action.disabled and campaign.level_number(id) == i + 23 and map._levels[id].map.pin == d[1] and map._pins[id].position + Vector2(25,23) == map._display_marker_center(map._levels[id]), "Locked preview and verified city-only position: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card shows expected lighting and no venue claim: " + id)
	for i in range(1,22):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing global level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "The global gate prevents skipping Detroit")
	ck(campaign.record_result({"scenario_id":DETROIT,"outcome":"win"}) and campaign.coin_balance() == 3868, "Clearing Level 22 unlocks Albuquerque and preserves total 3868")
	m.ui.open_story_map({"scenario_id":DETROIT,"outcome":"win"}, true)
	ck(map._chapter == TOUR and map._current == DETROIT and map._atlas.visible, "Detroit returns to its U.S. Tour card")
	map._tabs[TOUR].pressed.emit()
	var total := 3868
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(not map._action.disabled and campaign.first_clear_coins(id) == d[10], "Chase unlocks in sequence with expected payout: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 23))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		if i == 1: ck("2 wickets in hand" in m.story.card_body.text, "Pittsburgh intro identifies the two wickets remaining")
		await shot("story-exhibition-%d-intro-844" % (i + 23))
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if visual:
			m.story.abort()
			campaign.record_result({"scenario_id":id,"outcome":"win"})
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			if i == 1:
				var first: Dictionary = m.story.active_participants()
				ck(m.TOTAL_WICKETS == 10 and not m.flow.innings_done() and m.match_card.next_index == 10, "Pittsburgh starts with two wickets and one batter available")
				for delivery in range(2):
					m.cur_wide = false
					m.cur_noball = false
					m.trial_live = false
					m.end_ball(0, true, "BOWLED")
					if delivery == 0:
						ck(m.wickets == 9 and m.balls == 109 and not m.flow.innings_done() and m.story.active_participants().striker == m.match_card.names[10] and m.story.active_participants().partner == first.partner, "The first wicket brings in the final batter and leaves the chase live")
				ck(m.wickets == 10 and m.balls == 110 and m.flow.innings_done(), "The second wicket ends the chase with ten balls unused")
				for frame in range(150):
					if m.story.settled: break
					await process_frame
				ck(m.story.result_saved and m.story.last_result.get("outcome") == "loss" and campaign.coin_balance() == total and not campaign.is_unlocked(DATA[2][0]) and press("RETRY"), "Pittsburgh all-out loss pays nothing and offers Retry")
				await process_frame
				ck(m.balls == 108 and m.runs == 139 and m.wickets == 8 and m.match_card.next_index == 10 and m.story.active_participants() == first and not m.flow.innings_done(), "Retry restores Nayvex and Jorlen, the spare batter, score and wickets")
			await finish(int(d[5]) - 1, 1)
			total += d[10]
			ck(m.story.result_saved and campaign.coin_balance() == total and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text and press("MAP"), "Actual win pays once and omits fictional historical finish: " + id)
		ck(map._chapter == TOUR and map._current == id and map._atlas.visible, "Result returns to the corresponding U.S. city card: " + id)
	ck(campaign.coin_balance() == 4549, "All 25 first clears total 4549 coins")
	print("LEVELS 23–25 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
