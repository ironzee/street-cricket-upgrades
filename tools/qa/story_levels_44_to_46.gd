extends SceneTree
const TOUR := "us-tour"
const BIRMINGHAM := "exhibition-al-birmingham"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DATA := [
	["exhibition-wv-charleston", [750.23,293.96],108,4,84,149,"day","Malqorin","Velzur","Zavrix",289,"Gorgeglass Wrens vs Quartzfern Foxes","GGW","Daylight"],
	["exhibition-md-baltimore", [832.93,257.23],144,6,102,170,"night","Orquivel","Nalzaren","Travorq",294,"Harborcoil Cormorants vs Tideglass Martens","HCC","Night"],
	["exhibition-de-dover", [852.08,256.25],161,4,108,177,"golden","Vezrilo","Palquenix","Ralvazen",296,"Reedwhorl Otters vs Glassbank Kestrels","RWO","Golden hour"],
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

func deliver(runs: int, completed_run := false) -> void:
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.contacted = completed_run
	m.runs_started = completed_run
	m.run_elapsed = m.RUN_LEG_TIME if completed_run else 0.0
	m.match_card.delivery_striker = m.match_card.striker
	m.end_ball(runs, false, "runs" if runs else "dot")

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

func hit_four() -> void:
	m.match_card.delivery_striker = m.match_card.striker
	m.state = m.HITBALL
	m.ball_live = true
	m.contacted = true
	m.bounced = true
	m.rope_used = true
	m.ball_rolling = false
	m.ball_pos = Vector3(m.ROOF_HALF - 0.06, 1.1, 0.0)
	m.ball_vel = Vector3(18, 0, 0)
	m.step_ball(1.0 / 120.0)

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
	ck(campaign.route_length() >= 46 and map._pins.keys().slice(40,43) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One route adds Charleston, Baltimore and Dover alongside the older levels")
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
	for i in range(1,3):
		var id: String = DATA[i][0]
		await tap_outer_target(map._pins[id], 5.0 if i == 1 else 45.0)
		var endpoint: Vector2 = map._marker_center(DATA[i][1])
		ck(map._current == id and map._action.disabled and map._city_locator.visible and map._city_link.points[1].is_equal_approx(endpoint), "Real GUI click selects the correct locked city and exact location: " + id)
		await shot("story-46-%s-locked-844" % id)
	ck(map._marker_center(DATA[1][1]).distance_to(map._marker_center(DATA[2][1])) > 8.0 and map._pins[DATA[1][0]] != map._pins[DATA[2][0]], "Baltimore and Dover use distinct exact anchors and controls")
	map._tour_index.pressed.emit()
	ck(map.venue_chooser_is_open(), "Find a city opens the index")
	for id in map._pins:
		ck(map._chooser.find_child(id, true, false) is Button, "Index includes " + id)
	var locked_row: Button = map._chooser.find_child(DATA[2][0], true, false)
	locked_row.grab_focus()
	await process_frame
	var scroller: ScrollContainer = map._chooser.find_child("VenueScroll", true, false)
	scroller.ensure_control_visible(locked_row)
	ck(scroller.scroll_vertical > 0 and "Baltimore, MD" in map._chooser.find_child(DATA[1][0], true, false).get_child(0).text and "Dover, DE" in locked_row.get_child(0).text, "City index shows separately named Baltimore and Dover rows")
	await shot("story-46-tour-index-844")
	locked_row.pressed.emit()
	ck(not map.venue_chooser_is_open() and map._current == DATA[2][0] and map._action.disabled, "Index previews Dover without bypassing its lock")
	for i in range(1,43):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing Level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "Charleston cannot skip Birmingham")
	ck(campaign.record_result({"scenario_id":BIRMINGHAM,"outcome":"win"}) and campaign.coin_balance() == 9196, "Birmingham unlocks Charleston and preserves 9196 coins")
	m.ui.open_story_map({"scenario_id":BIRMINGHAM,"outcome":"win"}, true)
	var total := 9196
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and not map._action.disabled and campaign.level_number(id) == i + 44 and map._levels[id].map.pin == d[1] and campaign.first_clear_coins(id) == d[10], "Ordered city, sourced pin and payout: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card and lighting: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 44))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if i == 2:
			var before := Campaign.open_default()
			ck(before.is_unlocked(id) and before.next_level().get("id") == id and before.coin_balance() == total, "Reload preserves Baltimore's win and unlocks Dover before payment")
			var stand = m.match_card
			var opener: int = stand.striker
			hit_four()
			ck(m.runs == 165 and m.balls == 109 and stand.bat[opener].r == 49 and stand.bat[opener].b == 25 and m.story.active_participants().striker == "Vezrilo" and m.ui.banner.text != "Vezrilo · 50", "First legal four takes Vezrilo to 49 off 25 without a premature fifty")
			deliver(1, true)
			ck(m.runs == 166 and m.wickets == 4 and m.balls == 110 and stand.bat[opener].r == 50 and stand.bat[opener].b == 26 and m.ui.banner.text == "Vezrilo · 50" and m.story.active_participants() == {"striker":"Palquenix","partner":"Vezrilo","bowler":"Ralvazen"} and "11 OFF 10" in m.flow.target_lbl.text.to_upper() and not m.flow.innings_done() and not m.story.settled, "Completed single announces exact fifty, rotates strike and leaves a live chase needing 11 off 10")
			await shot("story-46-dover-fifty-844")
			m.ui.banner.text = ""
			deliver(0)
			ck(stand.bat[opener].r == 50 and stand.bat[opener].b == 26 and m.ui.banner.text != "Vezrilo · 50" and m.runs == 166 and m.balls == 111, "Following dot ball faces the new striker and does not announce the fifty again")
			for j in range(3):
				m.next_ball()
				hit_four()
			await settle()
			var won := Campaign.open_default()
			ck(m.story.result_saved and m.runs == 178 and m.balls == 114 and m.wickets == 4 and won.is_cleared(id) and won.last_outcome(id) == "win" and won._save.get_value("coin_clear_paid", id, false) == true and won.coin_balance() == total + d[10], "Live Dover chase can continue to 178/4 and reload with the first-clear reward")
			await shot("story-46-dover-win-844")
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
	ck(campaign.coin_balance() == 10075, "All 46 first clears total 10075 coins")
	print("LEVELS 44–46 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
