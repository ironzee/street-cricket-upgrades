extends SceneTree
const TOUR := "us-tour"
const DOVER := "exhibition-de-dover"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DATA := [
	["exhibition-nj-newark", [866.84,215.88],135,3,96,163,"night","Pranvel","Zorqavel","Ravquell",298,"Cinderfern Ibex vs Bronzewake Crows","CFI","Night"],
	["exhibition-ri-providence", [906.11,180.44],151,7,108,172,"golden","Terravox","Vornexal","Elnovar",303,"Breakwater Rails vs Slateberry Stoats","BWR","Golden hour"],
	["exhibition-vt-burlington", [862.48,129.14],142,2,102,162,"day","Nylvarek","Zelquon","Bravorth",305,"Maplequartz Pikas vs Ridgetide Herons","MQP","Daylight"],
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
	ck(campaign.route_length() >= 49 and map._pins.keys().slice(43,46) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One route adds Newark, Providence and Burlington alongside the older levels")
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
	var unique := {}
	for level in campaign.chapter_levels(TOUR): unique[level.map.state] = true
	var missing := Array(STATES.split(" ")).filter(func(code: String) -> bool: return not unique.has(code))
	ck(unique.size() >= 45 and missing == ["AK", "CT", "HI", "ME", "NH"].filter(func(code: String) -> bool: return not unique.has(code)), "Manifest state coverage counts unique postal codes, not stops")
	ck(map._region_key == "overview" and map._overview.is_visible_in_tree() and not map._northeast.is_visible_in_tree(), "U.S. overview is the default")
	map._region_toggle.pressed.emit()
	ck(map._region_key == "northeast" and map._northeast.is_visible_in_tree() and not map._overview.is_visible_in_tree(), "Northeast toggle isolates the zoom and its tap targets")
	for i in range(3):
		var id: String = DATA[i][0]
		await tap_outer_target(map._pins[id], 5.0 if i != 1 else 45.0)
		var endpoint: Vector2 = map._level_anchor(map._levels[id])
		ck(map._current == id and map._action.disabled and map._city_locator.visible and map._city_link.points[1].is_equal_approx(endpoint), "Tap outside compact plate opens locked city and exact location: " + id)
		await shot("story-49-%s-locked-844" % id)
	map._region_toggle.pressed.emit()
	ck(map._region_key == "overview" and map._current == "usa-pak-2024-dallas" and not map._pins[DATA[0][0]].is_visible_in_tree(), "Overview restores the previous nationwide stop and hides regional targets")
	map._tour_index.pressed.emit()
	ck(map.venue_chooser_is_open(), "Find a city opens the index from the overview")
	for id in map._pins:
		ck(map._chooser.find_child(id, true, false) is Button, "Index includes " + id)
	var locked_row: Button = map._chooser.find_child(DATA[2][0], true, false)
	locked_row.grab_focus()
	await process_frame
	var scroller: ScrollContainer = map._chooser.find_child("VenueScroll", true, false)
	scroller.ensure_control_visible(locked_row)
	ck(scroller.scroll_vertical > 0, "Index scrolls to the Northeast rows")
	await shot("story-49-tour-index-844")
	locked_row.pressed.emit()
	ck(not map.venue_chooser_is_open() and map._current == DATA[2][0] and map._action.disabled and map._region_key == "northeast", "Index switches to the right Northeast view without bypassing the lock")
	for i in range(1,46):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing Level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "Newark cannot skip Dover")
	ck(campaign.record_result({"scenario_id":DOVER,"outcome":"win"}) and campaign.coin_balance() == 10075, "Dover unlocks Newark and preserves 10075 coins")
	m.ui.open_story_map({"scenario_id":DOVER,"outcome":"win"}, true)
	var total := 10075
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and not map._action.disabled and campaign.level_number(id) == i + 47 and map._levels[id].map.pin == d[1] and campaign.first_clear_coins(id) == d[10], "Ordered city, sourced pin and payout: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card and lighting: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 47))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if i != 1:
			var before := Campaign.open_default()
			ck(before.is_unlocked(id) and before.next_level().get("id") == id and before.coin_balance() == total, "Reload preserves the gate and unpaid balance: " + id)
			var stand = m.match_card
			var opener: int = stand.striker
			if i == 0:
				deliver(1, true)
				ck(m.runs == 136 and m.balls == 97 and stand.bat[opener].r == 50 and stand.bat[opener].b == 33 and m.ui.banner.text == "Pranvel · 50" and m.story.active_participants().striker == "Zorqavel" and not m.flow.innings_done(), "Newark single brings up exactly 50 off 33, changes strike and keeps chase live")
				await shot("story-49-newark-fifty-844")
			else:
				m.ui.banner.text = ""
				hit_four()
				ck(m.runs == 146 and m.balls == 103 and stand.bat[opener].r == 62 and stand.bat[opener].b == 35 and m.ui.banner.text != "Nylvarek · 50" and m.ui.bnd_pill.text == "FOUR" and not m.flow.innings_done(), "Burlington batter begins on 58, reaches 62 on live four, and does not announce fifty again")
				await shot("story-49-burlington-four-844")
			await finish(int(d[5]) - 1, 1)
			var won := Campaign.open_default()
			ck(m.story.result_saved and won.is_cleared(id) and won.last_outcome(id) == "win" and won._save.get_value("coin_clear_paid", id, false) == true and won.coin_balance() == total + d[10], "Win pays once and reload reads the result: " + id)
		elif visual:
			m.story.abort()
			ck(campaign.record_result({"scenario_id":id,"outcome":"win"}), "Visual setup saves exhibition win: " + id)
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			await finish(int(d[5]) - 1, 1)
		if i != 1 or not visual:
			ck(m.story.result_saved and campaign.is_cleared(id) and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text, "Regulation win saves without fictional historical finish: " + id)
			ck(press("MAP"), "Win returns to the atlas: " + id)
		total += d[10]
		ck(campaign.coin_balance() == total and map._current == id and map._atlas.visible, "Result returns to its city with one reward: " + id)
	ck(campaign.coin_balance() == 10981, "All 49 first clears total 10981 coins")
	print("LEVELS 47–49 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
