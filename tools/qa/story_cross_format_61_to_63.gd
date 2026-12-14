extends SceneTree
## Cross-format route for Levels 61-63. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const MUMBAI := "wi-ind-2016-mumbai"
const BIRMINGHAM := "pak-nz-2019-birmingham"
const BRIDGETOWN := "eng-wi-2007-bridgetown"
var m: Node
var map: Control
var campaign: RefCounted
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

func deliver(runs: int, wicket := false, wide := false) -> void:
	m.cur_wide = wide
	m.cur_noball = false
	m.trial_live = false
	m.contacted = false
	m.match_card.delivery_striker = m.match_card.striker
	var note := "wide" if wide else ("wicket" if wicket else ("runs" if runs else "dot"))
	m.end_ball(runs, wicket, note)

func settle() -> void:
	for i in range(180):
		if m.story.settled: return
		await process_frame

func complete_odd_run() -> void:
	m.kill_run_tweens()
	m.swap_strike()

func select_level(chapter: String, id: String) -> void:
	map._tabs[chapter].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(chapter, {})
	ck(rows.has(id), "Chapter row exists: " + id)
	if rows.has(id): rows[id].pressed.emit()

func start_level(chapter: String, id: String) -> void:
	select_level(chapter, id)
	ck(map._current == id and not map._action.disabled, "Unlocked cross-format challenge: " + id)
	map._action.pressed.emit()
	ck(m.story.level.get("id") == id, "Fixture intro loaded: " + id)

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 63 and campaign.level_number(MUMBAI) == 61 and campaign.level_number(BIRMINGHAM) == 62 and campaign.level_number(BRIDGETOWN) == 63, "Mumbai, Birmingham and Bridgetown extend the saved route without renumbering")
	ck(map._tabs.keys() == [TOUR, T20, ODI], "The existing U.S. Tour, T20 and ODI tabs stay in place")
	select_level(T20, MUMBAI)
	ck(map._current == MUMBAI and map._action.disabled and "LEVEL 61" in map._kicker.text, "Mumbai has a locked T20 preview before Level 60")
	await shot("story-61-mumbai-locked-844")
	select_level(ODI, BRIDGETOWN)
	ck(map._current == BRIDGETOWN and map._action.disabled and "LEVEL 63" in map._kicker.text and "Clear Level 62" in map._status.text, "Bridgetown has a locked ODI preview behind Birmingham")
	await shot("story-63-bridgetown-locked-844")

	var expected_level := 1
	while true:
		var next: Dictionary = campaign.next_level()
		if next.is_empty() or int(next.campaign_level) > 60:
			break
		ck(int(next.campaign_level) == expected_level and campaign.record_result({"scenario_id": next.id, "outcome": "win"}), "Saved route still clears Level %d" % expected_level)
		expected_level += 1
	ck(expected_level == 61 and campaign.coin_balance() == 14583 and campaign.is_unlocked(MUMBAI) and not campaign.is_unlocked(BIRMINGHAM), "Level 60 opens Mumbai without opening the ODI switch")

	start_level(T20, MUMBAI)
	ck("8 off 6 to win" in m.story.card_body.text and "Lendl on strike, Andre at the other end" in m.story.card_body.text, "Mumbai intro gives the exact T20 checkpoint")
	await shot("story-61-mumbai-intro-844")
	ck(press("PLAY"), "Mumbai play connects")
	await process_frame
	ck(m.TOTAL_BALLS == 120 and m.balls == 114 and m.runs == 185 and m.wickets == 3 and m.flow.chase_target == 193 and m.tod_name == "night" and m.story.active_participants() == {"striker":"Lendl", "partner":"Andre", "bowler":"Virat"}, "Mumbai starts 8 off 6 at the 20-over cap")
	m.ui.show_match_card()
	ck("Lendl" in m.ui.card_batting.text and "Andre" in m.ui.card_batting.text and not ("81" in m.ui.card_batting.text) and not ("48" in m.ui.card_batting.text) and m.ui.card_note.text == "Active players only", "Mumbai scorecard does not present legal game deliveries as the official balls-faced count")
	m.ui.card_overlay.hide()
	for runs in [1, 0, 4, 6]: deliver(runs)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 196 and m.balls == 118 and campaign.coin_balance() == 14940 and campaign.is_unlocked(BIRMINGHAM) and not campaign.is_unlocked(BRIDGETOWN), "Mumbai win pays 357 and opens only Birmingham")
	ck("West Indies finished 196/3 in 19.4 overs" in m.story.card_body.text, "Mumbai keeps the real finish beside the player's result")
	ck(press("MAP") and map._chapter == T20 and map._current == MUMBAI and m.TOTAL_BALLS != 120, "Mumbai result returns to the T20 tab and restores the ordinary cap")

	start_level(ODI, BIRMINGHAM)
	ck("1 off 6 to win" in m.story.card_body.text and "Sarfaraz on strike, Babar at the other end" in m.story.card_body.text, "Birmingham intro gives the exact ODI checkpoint")
	await shot("story-62-birmingham-intro-844")
	ck(press("PLAY"), "Birmingham play connects")
	await process_frame
	ck(m.TOTAL_BALLS == 300 and m.balls == 294 and m.runs == 237 and m.wickets == 4 and m.flow.chase_target == 238 and m.tod_name == "day" and m.story.active_participants() == {"striker":"Sarfaraz", "partner":"Babar", "bowler":"Lockie"}, "Birmingham starts 1 off 6 at the 50-over cap")
	ck(m.match_card.bat[2].r == 101 and not ("Babar · 100" in m.ui.banner.text), "Babar's carried century loads without firing a new milestone")
	for i in range(6): deliver(0)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "tie" and m.runs == 237 and m.balls == 300 and campaign.coin_balance() == 14940 and not campaign.is_cleared(BIRMINGHAM) and not campaign.is_unlocked(BRIDGETOWN) and not m.flow.super_over and m.story.card_title.text == "MATCH TIED", "Birmingham no-run tie saves without coins, a clear or a generic Super Over")
	ck("Pakistan finished 241/4 in 49.1 overs" in m.story.card_body.text, "Birmingham tie keeps the actual Pakistan win separate")
	await shot("story-62-birmingham-tie-844")
	ck(press("RETRY") and m.balls == 294 and m.runs == 237 and m.TOTAL_BALLS == 300, "Birmingham retry restores the exact 50-over checkpoint")
	deliver(0, false, true)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 238 and m.balls == 294 and m.match_card.extras.W == 1 and campaign.coin_balance() == 15299 and campaign.is_cleared(BIRMINGHAM) and campaign.is_unlocked(BRIDGETOWN), "Birmingham wide wins before another legal ball, pays 359 and opens Bridgetown")
	ck("Pakistan finished 241/4 in 49.1 overs" in m.story.card_body.text, "Birmingham wide win does not overwrite the real finish")
	await shot("story-62-birmingham-wide-win-844")
	ck(press("MAP") and map._chapter == ODI and map._current == BIRMINGHAM and m.TOTAL_BALLS != 300, "Birmingham result returns to the ODI tab and restores the ordinary cap")

	start_level(ODI, BRIDGETOWN)
	ck("4 off 6 to win" in m.story.card_body.text and "2 wickets in hand" in m.story.card_body.text and "Stuart on strike, Paul at the other end" in m.story.card_body.text, "Bridgetown intro identifies the closing pair")
	await shot("story-63-bridgetown-intro-844")
	ck(press("PLAY"), "Bridgetown play connects")
	await process_frame
	ck(m.TOTAL_BALLS == 300 and m.balls == 294 and m.runs == 297 and m.wickets == 8 and m.flow.chase_target == 301 and m.tod_name == "day" and m.story.active_participants() == {"striker":"Stuart", "partner":"Paul", "bowler":"Dwayne"}, "Bridgetown starts 4 off 6 with two wickets in hand")
	deliver(1)
	complete_odd_run()
	deliver(0, true)
	ck(m.wickets == 9 and not m.flow.innings_done() and m.story.active_participants() == {"striker":"James", "partner":"Stuart", "bowler":"Dwayne"}, "Bridgetown's ninth wicket brings in the last batter instead of ending the chase")
	await shot("story-63-bridgetown-nine-down-844")
	deliver(0, true)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "loss" and m.runs == 298 and m.wickets == 10 and campaign.coin_balance() == 15299 and not campaign.is_cleared(BRIDGETOWN) and m.story.card_title.text == "FELL SHORT", "Bridgetown's tenth wicket ends the chase as a loss")
	ck("England finished 301/9 in 49.5 overs" in m.story.card_body.text, "Bridgetown all-out path preserves England's actual one-wicket win")
	await shot("story-63-bridgetown-loss-844")
	ck(press("RETRY") and m.balls == 294 and m.runs == 297 and m.wickets == 8 and m.TOTAL_BALLS == 300, "Bridgetown retry restores the exact 50-over checkpoint")
	deliver(1)
	complete_odd_run()
	deliver(0, true)
	ck(m.wickets == 9 and m.story.active_participants().striker == "James" and not m.flow.innings_done(), "Bridgetown retry also brings James in at nine down")
	for runs in [1, 0, 2]: deliver(runs)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 301 and m.wickets == 9 and m.balls == 299 and campaign.coin_balance() == 15663 and campaign.is_cleared(BRIDGETOWN), "Bridgetown win pays 364 after the last batter enters")
	ck("England finished 301/9 in 49.5 overs" in m.story.card_body.text, "Bridgetown win matches and preserves the historical finish")
	await shot("story-63-bridgetown-win-844")
	ck(press("MAP") and map._chapter == ODI and map._current == BRIDGETOWN and m.TOTAL_BALLS != 300, "Bridgetown result returns to its ODI card and restores ordinary limits")
	print("CROSS FORMAT 61-63: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
