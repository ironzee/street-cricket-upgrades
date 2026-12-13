extends SceneTree
const TOUR := "us-tour"
const INDIANAPOLIS := "exhibition-in-indianapolis"
const DATA := [
	["exhibition-wy-cheyenne", [348.74,242.24],126,1,102,144,"day","Delquar","Orravik","Vexlorn",259,"Highcoil Ibex vs Crossglass Vultures","HCI","Daylight"],
	["exhibition-oh-columbus", [721.37,260.85],116,7,96,154,"night","Kerzalo","Porveth","Malzurik",264,"Stonewire Mantises vs Cindervane Gulls","SWM","Night"],
	["exhibition-ms-jackson", [608.89,448.11],176,3,114,180,"golden","Navrilo","Tazrevon","Felorix",266,"Rivercoil Toads vs Ivorywing Bats","RCT","Golden hour"],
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

func settle() -> void:
	for i in range(180):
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
	ck(campaign.route_length() >= 37 and map._pins.keys().slice(31,34) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One route adds Cheyenne, Columbus and Jackson alongside the older levels")
	var targets := {}
	for id in map._venue_marker_ids:
		var pin: Button = map._pins[id]
		var layer := pin.get_parent()
		if not targets.has(layer): targets[layer] = []
		var hitbox := Rect2(pin.position, pin.size)
		ck(hitbox.size.is_equal_approx(Vector2(50, 46)) and not targets[layer].any(func(other: Rect2) -> bool: return hitbox.intersects(other)), "Full-size, independently reachable badge: " + id)
		targets[layer].append(hitbox)
	for id in ["exhibition-ok-tulsa", "exhibition-wi-milwaukee"]:
		map._pins[id].pressed.emit()
		var path: PackedVector2Array = map._city_link.points
		ck(map._city_locator.visible and path.size() == 2 and path[1].is_equal_approx(map._marker_center(map._levels[id].map.pin)) and map._action.disabled, "Old displaced badge still locates its city without unlocking play: " + id)
		await shot("story-37-%s-locator-844" % id)
	map._tour_index.pressed.emit()
	ck(map.venue_chooser_is_open(), "Find a city opens the index")
	for id in map._pins:
		ck(map._chooser.find_child(id, true, false) is Button, "Index includes " + id)
	var locked_row: Button = map._chooser.find_child(DATA[2][0], true, false)
	locked_row.grab_focus()
	await process_frame
	var scroller: ScrollContainer = map._chooser.find_child("VenueScroll", true, false)
	scroller.ensure_control_visible(locked_row)
	ck(scroller.scroll_vertical > 0, "The index scrolls to Jackson")
	await shot("story-37-tour-index-844")
	locked_row.pressed.emit()
	ck(not map.venue_chooser_is_open() and map._current == DATA[2][0] and map._action.disabled, "Index previews Jackson without bypassing its lock")
	for i in range(1,34):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing Level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "Cheyenne cannot skip Indianapolis")
	ck(campaign.record_result({"scenario_id":INDIANAPOLIS,"outcome":"win"}) and campaign.coin_balance() == 6745, "Indianapolis unlocks Cheyenne and preserves 6745 coins")
	m.ui.open_story_map({"scenario_id":INDIANAPOLIS,"outcome":"win"}, true)
	var total := 6745
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and not map._action.disabled and campaign.level_number(id) == i + 35 and map._levels[id].map.pin == d[1] and campaign.first_clear_coins(id) == d[10], "Ordered city, sourced pin and payout: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card and lighting: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 35))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if i == 2:
			var striker: int = m.match_card.delivery_striker
			ck(m.match_card.bat[striker].r == 99 and m.match_card.bat[striker].b == 56, "Jackson carries Navrilo's 99 off 56 at 176/3")
			# Put a live, previously bounced shot just on the roof edge.
			# step_ball must run both ordinary boundary feedback and legal scoring.
			m.state = m.HITBALL
			m.ball_live = true
			m.contacted = true
			m.bounced = true
			m.rope_used = true
			m.ball_rolling = false
			m.cur_wide = false
			m.cur_noball = false
			m.trial_live = false
			m.ball_pos = Vector3(m.ROOF_HALF - 0.06, 1.1, 0.0)
			m.ball_vel = Vector3(18, 0, 0)
			var fours_before: int = m.st_fours
			m.step_ball(1.0 / 120.0)
			ck(m.st_fours == fours_before + 1 and m.runs == 180 and m.wickets == 3 and m.balls == 115, "Actual boundary path wins at 180/3 after 19.1 overs")
			ck(m.match_card.bat[striker].r == 103 and m.match_card.bat[striker].b == 57 and m.match_card.bat[striker].four == 1, "One boundary takes Navrilo from 99 off 56 to 103 off 57")
			ck(m.ui.banner.text == "Navrilo · 100", "Century banner stays visible over the ordinary boundary banner")
			if visual:
				for frame in range(10): await process_frame
				await shot("story-37-jackson-century-844")
			await settle()
			ck(m.story.settled and campaign.last_outcome(id) == "win" and not m.flow.super_over, "Same-ball century settles as a regulation win")
			await shot("story-37-jackson-result-844")
		elif visual:
			m.story.abort()
			ck(campaign.record_result({"scenario_id":id,"outcome":"win"}), "Visual setup saves exhibition win: " + id)
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			await finish(int(d[5]) - 1, 1)
		if i == 2 or not visual:
			ck(m.story.result_saved and campaign.is_cleared(id) and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text, "Regulation win saves without fictional historical finish: " + id)
			ck(press("MAP"), "Win returns to the atlas: " + id)
		total += d[10]
		ck(campaign.coin_balance() == total and map._current == id and map._atlas.visible, "Result returns to its city with one reward: " + id)
	ck(campaign.coin_balance() == 7534, "All 37 first clears total 7534 coins")
	print("LEVELS 35–37 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
