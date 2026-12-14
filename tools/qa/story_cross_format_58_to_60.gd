extends SceneTree
## Cross-format route for Levels 58-60. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const NAGPUR := "sa-ind-2011-nagpur"
const SYDNEY := "eng-sl-2022-sydney"
const JOHANNESBURG := "pak-ind-2007-johannesburg"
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

func select_level(chapter: String, id: String) -> void:
	map._tabs[chapter].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(chapter, {})
	ck(rows.has(id), "Chapter row exists: " + id)
	if not rows.has(id): return
	rows[id].pressed.emit()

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
	ck(campaign.route_length() >= 60 and campaign.level_number(NAGPUR) == 58 and campaign.level_number(SYDNEY) == 59 and campaign.level_number(JOHANNESBURG) == 60, "Nagpur, Sydney and Johannesburg extend the saved route without renumbering")
	ck(map._tabs.keys() == [TOUR, T20, ODI], "The existing U.S. Tour, T20 and ODI tabs stay in place")
	select_level(ODI, NAGPUR)
	ck(map._current == NAGPUR and map._action.disabled and "LEVEL 58" in map._kicker.text, "Nagpur has a locked ODI preview before Level 57")
	await shot("story-cross-format-58-locked-844")
	select_level(T20, SYDNEY)
	ck(map._current == SYDNEY and map._action.disabled and "LEVEL 59" in map._kicker.text, "Sydney has a locked T20 preview before Nagpur")
	select_level(T20, JOHANNESBURG)
	ck(map._current == JOHANNESBURG and map._action.disabled and "LEVEL 60" in map._kicker.text, "Johannesburg has a locked T20 preview before Sydney")
	await shot("story-cross-format-60-locked-844")

	var expected_level := 1
	while true:
		var next: Dictionary = campaign.next_level()
		if next.is_empty() or int(next.campaign_level) > 57:
			break
		ck(int(next.campaign_level) == expected_level and campaign.record_result({"scenario_id": next.id, "outcome": "win"}), "Saved route still clears Level %d" % expected_level)
		expected_level += 1
	ck(expected_level == 58 and campaign.coin_balance() == 13540 and campaign.is_unlocked(NAGPUR) and not campaign.is_unlocked(SYDNEY), "Level 57 opens Nagpur without opening the T20 switch")

	start_level(ODI, NAGPUR)
	ck("Win in regulation" in m.story.card_body.text and "Robin on strike, Faf at the other end" in m.story.card_body.text, "Nagpur intro gives the exact ODI checkpoint and regulation rule")
	await shot("story-cross-format-58-intro-844")
	ck(press("PLAY"), "Nagpur play connects")
	await process_frame
	ck(m.TOTAL_BALLS == 300 and m.balls == 294 and m.runs == 284 and m.wickets == 7 and m.flow.chase_target == 297 and m.tod_name == "dusk" and m.story.active_participants() == {"striker":"Robin", "partner":"Faf", "bowler":"Ashish"}, "Nagpur starts 13 off 6 at the 50-over cap")
	for runs in [4, 6, 2, 4]: deliver(runs)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 300 and m.balls == 298 and campaign.coin_balance() == 13883 and campaign.is_unlocked(SYDNEY) and not campaign.is_unlocked(JOHANNESBURG), "Nagpur win pays 343 and opens only Sydney")
	ck("South Africa finished 300/7 in 49.4 overs" in m.story.card_body.text, "Nagpur keeps the real finish beside the player's result")
	ck(press("MAP") and map._chapter == ODI and map._current == NAGPUR and m.TOTAL_BALLS != 300, "Nagpur result returns to the ODI tab and restores the ordinary cap")

	start_level(T20, SYDNEY)
	ck("5 off 6 to win" in m.story.card_body.text and "Ben on strike, Chris at the other end" in m.story.card_body.text, "Sydney intro gives the exact T20 checkpoint")
	await shot("story-cross-format-59-intro-844")
	ck(press("PLAY"), "Sydney play connects")
	await process_frame
	ck(m.TOTAL_BALLS == 120 and m.balls == 114 and m.runs == 137 and m.wickets == 6 and m.flow.chase_target == 142 and m.tod_name == "night" and m.story.active_participants() == {"striker":"Ben", "partner":"Chris", "bowler":"Lahiru"}, "Switching from ODI to Sydney resets the cap to 20 overs")
	for runs in [2, 1, 0, 4]: deliver(runs)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 144 and m.balls == 118 and campaign.coin_balance() == 14228 and campaign.is_unlocked(JOHANNESBURG), "Sydney win pays 345 and opens Johannesburg")
	ck("England finished 144/6 in 19.4 overs" in m.story.card_body.text, "Sydney keeps the real finish beside the player's result")
	ck(press("MAP") and map._chapter == T20 and map._current == SYDNEY and m.TOTAL_BALLS != 120, "Sydney result returns to the T20 tab and restores the ordinary cap")

	start_level(T20, JOHANNESBURG)
	ck("13 off 6 to win" in m.story.card_body.text and "1 wicket in hand" in m.story.card_body.text and "Misbah on strike, Asif at the other end" in m.story.card_body.text, "Johannesburg intro identifies the last pair")
	ck(press("PLAY"), "Johannesburg play connects")
	await process_frame
	ck(m.TOTAL_BALLS == 120 and m.TOTAL_WICKETS == 10 and m.balls == 114 and m.runs == 145 and m.wickets == 9 and m.flow.chase_target == 158 and m.tod_name == "night" and m.story.active_participants() == {"striker":"Misbah", "partner":"Asif", "bowler":"Joginder"}, "Johannesburg starts 13 off 6 with one wicket in hand")
	deliver(0, false, true)
	deliver(0)
	deliver(6)
	deliver(0, true)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "loss" and m.runs == 152 and m.wickets == 10 and m.balls == 117 and campaign.coin_balance() == 14228 and not campaign.is_cleared(JOHANNESBURG) and m.story.card_title.text == "FELL SHORT", "Johannesburg last-pair all-out loss saves without coins or a clear")
	ck("Pakistan were all out for 152 in 19.3 overs" in m.story.card_body.text and "India won" in m.story.card_body.text, "Johannesburg loss preserves the historical result")
	await shot("story-cross-format-60-loss-844")
	ck(press("RETRY") and m.balls == 114 and m.runs == 145 and m.wickets == 9 and m.TOTAL_BALLS == 120, "Johannesburg retry restores the exact last-pair checkpoint")
	for runs in [6, 4, 2]: deliver(runs)
	ck(m.runs == 157 and m.balls == 117 and m.wickets == 9 and not m.flow.innings_done(), "Johannesburg alternate chase reaches the last ball still one short")
	deliver(1)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 158 and m.wickets == 9 and m.balls == 118 and campaign.coin_balance() == 14583 and campaign.is_cleared(JOHANNESBURG), "Johannesburg alternate win clears once and pays 355")
	ck("Pakistan were all out for 152 in 19.3 overs" in m.story.card_body.text and "India won" in m.story.card_body.text, "Johannesburg alternate win does not overwrite what really happened")
	await shot("story-cross-format-60-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == JOHANNESBURG and m.TOTAL_BALLS != 120, "Johannesburg result returns to its T20 card and restores ordinary limits")
	print("CROSS FORMAT 58-60: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
