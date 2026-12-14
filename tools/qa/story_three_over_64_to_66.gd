extends SceneTree
## Cross-format route for Levels 64-66. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const ABU := "aus-sa-2021-abu-dhabi"
const DHAR := "nz-aus-2023-dharamsala"
const GEELONG := "nam-uae-2022-geelong"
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
	m.runs_started = runs in [1, 2, 3] # Exercise the normal completed-run branch without animating contact.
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
	if rows.has(id): rows[id].pressed.emit()

func start_level(chapter: String, id: String) -> void:
	select_level(chapter, id)
	ck(map._current == id and not map._action.disabled, "Unlocked cross-format challenge: " + id)
	map._action.pressed.emit()
	ck(m.story.level.get("id") == id, "Fixture intro loaded: " + id)

func over(sequence: Array) -> void:
	for runs in sequence: deliver(runs)
	m.next_ball()

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 66 and campaign.level_number(ABU) == 64 and campaign.level_number(DHAR) == 65 and campaign.level_number(GEELONG) == 66, "New chases follow the original 63 levels")
	ck(map._tabs.keys() == [TOUR, T20, ODI], "The three existing tabs remain")
	for id in [ABU, DHAR, GEELONG]:
		select_level(ODI if id == DHAR else T20, id)
		ck(map._current == id and map._action.disabled, "Locked preview remains visible: " + id)
	for n in range(1, 64):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false, "Could not restore pre-tranche progression at Level %d" % n)
			quit(1)
			return
	ck(campaign.coin_balance() == 15663 and campaign.is_unlocked(ABU) and not campaign.is_unlocked(DHAR), "Level 63 opens only Abu Dhabi and all earlier rewards are intact")

	start_level(T20, ABU)
	await shot("story-64-abu-intro-844")
	ck(press("PLAY"), "Abu Dhabi starts through its T20 card")
	ck(m.TOTAL_BALLS == 120 and m.runs == 94 and m.wickets == 5 and m.balls == 102 and m.flow.chase_target == 119 and m.tod_name == "day" and m.story.active_participants() == {"striker":"Marcus","partner":"Matthew","bowler":"Dwaine"}, "Abu Dhabi loads the exact three-over checkpoint")
	deliver(0, false, true)
	ck(m.runs == 95 and m.balls == 102 and m.match_card.extras.W == 1 and m.story.active_participants().bowler == "Dwaine", "Wide adds a run, not a legal ball or change of bowler")
	for i in range(5):
		var previous: String = m.story.active_participants().striker
		deliver(1)
		ck(m.story.active_participants().striker != previous and m.story.active_participants().bowler == "Dwaine", "Legal single %d swaps strike but keeps Dwaine" % (i + 1))
	deliver(1)
	m.next_ball()
	ck(m.runs == 101 and m.balls == 108 and m.match_card.figures[0].b == 6 and m.story.active_participants() == {"striker":"Matthew","partner":"Marcus","bowler":"Anrich"} and m.ui.oc_pill.text.begins_with("OVER 18:"), "Only the sixth legal ball closes over 18, rotates strike and starts Anrich")
	await shot("story-64-abu-over19-844")
	over([4, 4, 2, 0, 0, 0])
	ck(m.balls == 114 and m.runs == 111 and m.match_card.figures[1].b == 6 and m.story.active_participants().bowler == "Dwaine", "Dwaine returns to bowl the 20th after Anrich's six legal balls")
	for r in [2, 2, 0, 6]: deliver(r)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 121 and m.balls == 118 and campaign.coin_balance() == 16029 and campaign.is_unlocked(DHAR) and not campaign.is_unlocked(GEELONG), "Abu Dhabi win pays 366 and opens only Dharamsala")
	ck("Australia finished 121/5 in 19.4 overs" in m.story.card_body.text, "Abu Dhabi preserves the source result")
	ck(press("MAP") and map._chapter == T20 and map._current == ABU and m.TOTAL_BALLS != 120, "Map returns to the originating T20 card and restores ordinary limits")

	start_level(ODI, DHAR)
	await shot("story-65-dhar-intro-844")
	ck(press("PLAY"), "Dharamsala starts through the ODI card")
	ck(m.TOTAL_BALLS == 300 and m.runs == 346 and m.wickets == 8 and m.balls == 282 and m.flow.chase_target == 389 and m.tod_name == "day" and m.story.active_participants() == {"striker":"James","partner":"Trent","bowler":"Mitchell"}, "The T20 to ODI switch sets 300 legal balls and the right checkpoint")
	over([0, 0, 0, 0, 0, 0])
	ck(m.balls == 288 and m.story.active_participants().bowler == "Josh", "Josh bowls the 49th")
	over([0, 0, 0, 0, 0, 0])
	ck(m.balls == 294 and m.story.active_participants().bowler == "Mitchell", "Mitchell returns for the 50th")
	over([0, 0, 0, 0, 0, 0])
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "loss" and m.balls == 300 and campaign.coin_balance() == 16029 and not campaign.is_unlocked(GEELONG), "A 50-over loss pays nothing and leaves Geelong locked")
	ck("New Zealand finished 383/9 in 50 overs" in m.story.card_body.text, "Dharamsala loss still shows what happened historically")
	ck(press("RETRY") and m.balls == 282 and m.runs == 346, "Dharamsala retry restores the 47.0 checkpoint")
	over([6, 6, 6, 0, 0, 0])
	over([6, 6, 0, 0, 0, 0])
	for r in [6, 6, 1]: deliver(r)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 389 and m.balls == 297 and campaign.coin_balance() == 16400 and campaign.is_unlocked(GEELONG), "Dharamsala alternate win pays 371 and opens Geelong")
	ck("Australia won by five runs" in m.story.card_body.text, "Dharamsala alternate win retains Australia's historical win")
	await shot("story-65-dhar-win-844")
	ck(press("MAP") and map._chapter == ODI and map._current == DHAR and m.TOTAL_BALLS != 300, "ODI result returns to the originating card and restores ordinary limits")

	start_level(T20, GEELONG)
	await shot("story-66-geelong-intro-844")
	ck(press("PLAY"), "Geelong starts through the T20 card")
	ck(m.TOTAL_BALLS == 120 and m.runs == 113 and m.wickets == 7 and m.balls == 102 and m.flow.chase_target == 149 and m.tod_name == "night" and m.story.active_participants() == {"striker":"Ruben","partner":"David","bowler":"Junaid"}, "The ODI to T20 switch restores the 120-ball cap and exact checkpoint")
	m.ui.show_match_card()
	ck("Ruben" in m.ui.card_batting.text and "David" in m.ui.card_batting.text and "16" not in m.ui.card_batting.text and "25" not in m.ui.card_batting.text and m.ui.card_note.text == "Active players only", "The Story scorecard does not pass off legal-delivery counts as official balls faced")
	m.ui.card_overlay.hide()
	deliver(1)
	for r in [6, 6, 4]: deliver(r)
	ck(m.ui.banner.text == "David · 50" and m.match_card.bat[m.match_card.striker].r == 51, "David passes 50 during play and the milestone is displayed")
	await shot("story-66-geelong-fifty-844")
	over([0, 0])
	ck(m.story.active_participants().bowler == "Zahoor" and m.balls == 108, "Zahoor starts the 19th")
	over([6, 6, 0, 0, 0, 0])
	ck(m.story.active_participants().bowler == "Muhammad" and m.balls == 114, "Muhammad starts the 20th")
	for r in [6, 1]: deliver(r)
	await settle()
	ck(m.story.result_saved and m.story.last_result.outcome == "win" and m.runs == 149 and m.balls == 116 and campaign.coin_balance() == 16776, "Geelong alternate win pays 376 and the route totals 16,776 coins")
	ck("Namibia finished 141/8 in 20 overs" in m.story.card_body.text and "won by seven runs" in m.story.card_body.text, "Geelong alternate win retains the real UAE victory")
	await shot("story-66-geelong-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == GEELONG and m.TOTAL_BALLS != 120, "Geelong returns to the same T20 card and restores ordinary limits")
	print("THREE-OVER 64-66: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
