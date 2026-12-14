extends SceneTree
const TOUR := "us-tour"
const BURLINGTON := "exhibition-vt-burlington"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DATA := [
	["exhibition-ct-hartford", [885.78,187.05],132,4,96,160,"day","Qeltravin","Brezovar","Xolvarin",307,"Emberbrook Voles vs Spindlewood Cranes","EBV","Daylight"],
	["exhibition-nh-manchester", [898.60,154.75],138,7,102,170,"night","Korilvek","Varnolix","Calvorix",312,"Granitewake Owls vs Whorlstone Foxes","GWO","Night"],
	["exhibition-me-portland", [913.61,135.06],169,3,114,180,"golden","Brexovar","Porquelin","Quenvarik",314,"Spruceglass Puffins vs Ridgequill Lynxes","SGP","Golden hour"],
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
	ck(campaign.route_length() >= 52 and map._pins.keys().slice(46,49) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One route adds Hartford, Manchester and Portland, ME alongside the older levels")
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
	ck(unique.size() >= 48 and missing == ["AK", "HI"].filter(func(code: String) -> bool: return not unique.has(code)), "Manifest state coverage counts unique postal codes, not stops")
	ck(map._region_key == "overview" and map._overview.is_visible_in_tree() and not map._northeast.is_visible_in_tree(), "U.S. overview is the default")
	map._region_toggle.pressed.emit()
	ck(map._region_key == "northeast" and map._northeast.is_visible_in_tree() and not map._overview.is_visible_in_tree(), "Northeast toggle isolates the zoom and its tap targets")
	for i in range(3):
		var id: String = DATA[i][0]
		await tap_outer_target(map._pins[id], 5.0 if i != 1 else 45.0)
		var endpoint: Vector2 = map._level_anchor(map._levels[id])
		var center: Vector2 = map._display_marker_center(map._levels[id])
		var locator_required := not Rect2(center - Vector2(14, 11.5), Vector2(28, 23)).grow(8).has_point(endpoint)
		ck(map._current == id and map._action.disabled and (not locator_required or (map._city_locator.visible and map._city_link.points[1].is_equal_approx(endpoint))), "Tap outside compact plate opens locked city and exact location: " + id)
		await shot("story-49-%s-locked-844" % id)
	map._region_toggle.pressed.emit()
	ck(map._region_key == "overview" and map._current == "usa-pak-2024-dallas" and not map._pins[DATA[0][0]].is_visible_in_tree(), "Overview restores the previous nationwide stop and hides regional targets")
	var portlands := ["exhibition-or-portland", "exhibition-me-portland"]
	var regions := ["overview", "northeast"]
	var endpoints: Array[Vector2] = []
	for i in range(2):
		var id: String = portlands[i]
		map._tour_index.pressed.emit()
		ck(map.venue_chooser_is_open(), "Find a city opens the nationwide index")
		var row: Button = map._chooser.find_child(id, true, false)
		ck(row.get_child(0).text.ends_with("Portland, OR" if i == 0 else "Portland, ME"), "Index explicitly distinguishes state for " + id)
		row.grab_focus()
		await process_frame
		var scroller: ScrollContainer = map._chooser.find_child("VenueScroll", true, false)
		scroller.ensure_control_visible(row)
		await shot("story-52-%s-index-844" % id)
		row.pressed.emit()
		var anchor: Vector2 = map._level_anchor(map._levels[id])
		ck(not map.venue_chooser_is_open() and map._current == id and map._action.disabled and map._region_key == regions[i] and map._city_locator.visible and map._city_link.points[1].is_equal_approx(anchor), "Index opens the correct Portland view and city locator: " + id)
		endpoints.append(anchor)
		await shot("story-52-%s-preview-844" % id)
	ck(endpoints[0] != endpoints[1], "The two Portland anchors are different")
	for i in range(1,49):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing Level %02d still clears" % i)
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "Hartford cannot skip Burlington")
	ck(campaign.record_result({"scenario_id":BURLINGTON,"outcome":"win"}) and campaign.coin_balance() == 10981, "Burlington unlocks Hartford and preserves 10981 coins")
	m.ui.open_story_map({"scenario_id":BURLINGTON,"outcome":"win"}, true)
	var total := 10981
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and not map._action.disabled and campaign.level_number(id) == i + 50 and map._levels[id].map.pin == d[1] and campaign.first_clear_coins(id) == d[10], "Ordered city, sourced pin and payout: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card and lighting: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 50))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if i == 2:
			var before := Campaign.open_default()
			ck(before.is_unlocked(id) and before.next_level().get("id") == id and before.coin_balance() == total, "Reload confirms Maine unlock and unpaid balance")
			for runs in [2, 2, 2, 2, 2]: deliver(runs)
			ck(m.runs == 179 and m.balls == 119 and m.wickets == 3 and not m.flow.innings_done(), "At 179/3 with one legal ball left, chase stays live")
			deliver(0)
			await settle()
			var tied := Campaign.open_default()
			ck(m.story.result_saved and m.runs == 179 and m.balls == 120 and tied.last_outcome(id) == "tie" and not tied.is_cleared(id) and tied.next_level().get("id") == id and tied.coin_balance() == total and not m.flow.super_over, "Last legal dot ties without unlocking or paying")
			await shot("story-52-maine-tie-844")
			ck(press("RETRY") and m.runs == 169 and m.balls == 114, "Retry resets the checkpoint")
			for runs in [2, 2, 2, 2, 2]: deliver(runs)
			m.cur_wide = true
			m.cur_noball = false
			m.contacted = false
			m.trial_live = false
			var batter_balls: int = m.match_card.bat[m.match_card.striker].b
			var wides_before: int = m.match_card.extras.W
			m.match_card.delivery_striker = m.match_card.striker
			m.end_ball(0, false, "wide")
			await settle()
			var won := Campaign.open_default()
			ck(m.story.result_saved and m.runs == 180 and m.wickets == 3 and m.balls == 119 and m.match_card.bat[m.match_card.striker].b == batter_balls and m.match_card.extras.W == wides_before + 1 and won.is_cleared(id) and won.last_outcome(id) == "win" and won._save.get_value("coin_clear_paid", id, false) == true and won.coin_balance() == total + d[10], "Winning wide scores the extra without consuming the legal ball or facing it, and pays 314 on reload")
			await shot("story-52-maine-wide-win-844")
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
	ck(campaign.coin_balance() == 11914, "All 52 first clears total 11914 coins")
	print("LEVELS 50–52 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
