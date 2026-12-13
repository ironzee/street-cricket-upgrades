extends SceneTree
## Full ODI chapter integration. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const HONOLULU := "exhibition-hi-honolulu"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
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

func deliver(runs: int) -> void:
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.contacted = false
	m.match_card.delivery_striker = m.match_card.striker
	m.end_ball(runs, false, "runs" if runs else "dot")

func settle() -> void:
	for i in range(160):
		if m.story.settled: return
		await process_frame

func finish(target: int, runs: int) -> void:
	m.runs = target - 1
	m.balls = 299
	deliver(runs)
	await settle()

func build_lords_finish() -> void:
	for runs in [4, 4, 2, 2, 2]: deliver(runs)

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	var campaign = map._campaign
	var levels: Array = campaign.chapter_levels(ODI).slice(0, 4)
	ck(map._tabs.keys() == [TOUR, T20, ODI] and not levels.is_empty(), "ODI is a separate populated chapter beside U.S. Tour and T20")
	if levels.is_empty():
		quit(failures)
		return
	var odi_tab: Button = map._tabs[ODI]
	var t20_tab: Button = map._tabs[T20]
	ck(not Rect2(odi_tab.position, odi_tab.size).intersects(Rect2(t20_tab.position, t20_tab.size)) and not Rect2(odi_tab.position, odi_tab.size).intersects(Rect2(map._region_toggle.position, map._region_toggle.size)), "The ODI chapter tap area does not overlap T20 or Northeast")
	odi_tab.pressed.emit()
	var panel: Control = map._cup_panels[ODI]
	var rows: Dictionary = map._cup_rows[ODI]
	ck(panel.visible and not map._stage_panel.visible and not map._atlas.visible and "not one bracket" in panel.get_child(1).text, "Only the ODI list is visible and it does not imply a single bracket")
	for i in levels.size():
		var id: String = levels[i].id
		rows[id].pressed.emit()
		ck(campaign.level_number(id) == 55 + i and map._current == id and map._action.disabled and "VERIFIED ODI" in map._kicker.text, "Numbered locked preview: " + id)
	await shot("story-odi-locked-844")
	t20_tab.pressed.emit()
	ck(map._stage_panel.visible and not panel.visible and campaign.level_number("nep-sa-2024-kingstown") == 8, "Original T20 chapter and level numbering remain intact")
	for i in range(1,54):
		var next: Dictionary = campaign.next_level()
		ck(next.campaign_level == i and campaign.record_result({"scenario_id":next.id,"outcome":"win"}), "Existing Level %d still clears" % i)
	ck(not campaign.is_unlocked(levels[0].id), "ODI does not bypass Honolulu")
	ck(campaign.record_result({"scenario_id":HONOLULU,"outcome":"win"}) and Campaign.open_default().is_unlocked(levels[0].id), "Honolulu opens Level 55 across reload")
	m.ui.open_story_map({"scenario_id":HONOLULU,"outcome":"win"}, true)
	odi_tab.pressed.emit()
	var total := 12551
	var rewards := [323, 328, 338, 343]
	for i in levels.size():
		var entry: Dictionary = levels[i]
		var id: String = entry.id
		rows[id].pressed.emit()
		ck(map._current == id and not map._action.disabled, "Ordered unlocked challenge: " + id)
		await shot("story-odi-level-%d-844" % int(entry.campaign_level))
		map._action.pressed.emit()
		var fixture: Dictionary = m.story.level
		if fixture.is_empty():
			ck(false, "ODI fixture not loaded: " + id)
			break
		ck("World Cup" in m.story.card_sub.text and "Win in regulation" in m.story.card_body.text, "Intro names the event and describes the regulation challenge: " + id)
		await shot("story-odi-intro-%d-844" % int(entry.campaign_level))
		ck(press("PLAY"), "Play connected: " + id)
		var st: Dictionary = fixture.start
		var target := int(st.target)
		var start_ball := int(st.overs_completed) * 6
		var participants: Dictionary = m.story.active_participants()
		ck(m.TOTAL_BALLS == 300 and m.balls == start_ball and m.runs == int(st.score) and m.wickets == int(st.wickets) and target == m.flow.chase_target and m.tod_name == entry.presentation.time_of_day, "Exact checkpoint, 50-over cap and lighting: " + id)
		ck(participants.striker == fixture.batting_card.xi[int(fixture.batting_card.striker_index)] and participants.partner == fixture.batting_card.xi[int(fixture.batting_card.partner_index)] and participants.bowler == fixture.remaining_bowlers[0].name, "Exact first ball participants: " + id)
		for j in fixture.remaining_bowlers.size():
			ck(m.story.bowler_index(start_ball + 6 * j) == j and m.story.bowler_index(start_ball + 6 * j + 5) == j, "Bowler assigned to the recorded regulation over: %s/%d" % [id, fixture.remaining_bowlers[j].over])
		if id == "ind-nz-2019-manchester":
			for j in range(6): deliver(0)
			m.next_ball()
			ck(m.balls == 294 and m.story.active_participants() == {"striker":"Bhuvneshwar", "partner":"MS", "bowler":"James"} and m.match_card.figures[0].b == 6 and m.match_card.figures[1].b == 0 and m.ui.oc_pill.text.begins_with("OVER 49:"), "Manchester completes Lockie's 49th and rotates strike and bowler to James for the 50th")
			await shot("story-odi-manchester-over-50-844")
		if fixture.historical.outcome == "tied":
			build_lords_finish()
			ck(m.runs == target - 1 and m.balls == 299 and not m.flow.innings_done(), "Lord's stays live with one legal ball and one run to win")
			deliver(0)
			await settle()
			var tied := Campaign.open_default()
			ck(m.story.result_saved and tied.last_outcome(id) == "tie" and not tied.is_cleared(id) and tied.coin_balance() == total and not m.flow.super_over and m.story.card_title.text == "MATCH TIED" and fixture.historical.detail in m.story.card_body.text, "Player tie saves without award or generic Super Over; official history stays separate")
			await shot("story-odi-historical-tie-844")
			ck(press("RETRY") and m.balls == start_ball, "Retry restores the authentic ODI checkpoint")
		if fixture.historical.outcome == "tied":
			build_lords_finish()
			deliver(1)
			await settle()
		else:
			await finish(target, 1)
		var won := Campaign.open_default()
		ck(campaign.first_clear_coins(id) == rewards[i], "Expected progressive award: " + id)
		total += rewards[i]
		ck(m.story.result_saved and m.runs == target and m.balls == 300 and won.last_outcome(id) == "win" and won.coin_balance() == total and fixture.historical.detail in m.story.card_body.text, "Regulation win, exact coins on reload, and unchanged real finish: " + id)
		await shot("story-odi-result-%d-844" % int(entry.campaign_level))
		ck(press("MAP") and map._chapter == ODI and map._current == id and panel.visible and not map._stage_panel.visible and m.TOTAL_BALLS != 300, "Result returns to the same ODI card and restores ordinary innings limits: " + id)
	ck(total == 13883, "All 58 first clears total 13883 coins")
	print("ODI WORLD CUP: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
