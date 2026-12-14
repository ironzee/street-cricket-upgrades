extends SceneTree
const TOUR := "us-tour"
const MAINE := "exhibition-me-portland"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DATA := [
	["exhibition-ak-anchorage", [112.28,544.28],127,4,90,166,"day","Solvarix","Nethvaron","Qolvarin",316,"Glaciercoil Ravens vs Snowquartz Hares","GCR","Daylight"],
	["exhibition-hi-honolulu", [266.96,549.19],153,6,102,185,"golden","Relvozar","Jorvexalin","Qervalorix",321,"Reefglass Frigatebirds vs Cloudreef Mantas","RGF","Golden hour"],
]
const STATES := "AK AL AR AZ CA CO CT DE FL GA HI IA ID IL IN KS KY LA MA MD ME MI MN MO MS MT NC ND NE NH NJ NM NV NY OH OK OR PA RI SC SD TN TX UT VA VT WA WI WV WY"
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

func tap_outer_target(pin: Button, offset_x: float) -> void:
	# Outside the visible badge, inside the original interactive button.
	var position := pin.get_global_transform_with_canvas() * Vector2(offset_x, 23)
	var motion := InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion, true)
	for down in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = down
		tap.position = position
		root.push_input(tap, true)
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
	var tour: Array = campaign.chapter_levels(TOUR)
	var unique := {}
	for level in tour: unique[level.map.state] = true
	ck(campaign.route_length() >= 54 and tour.size() >= 51 and unique.size() == 50 and Array(STATES.split(" ")).all(func(code: String) -> bool: return unique.has(code)) and map._stage_buttons.size() >= 3, "Milestone: all 50 states, 51 or more U.S. stages, 54 or more authored global levels including T20")
	if campaign.route_length() == 54:
		ck(tour.size() == 51 and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "At launch of full geographic coverage the 51 U.S. and original three T20 entries remain first")
	var targets := {}
	for id in map._venue_marker_ids:
		var pin: Button = map._pins[id]
		var layer := pin.get_parent()
		if not targets.has(layer): targets[layer] = []
		var hitbox := Rect2(pin.position, pin.size)
		var plate := pin.get_theme_stylebox("normal") as StyleBoxFlat
		var plate_size := pin.size + Vector2(plate.get_expand_margin(SIDE_LEFT) + plate.get_expand_margin(SIDE_RIGHT), plate.get_expand_margin(SIDE_TOP) + plate.get_expand_margin(SIDE_BOTTOM))
		ck(plate_size.is_equal_approx(Vector2(28, 23)) and hitbox.size.is_equal_approx(Vector2(50, 46)) and not targets[layer].any(func(other: Rect2) -> bool: return hitbox.intersects(other)), "Compact plate with full-size independent touch target: " + id)
		targets[layer].append(hitbox)
	ck(map._region_key == "overview" and not map._offshore.visible, "Separate Alaska and Hawaii maps stay out of the lower 48 default")
	map._offshore_toggle.pressed.emit()
	ck(map._region_key == "offshore" and map._offshore.is_visible_in_tree() and not map._overview.is_visible_in_tree() and not map._northeast.is_visible_in_tree(), "Alaska / Hawaii opens the labeled maps without overlaying other hit targets")
	for i in DATA.size():
		var id: String = DATA[i][0]
		await tap_outer_target(map._pins[id], 5.0 if i == 0 else 45.0)
		var pin: Vector2 = map._level_anchor(map._levels[id])
		ck(map._current == id and map._action.disabled and map._city_locator.visible and map._city_link.points[1].is_equal_approx(pin) and (map.ALASKA_RECT if i == 0 else map.HAWAII_RECT).has_point(pin), "Real click outside small plate selects the correct locked city and own map: " + id)
		await shot("story-54-%s-locked-844" % id)
	map._region_toggle.pressed.emit()
	ck(map._region_key == "northeast" and not map._offshore.visible, "Northeast remains reachable directly from Alaska/Hawaii")
	map._tour_index.pressed.emit()
	var honolulu: Button = map._chooser.find_child(DATA[1][0], true, false)
	honolulu.grab_focus()
	await process_frame
	map._chooser.find_child("VenueScroll", true, false).ensure_control_visible(honolulu)
	await shot("story-54-tour-index-844")
	honolulu.pressed.emit()
	ck(map._region_key == "offshore" and map._current == DATA[1][0] and map._action.disabled, "City index switches to locked Honolulu's own map")
	map._offshore_toggle.pressed.emit()
	ck(map._region_key == "overview", "Offshore view returns to the overview without losing the index")
	for i in range(1,52):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing Level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "Anchorage cannot skip Maine")
	ck(campaign.record_result({"scenario_id":MAINE,"outcome":"win"}) and campaign.coin_balance() == 11914, "Maine unlocks Anchorage with 11914 coins")
	m.ui.open_story_map({"scenario_id":MAINE,"outcome":"win"}, true)
	var total := 11914
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and not map._action.disabled and campaign.level_number(id) == i + 53 and map._levels[id].map.pin == d[1] and campaign.first_clear_coins(id) == d[10], "Ordered city, sourced pin and payout: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card and lighting: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 53))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		var before := Campaign.open_default()
		ck(before.is_unlocked(id) and before.next_level().get("id") == id and before.coin_balance() == total, "Reload confirms unlock and unchanged balance: " + id)
		if i == 0:
			ck(not before.is_unlocked(DATA[1][0]), "Honolulu stays locked until Anchorage clears")
		await finish(int(d[5]) - 1, 1)
		var won := Campaign.open_default()
		ck(m.story.result_saved and won.last_outcome(id) == "win" and won.is_cleared(id) and won._save.get_value("coin_clear_paid", id, false) == true and won.coin_balance() == total + d[10], "Reload reads the win and one first-clear award: " + id)
		if i == 0:
			ck(won.is_unlocked(DATA[1][0]) and won.next_level().get("id") == DATA[1][0], "Anchorage win unlocks Honolulu across reload")
		else:
			var remaining: String = won.next_level().get("id", "")
			ck(won.level_number(id) == 54 and remaining != id and (remaining.is_empty() or won.is_unlocked(remaining)) and "finale" not in m.story.card_body.text.to_lower(), "Level 54 finishes geographic coverage without claiming a Level 200 finale")
			await shot("story-54-honolulu-win-844")
			map._campaign = won
			campaign = won
			ck(press("RETRY") and m.runs == 153 and m.balls == 102, "Honolulu can be replayed from its original checkpoint")
			await finish(int(d[5]) - 1, 1)
			var replay := Campaign.open_default()
			ck(m.story.result_saved and replay.is_cleared(id) and replay.coin_balance() == total + d[10], "Replay win survives reload without paying Honolulu again")
		ck(m.story.result_saved and campaign.is_cleared(id) and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text, "Regulation win saves without fictional historical finish: " + id)
		ck(press("MAP"), "Win returns to the atlas: " + id)
		total += d[10]
		ck(campaign.coin_balance() == total and map._current == id and map._atlas.visible, "Result returns to its city with one reward: " + id)
	ck(campaign.coin_balance() == 12551, "All 54 first clears total 12551 coins")
	print("LEVELS 53–54 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
