extends SceneTree
## Cross-format route for Levels 67-69. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const BANGALORE := "eng-ind-2011-bangalore"
const IRELAND := "ire-eng-2011-bangalore"
const PERTH := "pak-zim-2022-perth"
const GQ := "aus-eng-2003-gqeberha"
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

func deliver(runs: int, extra := "") -> void:
	m.cur_wide = false
	m.running_extra = extra
	m.cur_noball = false
	m.trial_live = false
	m.contacted = false
	m.runs_started = runs in [1, 2, 3] # Exercise the normal completed-run branch without animating contact.
	m.match_card.delivery_striker = m.match_card.striker
	m.end_ball(runs, false, "runs" if runs else "dot")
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

func bangalore_setup() -> void:
	for r in [2, 1, 6]: deliver(r)
	deliver(1, "B")
	deliver(2)

func perth_setup() -> void:
	deliver(3)
	ck(m.story.active_participants() == {"striker":"Wasim","partner":"Nawaz","bowler":"Brad"} and m.balls == 115, "A completed three changes strike before the next ball")
	for r in [4, 1, 0, 1]: deliver(r)

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(map._tabs.keys() == [TOUR, T20, ODI] and campaign.route_length() >= 69, "Three chapters and the extended route remain available")
	ck(campaign.level_number(IRELAND) == 55 and campaign.level_number(BANGALORE) == 67 and campaign.level_number(PERTH) == 68 and campaign.level_number(GQ) == 69, "New matches append without renumbering the earlier Bangalore match")
	select_level(ODI, IRELAND)
	ck(map._city.text == "Bangalore, India" and map._matchup.text == "Ireland vs England", "Original Bangalore has its own match label")
	select_level(ODI, BANGALORE)
	ck(map._city.text == "Bangalore, India" and map._matchup.text == "England vs India" and map._action.disabled, "New Bangalore has a different match label and stays locked")
	for id in [PERTH, GQ]:
		select_level(T20 if id == PERTH else ODI, id)
		ck(map._action.disabled and map._current == id, "Locked fixture preview: " + id)
	for n in range(1, 67):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false, "Could not restore pre-tranche progression at Level %d" % n)
			quit(1)
			return
	ck(campaign.coin_balance() == 16776 and campaign.is_unlocked(BANGALORE) and not campaign.is_unlocked(PERTH), "Clearing 66 opens only Bangalore and preserves the reward ladder")

	start_level(ODI, BANGALORE)
	await shot("story-67-bangalore-intro-844")
	ck(press("PLAY"), "Bangalore launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 325 and m.wickets == 8 and m.balls == 294 and m.flow.chase_target == 339 and m.story.active_participants() == {"striker":"Graeme","partner":"Ajmal","bowler":"Munaf"}, "Bangalore loads the exact ODI checkpoint")
	bangalore_setup()
	ck(m.balls == 299 and m.runs == 337 and m.match_card.extras.B == 1 and m.story.active_participants().striker == "Graeme", "Five legal deliveries include the sourced bye and leave Graeme on strike")
	deliver(1)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "tie" and m.runs == 338 and m.wickets == 8 and m.balls == 300 and not m.flow.super_over and m.story.card_title.text == "MATCH TIED", "338/8 at 50 overs saves as a regulation tie with no Super Over")
	ck(campaign.coin_balance() == 16776 and not campaign.is_cleared(BANGALORE) and not campaign.is_unlocked(PERTH), "Outright tie pays nothing, doesn't clear and keeps Perth locked")
	ck("with no tiebreak or winner" in m.story.card_body.text, "History calls the real match an outright tie with no winner")
	await shot("story-67-bangalore-tie-844")
	ck(press("RETRY") and m.runs == 325 and m.balls == 294, "Retry restores Bangalore's checkpoint")
	bangalore_setup()
	deliver(2)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 339 and m.wickets == 8 and m.balls == 300 and campaign.coin_balance() == 17157 and campaign.is_unlocked(PERTH) and not campaign.is_unlocked(GQ), "339 wins the alternate chase, pays 381 and opens only Perth")
	ck("with no tiebreak or winner" in m.story.card_body.text, "An alternate win does not give the real match a winner")
	await shot("story-67-bangalore-win-844")
	ck(press("MAP") and map._chapter == ODI and map._current == BANGALORE and m.TOTAL_BALLS != 300, "Bangalore returns to its ODI card and restores ordinary limits")

	start_level(T20, PERTH)
	ck(press("PLAY"), "Perth launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 120 and m.wickets == 6 and m.balls == 114 and m.flow.chase_target == 131 and m.story.active_participants().striker == "Nawaz", "ODI to T20 switch restores the 120-ball cap and exact Perth state")
	for r in range(3):
		perth_setup()
		deliver(r)
		await settle()
		var outcome: String = ["loss","tie","win"][r]
		ck(m.story.result_saved and m.story.last_result.outcome == outcome and m.balls == 120 and m.runs == 129 + r and not m.flow.super_over, "Perth saves %s correctly at %d" % [outcome, 129 + r])
		ck("Zimbabwe won by one run" in m.story.card_body.text and campaign.coin_balance() == (17540 if r == 2 else 17157) and campaign.is_unlocked(GQ) == (r == 2), "Only a win pays and unlocks Gqeberha; real Zimbabwe win remains")
		if r < 2: ck(press("RETRY") and m.runs == 120 and m.balls == 114, "Perth retry preserves the starting chase")
	await shot("story-68-perth-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == PERTH and m.TOTAL_BALLS != 120, "Perth returns to its T20 card and restores ordinary limits")

	start_level(ODI, GQ)
	await shot("story-69-gqeberha-intro-844")
	ck(press("PLAY"), "Gqeberha launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 191 and m.wickets == 8 and m.balls == 288 and m.flow.chase_target == 205 and m.story.active_participants() == {"striker":"Michael","partner":"Andy","bowler":"James"}, "T20 to ODI restores the exact two-over Gqeberha checkpoint and cap")
	m.ui.show_match_card()
	ck("Michael" in m.ui.card_batting.text and "Andy" in m.ui.card_batting.text and "121" not in m.ui.card_batting.text and m.ui.card_note.text == "Active players only", "Legal game counts are not shown as the official balls faced")
	m.ui.card_overlay.hide()
	over([1, 6, 4, 1, 0, 0])
	ck(m.runs == 203 and m.balls == 294 and m.match_card.figures[0].b == 6 and m.story.active_participants().bowler == "Andrew", "Gqeberha rotates from James to Andrew after six legal balls")
	for r in [0, 0, 1, 4]: deliver(r)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 208 and m.wickets == 8 and m.balls == 298 and campaign.coin_balance() == 17925, "Gqeberha wins at 208/8 in 49.4 for 385 and 17,925 overall")
	ck("Australia finished 208/8 in 49.4 overs" in m.story.card_body.text, "Gqeberha retains the real Australian win")
	ck(press("MAP") and map._chapter == ODI and map._current == GQ and m.TOTAL_BALLS != 300, "Gqeberha returns to its ODI card and restores ordinary limits")
	print("TIE FINISHES 67-69: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
