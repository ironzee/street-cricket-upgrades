extends SceneTree
const TOUR := "us-tour"
const LOUISVILLE := "exhibition-ky-louisville"
const DATA := [
	["exhibition-mt-billings", [300.64,130.35],107,3,90,137,"golden","Talvirn","Quonex","Zeldorn",232,"Skyforge Pikas vs Flintglass Shrikes","SFP","Golden hour"],
	["exhibition-ok-tulsa", [498.15,363.36],130,6,108,147,"sunset","Pyzren","Galdrev","Selqor",234,"Windspool Bison vs Cindercoil Hawks","WSB","Evening"],
	["exhibition-wi-milwaukee", [631.34,200.1],157,5,114,171,"night","Braxelon","Clevarn","Zarqev",239,"Glowwheel Grebes vs Snowglass Otters","GWG","Night"],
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
	ck(campaign.route_length() >= 28 and map._pins.keys().slice(22,25) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One interleaved route: Billings through Milwaukee remain in order plus the original three World Cup stages")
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
	var locked_row: Button = map._chooser.find_child(DATA[2][0], true, false)
	locked_row.grab_focus()
	await process_frame
	var scroller: ScrollContainer = map._chooser.find_child("VenueScroll", true, false)
	scroller.ensure_control_visible(locked_row)
	ck(scroller.scroll_vertical > 0, "The index scrolls to late-campaign rows")
	await shot("story-28-tour-index-844")
	locked_row.pressed.emit()
	ck(not map.venue_chooser_is_open() and map._current == DATA[2][0] and map._action.disabled, "Index previews a locked city without bypassing its gate")
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and map._action.disabled and campaign.level_number(id) == i + 26 and map._levels[id].map.pin == d[1] and map._pins[id].position + Vector2(25,23) == map._display_marker_center(map._levels[id]), "Locked preview and verified city-only position: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card shows expected lighting and no venue claim: " + id)
	for i in range(1,25):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing global level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "The global gate prevents skipping Louisville")
	ck(campaign.record_result({"scenario_id":LOUISVILLE,"outcome":"win"}) and campaign.coin_balance() == 4549, "Clearing Level 25 unlocks Billings and preserves total 4549")
	m.ui.open_story_map({"scenario_id":LOUISVILLE,"outcome":"win"}, true)
	ck(map._chapter == TOUR and map._current == LOUISVILLE and map._atlas.visible, "Louisville returns to its U.S. Tour card")
	map._tabs[TOUR].pressed.emit()
	var total := 4549
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(not map._action.disabled and campaign.first_clear_coins(id) == d[10], "Chase unlocks in sequence with expected payout: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 26))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		await shot("story-exhibition-%d-intro-844" % (i + 26))
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		total += d[10]
		if visual and i != 2:
			m.story.abort()
			ck(campaign.record_result({"scenario_id":id,"outcome":"win"}) and campaign.coin_balance() == total, "Visual setup saves the expected first clear: " + id)
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			if i == 2:
				var striker: int = m.match_card.striker
				ck(m.match_card.bat[striker].r == 48 and m.match_card.bat[striker].b == 27 and m.runs == 157, "Milwaukee carries Braxelon's 48 off 27 inside the opening team 157")
				for scored in [2, 6, 6]:
					m.cur_wide = false
					m.cur_noball = false
					m.trial_live = false
					m.end_ball(scored, false, "runs")
					if scored == 2:
						ck(m.match_card.bat[striker].r == 50 and m.match_card.bat[striker].b == 28 and m.runs == 159 and m.balls == 115 and m.wickets == 5, "Two runs produce exactly 50 off 28 and 159/5, with no double count")
						ck(m.ui.banner.text == "Braxelon · 50", "The batting milestone callout reads Braxelon 50")
						if visual:
							for frame in range(12): await process_frame
							await shot("story-28-milwaukee-milestone-844")
				for frame in range(150):
					if m.story.settled: break
					await process_frame
				ck(m.runs == 171 and m.balls == 117 and m.match_card.bat[striker].r == 62 and m.story.last_result.get("outcome") == "win", "The carry-in milestone continues to exactly 171 and a regulation win")
			else:
				await finish(int(d[5]) - 1, 1)
			for frame in range(150):
				if "Your finish" in m.story.card_body.text: break
				await process_frame
			ck(m.story.result_saved and campaign.coin_balance() == total, "Actual win saves and pays once: " + id)
			ck("Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text, "Result omits a fictional historical finish: " + id)
			if visual and i == 2: await shot("story-28-milwaukee-result-844")
			ck(press("MAP"), "Result MAP button is connected: " + id)
		ck(map._chapter == TOUR and map._current == id and map._atlas.visible, "Result returns to the corresponding U.S. city card: " + id)
	ck(campaign.coin_balance() == 5254, "All 28 first clears total 5254 coins")
	print("LEVELS 26–28 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
