extends SceneTree
const TOUR := "us-tour"
const RICHMOND := "exhibition-va-richmond"
const DATA := [
	["exhibition-ar-little-rock", [566.61,394.24],102,4,90,139,"dusk","Orvaxil","Semvyr","Quenlax",250,"Quartzloom Coyotes vs Flintwake Geckos","QLC","Dusk"],
	["exhibition-ne-omaha", [499.03,246.51],146,2,108,157,"day","Palqem","Dresviro","Zolvyn",252,"Fieldglass Rooks vs Cloudthread Wasps","FGR","Daylight"],
	["exhibition-in-indianapolis", [667.78,271.76],166,8,114,176,"sunset","Vyrnol","Demvaxi","Ozravel",257,"Axlelight Stoats vs Copperwake Swifts","ALS","Evening"],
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
	ck(campaign.route_length() >= 34 and map._pins.keys().slice(28,31) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One route adds Little Rock, Omaha and Indianapolis alongside the older levels")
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
		await shot("story-34-%s-locator-844" % id)
	map._tour_index.pressed.emit()
	ck(map.venue_chooser_is_open(), "Find a city opens the index")
	for id in map._pins:
		ck(map._chooser.find_child(id, true, false) is Button, "Index includes " + id)
	var locked_row: Button = map._chooser.find_child(DATA[2][0], true, false)
	locked_row.grab_focus()
	await process_frame
	var scroller: ScrollContainer = map._chooser.find_child("VenueScroll", true, false)
	scroller.ensure_control_visible(locked_row)
	ck(scroller.scroll_vertical > 0, "The index scrolls to Indianapolis")
	await shot("story-34-tour-index-844")
	locked_row.pressed.emit()
	ck(not map.venue_chooser_is_open() and map._current == DATA[2][0] and map._action.disabled, "Index previews Indianapolis without bypassing its lock")
	for i in range(1,31):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing Level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "Little Rock cannot skip Richmond")
	ck(campaign.record_result({"scenario_id":RICHMOND,"outcome":"win"}) and campaign.coin_balance() == 5986, "Richmond unlocks Little Rock and preserves 5986 coins")
	m.ui.open_story_map({"scenario_id":RICHMOND,"outcome":"win"}, true)
	var total := 5986
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and not map._action.disabled and campaign.level_number(id) == i + 32 and map._levels[id].map.pin == d[1] and campaign.first_clear_coins(id) == d[10], "Ordered city, sourced pin and payout: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card and lighting: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 32))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if i == 1:
			var striker: int = m.match_card.delivery_striker
			ck(m.match_card.bat[striker].r == 51 and m.match_card.bat[striker].b == 37, "Omaha carries Palqem's 51 off 37 inside 146/2")
			deliver(2)
			ck(m.runs == 148 and m.balls == 109 and m.match_card.bat[striker].r == 53 and m.match_card.bat[striker].b == 38, "First scoring shot adds two exactly once to both batting and team scores")
			ck(m.ui.banner.text == "2 RUNS", "Omaha shows 2 RUNS, without replaying Palqem's fifty")
			if visual:
				for frame in range(12): await process_frame
				await shot("story-34-omaha-first-runs-844")
			for runs in [6,3]: deliver(runs)
			await settle()
			ck(m.story.settled and m.runs == 157 and m.balls == 111 and m.match_card.bat[striker].r == 62, "Omaha wins at 157/2 after 18.3 with Palqem on 62")
			await shot("story-34-omaha-result-844")
		elif visual:
			m.story.abort()
			ck(campaign.record_result({"scenario_id":id,"outcome":"win"}), "Visual setup saves exhibition win: " + id)
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			await finish(int(d[5]) - 1, 1)
		if i == 1 or not visual:
			ck(m.story.result_saved and campaign.is_cleared(id) and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text, "Regulation win saves without fictional historical finish: " + id)
			ck(press("MAP"), "Win returns to the atlas: " + id)
		total += d[10]
		ck(campaign.coin_balance() == total and map._current == id and map._atlas.visible, "Result returns to its city with one reward: " + id)
	ck(campaign.coin_balance() == 6745, "All 34 first clears total 6745 coins")
	print("LEVELS 32–34 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
