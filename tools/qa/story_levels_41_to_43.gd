extends SceneTree
const TOUR := "us-tour"
const GREENVILLE := "exhibition-sc-greenville"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DATA := [
	["exhibition-nd-fargo", [485.72,118.54],124,3,90,160,"day","Krazunel","Yavorek","Mavzarel",277,"Frostglass Ermines vs Wickerfin Terns","FGE","Daylight"],
	["exhibition-ks-wichita", [474.24,327.96],137,8,108,150,"golden","Quorzil","Malzorek","Velzovar",282,"Windspindle Harriers vs Copperfen Salamanders","WSH","Golden hour"],
	["exhibition-al-birmingham", [670.52,415.25],141,4,102,174,"night","Zorquent","Darqelon","Qirvoth",287,"Ironfern Kites vs Mossquartz Geckos","IFK","Night"],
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

func deliver(runs: int, wicket := false) -> void:
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.contacted = false
	m.match_card.delivery_striker = m.match_card.striker
	m.end_ball(runs, wicket, "BOWLED" if wicket else ("runs" if runs else "dot"))

func tap_outer_target(pin: Button) -> void:
	# Outside the visible badge, inside the original interactive button.
	var position := pin.get_global_transform_with_canvas() * Vector2(5, 23)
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

func check_last_pair() -> void:
	var card = m.match_card
	ck(m.runs == 137 and m.wickets == 9 and m.balls == 109 and not m.flow.innings_done() and not card.solo and "13 OFF 11" in m.flow.target_lbl.text.to_upper(), "Wicket nine consumes one legal ball but the chase stays live with 13 off 11")
	ck(m.story.active_participants() == {"striker":"Virqalen","partner":"Malzorek","bowler":"Velzovar"} and card.striker == 10 and card.partner == 9 and card.next_index == 11 and card.bat[8].out and card.bat[8].b == 20 and card.bat[10].appeared and not card.bat[10].out and card.bat[10].b == 0, "Number 11 Virqalen replaces Quorzil on strike and Malzorek stays in")

func winning_four() -> void:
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
	ck(campaign.route_length() >= 43 and map._pins.keys().slice(37,40) == [DATA[0][0],DATA[1][0],DATA[2][0]] and map._stage_buttons.keys().slice(0, 3) == ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"], "One route adds Fargo, Wichita and Birmingham alongside the older levels")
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
	await tap_outer_target(map._pins[GREENVILLE])
	ck(map._current == GREENVILLE and map._action.disabled, "Real GUI click beyond the visible badge still previews locked Greenville")
	await shot("story-43-greenville-compact-844")
	map._tour_index.pressed.emit()
	ck(map.venue_chooser_is_open(), "Find a city opens the index")
	for id in map._pins:
		ck(map._chooser.find_child(id, true, false) is Button, "Index includes " + id)
	var locked_row: Button = map._chooser.find_child(DATA[2][0], true, false)
	locked_row.grab_focus()
	await process_frame
	var scroller: ScrollContainer = map._chooser.find_child("VenueScroll", true, false)
	scroller.ensure_control_visible(locked_row)
	ck(scroller.scroll_vertical > 0, "The index scrolls to Birmingham")
	await shot("story-43-tour-index-844")
	locked_row.pressed.emit()
	ck(not map.venue_chooser_is_open() and map._current == DATA[2][0] and map._action.disabled, "Index previews Birmingham without bypassing its lock")
	for i in range(1,40):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing Level %02d still clears" % i)
	map.show_tour(true)
	map._pins[GREENVILLE].pressed.emit()
	ck(map._current == GREENVILLE and not map._action.disabled and campaign.coin_balance() == 8075, "Greenville is available in the same campaign state as the comparison frame")
	await shot("story-43-greenville-available-compact-844")
	ck(not campaign.is_unlocked(DATA[0][0]) and not campaign.record_result({"scenario_id":DATA[0][0],"outcome":"win"}), "Fargo cannot skip Greenville")
	ck(campaign.record_result({"scenario_id":GREENVILLE,"outcome":"win"}) and campaign.coin_balance() == 8350, "Greenville unlocks Fargo and preserves 8350 coins")
	m.ui.open_story_map({"scenario_id":GREENVILLE,"outcome":"win"}, true)
	var total := 8350
	for i in DATA.size():
		var d: Array = DATA[i]
		var id: String = d[0]
		map._pins[id].pressed.emit()
		ck(map._current == id and not map._action.disabled and campaign.level_number(id) == i + 41 and map._levels[id].map.pin == d[1] and campaign.first_clear_coins(id) == d[10], "Ordered city, sourced pin and payout: " + id)
		ck(map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == d[11] and d[13] in map._lighting.text, "Fictional card and lighting: " + id)
		await shot("story-exhibition-%d-card-844" % (i + 41))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and "Fictional exhibition" in m.story.card_sub.text and d[11] in m.story.card_sub.text, "Intro identifies the invented matchup: " + id)
		ck(press("PLAY"), "Play connects: " + id)
		await process_frame
		ck(m.runs == d[2] and m.wickets == d[3] and m.balls == d[4] and m.flow.chase_target == d[5] and m.tod_name == d[6] and m.ui.s_team.text == d[12] and m.story.active_participants() == {"striker":d[7],"partner":d[8],"bowler":d[9]}, "Start checkpoint, lighting and players: " + id)
		if i == 1:
			var next_id: String = DATA[2][0]
			var before := Campaign.open_default()
			ck(before.is_unlocked(id) and before.next_level().get("id") == id and not before.is_unlocked(next_id) and before.coin_balance() == total, "Reload preserves Fargo's win and Wichita's unlock")
			deliver(0, true)
			check_last_pair()
			await shot("story-43-wichita-last-pair-844")
			deliver(0, true)
			await settle()
			var lost := Campaign.open_default()
			ck(m.story.result_saved and m.runs == 137 and m.balls == 110 and m.wickets == 10 and m.match_card.bat[10].out and not m.match_card.bat[9].out and not m.match_card.solo and not m.flow.super_over and lost.last_outcome(id) == "loss" and not lost.is_cleared(id) and not lost.is_unlocked(next_id) and lost.coin_balance() == total, "Tenth wicket ends the chase all out without clear, payment, solo mode or Birmingham unlock")
			await shot("story-43-wichita-loss-844")
			ck(press("RETRY") and m.runs == 137 and m.wickets == 8 and m.balls == 108 and m.match_card.next_index == 10, "Retry restores the opening checkpoint and batting order")
			deliver(0, true)
			check_last_pair()
			for runs in [2, 2, 2, 2, 2]: deliver(runs)
			m.next_ball()
			ck(m.runs == 147 and m.balls == 114 and m.story.active_participants() == {"striker":"Malzorek","partner":"Virqalen","bowler":"Quenryx"}, "The last pair makes 10 together; next over rotates strike and bowler")
			winning_four()
			await settle()
			var won := Campaign.open_default()
			ck(m.story.result_saved and m.runs == 151 and m.wickets == 9 and m.balls == 115 and won.last_outcome(id) == "win" and won.is_cleared(id) and won.is_unlocked(next_id) and won.next_level().get("id") == next_id and won._save.get_value("coin_clear_paid", id, false) == true and won.coin_balance() == total + d[10], "Last pair wins at 151/9; reload shows Birmingham open and 282 paid")
			await shot("story-43-wichita-win-844")
			map._campaign = won
			campaign = won
			ck(press("RETRY"), "Cleared Wichita is replayable on reloaded save")
			deliver(0, true)
			for runs in [2, 2, 2, 2, 2]: deliver(runs)
			m.next_ball()
			winning_four()
			await settle()
			var replay := Campaign.open_default()
			ck(m.story.result_saved and replay.last_outcome(id) == "win" and replay.is_unlocked(next_id) and replay.coin_balance() == total + d[10], "Replay retains the win, unlock and balance without a second payment")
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
	ck(campaign.coin_balance() == 9196, "All 43 first clears total 9196 coins")
	print("LEVELS 41–43 EXHIBITIONS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
