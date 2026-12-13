extends SceneTree
## Cross-format route for Levels 73-75. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const OMAN := "oma-ire-2016-dharamsala"
const BRIS := "ire-uae-2015-brisbane"
const MEL := "ind-pak-2022-melbourne"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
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

func deliver(runs: int, extra := "", wicket := false, illegal := "") -> void:
	m.cur_wide = illegal == "wide"
	m.running_extra = extra
	m.cur_noball = illegal == "no-ball"
	m.trial_live = false
	m.contacted = runs in [4,6] and extra.is_empty() and illegal != "wide"
	m.runs_started = runs in [1, 2, 3] # Exercise the normal completed-run branch without animating contact.
	m.match_card.delivery_striker = m.match_card.striker
	m.end_ball(runs, wicket, "wicket" if wicket else ("runs" if runs else "dot"))
	m.running_extra = ""

func settle() -> void:
	for i in range(180):
		if m.story.settled: return
		await process_frame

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

func over(sequence: Array) -> void:
	for runs in sequence: deliver(runs)
	m.next_ball()

func finish(id: String, result: String, score: int, wickets: int, balls: int, coins: int, history: String) -> void:
	await settle()
	var saved := Campaign.open_default()
	ck(m.story.result_saved and saved.last_outcome(id) == result and saved.is_cleared(id) == (result == "win") and m.runs == score and m.wickets == wickets and m.balls == balls and saved.coin_balance() == coins and not m.flow.super_over, "Saved exact %s and wallet after reload: %s" % [result, id])
	ck(history in m.story.card_body.text, "Historical finish kept separate: " + id)

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 75 and campaign.level_number(OMAN) == 73 and campaign.level_number(BRIS) == 74 and campaign.level_number(MEL) == 75, "The new fixtures append with stable level numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 13 and odi_total >= 11 and (campaign.route_length() != 75 or (t20_total == 13 and odi_total == 11)), "Authored denominators at Level 75 are Tour 51, T20 13, ODI 11")
	for id in [OMAN, BRIS, MEL]:
		select_level(ODI if id == BRIS else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview does not advertise a payout: " + id)
	for n in range(1, 73):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 19110 and not campaign.is_unlocked(BRIS), "Previous clears preserve the 19,110 balance and open only Oman")

	start_level(T20,OMAN)
	ck(("T20 11/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +402 coins", "Oman card shows 402 and T20 progress")
	ck(press("PLAY"), "Oman starts")
	ck(m.TOTAL_BALLS == 120 and m.runs == 137 and m.wickets == 5 and m.balls == 108 and m.flow.chase_target == 155 and m.story.active_participants() == {"striker":"Jatinder","partner":"Amir","bowler":"Boyd"}, "Exact T20 checkpoint for Oman")
	deliver(0,"",true)
	ck(m.story.active_participants().striker == "Sultan" and m.wickets == 6, "Sultan replaces Jatinder")
	over([1,1,0,1,1])
	ck(m.balls == 114 and m.runs == 141 and m.story.active_participants().bowler == "Max", "Max bowls the 20th after six legal deliveries")
	deliver(4,"",false,"no-ball")
	ck(m.runs == 146 and m.balls == 114 and m.free_hit, "Four off a no-ball adds five, no legal ball, and a free hit")
	for r in [4,4,1]: deliver(r)
	await finish(OMAN,"win",155,6,117,19512,"Oman finished 157/8 in 19.4 overs")
	ck(campaign.is_unlocked(BRIS) and not campaign.is_unlocked(MEL) and press("MAP") and map._chapter == T20 and map._current == OMAN and m.TOTAL_BALLS != 120 and not map._reward.visible, "Oman pays 402 and opens only Brisbane")

	start_level(ODI,BRIS)
	ck(("ODI 10/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +404 coins", "Brisbane card shows 404 and ODI progress")
	await shot("story-74-brisbane-intro-844")
	ck(press("PLAY"), "Brisbane starts")
	ck(m.TOTAL_BALLS == 300 and m.runs == 259 and m.wickets == 7 and m.balls == 282 and m.flow.chase_target == 279 and m.story.active_participants() == {"striker":"Gary","partner":"Alex","bowler":"Mohammad"}, "Switch to ODI sets the exact 300-ball cap and checkpoint")
	deliver(4)
	deliver(4)
	deliver(0,"",true)
	ck(m.story.active_participants().striker == "George" and m.wickets == 8, "George comes in after Gary's wicket")
	over([0,1,1])
	ck(m.story.active_participants().bowler == "Amjad" and m.balls == 288, "Amjad bowls the 49th")
	over([0,0,2,1,4,0])
	ck(m.story.active_participants().bowler == "Mohammad" and m.balls == 294, "Mohammad returns for the 50th")
	deliver(1)
	deliver(2)
	await finish(BRIS,"win",279,8,296,19916,"Ireland finished 279/8 in 49.2 overs")
	ck(campaign.is_unlocked(MEL) and press("MAP") and map._chapter == ODI and map._current == BRIS and m.TOTAL_BALLS != 300 and not map._reward.visible, "Brisbane pays 404, restores the cap and opens Melbourne")

	start_level(T20,MEL)
	ck(("T20 12/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +409 coins", "Melbourne card shows 409 and T20 progress")
	await shot("story-75-melbourne-intro-844")
	ck(press("PLAY"), "Melbourne starts")
	ck(m.TOTAL_BALLS == 120 and m.runs == 129 and m.wickets == 4 and m.balls == 108 and m.flow.chase_target == 160 and m.story.active_participants() == {"striker":"Hardik","partner":"Virat","bowler":"Haris"}, "Melbourne restores the 120-ball cap and exact T20 checkpoint")
	over([1,1,0,1,6,6])
	ck(m.runs == 144 and m.balls == 114 and m.story.active_participants() == {"striker":"Hardik","partner":"Virat","bowler":"Mohammad"}, "Six legal deliveries move the game to the final over")
	deliver(0,"",true)
	ck(m.wickets == 5 and m.story.active_participants().striker == "Dinesh", "Dinesh takes over after Hardik is out")
	deliver(1)
	deliver(2)
	deliver(6,"",false,"no-ball")
	ck(m.runs == 154 and m.balls == 117 and m.free_hit, "Melbourne no-ball adds seven and preserves three legal balls")
	deliver(0,"",false,"wide")
	ck(m.runs == 155 and m.balls == 117 and m.free_hit, "Wide also preserves the legal-ball count and free hit")
	deliver(3,"B")
	ck(m.runs == 158 and m.balls == 118 and not m.free_hit and m.match_card.extras.B == 3 and m.story.active_participants().striker == "Dinesh", "Completed legal byes rotate strike and consume the free hit")
	deliver(0)
	ck(m.balls == 119 and m.runs == 158 and not m.flow.innings_done(), "Alternate path remains live with two needed off the last delivery")
	deliver(2)
	await finish(MEL,"win",160,5,120,20325,"India finished 160/6 in 20 overs")
	await shot("story-75-melbourne-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == MEL and ("T20 13/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Melbourne pays 409, returns to its chapter and hides the paid reward")
	print("EXTRAS PATHS 73-75: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
