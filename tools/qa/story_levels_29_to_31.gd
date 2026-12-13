extends SceneTree
const TOUR := "us-tour"
const MILWAUKEE := "exhibition-wi-milwaukee"
const TULSA := "exhibition-ok-tulsa"
const DATA := [
	["exhibition-nv-reno", [89.48,234.58],125,5,96,154,"day","Yevlor","Zynveth","Fravol",241,"Silverloop Jackrabbits vs Mirage Spindles","SLJ","Daylight"],
	["exhibition-ia-des-moines", [538.28,238.13],141,3,108,154,"dusk","Drexavo","Mirqel","Nezviro",243,"Prairieloom Cranes vs Amberwhorl Finches","PLC","Dusk"],
	["exhibition-va-richmond", [826.18,299.19],146,7,114,157,"golden","Tralvex","Ozmavel","Grelviro",248,"Riverwheel Kestrels vs Violet Meanders","RWK","Golden hour"],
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

func deliver(runs: int, wide := false) -> void:
	m.contacted = false
	m.cur_wide = wide
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(runs, false, "wide" if wide else ("runs" if runs else "dot"))

func settle() -> void:
	for i in range(180):
		if m.story.settled: return
		await process_frame

func check_locator(id: String) -> void:
	var pin: Button = map._pins[id]
	var anchor: Vector2 = map._marker_center(map._levels[id].map.pin)
	var hot: Rect2 = Rect2(pin.position, pin.size)
	var shape: PackedVector2Array = map._city_link.points
	ck(map._city_locator.is_visible_in_tree() and shape.size() == 2 and hot.has_point(shape[0]) and shape[1].is_equal_approx(anchor) and (map._city_dot.position + map._city_dot.size * 0.5).is_equal_approx(anchor), "Selected leader visibly connects the badge to the exact city anchor: " + id)
	ck(map._city_locator.mouse_filter == Control.MOUSE_FILTER_IGNORE and map._city_dot.mouse_filter == Control.MOUSE_FILTER_IGNORE and map._city_locator.get_index() > pin.get_parent().get_index() and pin.modulate.a == 1.0, "Selected leader is a foreground decoration, not a touch target: " + id)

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
	ck(campaign.route_length() >= 31 and map._pins.keys().slice(25,28) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One route keeps Reno through Richmond in order, alongside the original three World Cup stages")
	var targets := {}
	for id in map._venue_marker_ids:
		var pin: Button = map._pins[id]
		var layer := pin.get_parent()
		if not targets.has(layer): targets[layer] = []
		var hitbox := Rect2(pin.position, pin.size)
		ck(hitbox.size.is_equal_approx(Vector2(50, 46)) and not targets[layer].any(func(other: Rect2) -> bool: return hitbox.intersects(other)), "Full-size, independently reachable badge: " + id + " " + str(hitbox))
		targets[layer].append(hitbox)
	for id in [TULSA, MILWAUKEE]:
		map._pins[id].pressed.emit()
		check_locator(id)
		ck(map._action.disabled, "The locator does not unlock a preview: " + id)
		await shot("story-31-%s-locator-844" % id)
	map._tabs["t20-world-cup"].pressed.emit()
	ck(not map._city_locator.is_visible_in_tree(), "Locator cannot leak into the World Cup list")
	map._tabs[TOUR].pressed.emit()
	check_locator(MILWAUKEE)
	map._select("usa-pak-2024-dallas", true)
	ck(not map._city_locator.visible and map._pins["usa-pak-2024-dallas"].modulate.a == 1.0, "Centered Dallas badge hides the old leader and restores opacity")
	map._tour_index.pressed.emit()
	ck(map.venue_chooser_is_open(), "Find a city opens the index")
	for id in map._pins:
		ck(map._chooser.find_child(id, true, false) is Button, "Index includes " + id)
	var locked_row: Button = map._chooser.find_child(DATA[2][0], true, false)
	locked_row.grab_focus()
	await process_frame
	var scroller: ScrollContainer = map._chooser.find_child("VenueScroll", true, false)
	scroller.ensure_control_visible(locked_row)
	ck(scroller.scroll_vertical > 0, "The index scrolls to Richmond")
	await shot("story-31-tour-index-844")
	locked_row.pressed.emit()
	ck(not map.venue_chooser_is_open() and map._current == DATA[2][0] and map._action.disabled, "Index previews Richmond without bypassing its lock")
	check_locator(DATA[2][0])
	for i in range(1,28):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing Level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "Reno cannot skip Milwaukee")
	ck(campaign.record_result({"scenario_id":MILWAUKEE,"outcome":"win"}) and campaign.coin_balance() == 5254, "Milwaukee unlocks Reno and preserves 5254 coins")
	m.ui.open_story_map({"scenario_id":MILWAUKEE,"outcome":"win"}, true)
	var total := 5254
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		if not Rect2(map._pins[id].position, map._pins[id].size).grow(8).has_point(map._marker_center(map._levels[id].map.pin)):
			check_locator(id)
		else:
			ck(not map._city_locator.visible, "A near-anchor badge needs no separate leader: " + id)
		ck(map._current == id and not map._action.disabled and campaign.level_number(id) == i + 29 and map._levels[id].map.pin == d[1] and campaign.first_clear_coins(id) == d[10], "Ordered city, sourced pin and payout: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card and lighting: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 29))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		if i == 2: await shot("story-exhibition-31-intro-844")
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if i == 2:
			for runs in [4,6,0,0,0,0]: deliver(runs)
			await settle()
			ck(m.story.settled and m.runs == 156 and m.balls == 120 and m.wickets == 7 and not m.flow.super_over, "Six legal balls leave Richmond at 156/7, with no extra over")
			ck(m.story.result_saved and campaign.last_outcome(id) == "tie" and not campaign.is_cleared(id) and campaign.coin_balance() == total and "Win the chase to clear" in m.story.card_body.text, "A tie saves but does not clear Richmond or award coins")
			await shot("story-31-richmond-tie-844")
			ck(press("RETRY"), "Retry from the tie result is connected")
			ck(m.runs == 146 and m.balls == 114 and m.wickets == 7, "Retry resets the Richmond checkpoint")
			for runs in [4,6]: deliver(runs)
			var before: int = m.match_card.extras.W
			var batter_id: int = m.match_card.delivery_striker
			var batter_balls: int = m.match_card.bat[batter_id].b
			ck(m.runs == 156 and m.balls == 116, "Wide test reaches 156/7 with four legal balls left")
			deliver(0, true)
			ck(m.runs == 157 and m.balls == 116 and m.wickets == 7 and m.match_card.extras.W == before + 1 and m.match_card.bat[batter_id].b == batter_balls, "Wide adds one team extra and no legal ball or batter ball")
			await settle()
			ck(m.story.result_saved and campaign.last_outcome(id) == "win" and campaign.is_cleared(id) and campaign.coin_balance() == total + d[10], "Winning wide clears Richmond and awards 248 coins once")
			await shot("story-31-richmond-wide-win-844")
			ck(press("MAP"), "Richmond win returns to the atlas")
		elif visual:
			m.story.abort()
			ck(campaign.record_result({"scenario_id":id,"outcome":"win"}), "Visual setup saves the earlier exhibition win: " + id)
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			await finish(int(d[5]) - 1, 1)
			ck(m.story.result_saved and campaign.is_cleared(id) and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text, "Regulation win saves without a fictional historical finish: " + id)
			ck(press("MAP"), "Win returns to the atlas: " + id)
		total += d[10]
		ck(campaign.coin_balance() == total and map._current == id and map._atlas.visible, "Result returns to the corresponding card with one reward: " + id)
	ck(not campaign.record_result({"scenario_id":DATA[2][0],"outcome":"win"}) or campaign.coin_balance() == total, "Repeat Richmond win does not pay again")
	ck(campaign.coin_balance() == 5986, "All 31 first clears total 5986 coins")
	print("LEVELS 29–31 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
