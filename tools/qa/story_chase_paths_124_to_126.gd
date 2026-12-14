extends SceneTree
## T20 regulation paths for Levels 124-126. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const CHI := "nz-ned-2014-chittagong"
const AHM := "ned-ind-2026-ahmedabad"
const COL := "eng-nz-2026-colombo-premadasa"
const LAU := "pak-ire-2024-lauderhill"
const COL_122 := "zim-sl-2026-colombo-premadasa"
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

func deliver(runs: int, extra := "", wicket := false, dismissal := "wicket") -> void:
	m.cur_wide = extra == "W"
	m.running_extra = extra
	m.cur_noball = extra == "NB"
	m.trial_live = false
	m.contacted = runs in [4,6] and extra.is_empty()
	m.runs_started = runs in [1, 2, 3]
	m.match_card.delivery_striker = m.match_card.striker
	var note := dismissal if wicket else ("SIX" if m.contacted and runs == 6 else ("FOUR" if m.contacted and runs == 4 else ("runs" if runs else "dot")))
	m.end_ball(runs, wicket, note)
	m.running_extra = ""

func settle() -> void:
	for i in range(180):
		if m.story.settled: return
		if m.state == m.RESULT and m.story.settle_t > 0.0:
			m.story.settle_t = 1.61
		await process_frame

func select_level(id: String) -> void:
	map._tabs[T20].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(T20, {})
	ck(rows.has(id), "Chapter row exists: " + id)
	if rows.has(id): rows[id].pressed.emit()

func start_level(id: String) -> void:
	select_level(id)
	ck(map._current == id and not map._action.disabled, "Unlocked tournament challenge: " + id)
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

func clear_stale_banner() -> void:
	if m.ui.banner_tw and m.ui.banner_tw.is_valid(): m.ui.banner_tw.kill()
	m.ui.banner.hide()
	if m.timing_tw and m.timing_tw.is_valid(): m.timing_tw.kill()
	m.hud_timing.modulate.a = 0.0
	if m.ui.oc_pill:
		m.ui.oc_t = 0.0
		m.ui.oc_pill.hide()
	if m.meta.toast:
		m.meta.toast_q.clear()
		m.meta.toast_busy = false
		m.meta.toast.hide()
		m.meta.toast.position.y = -60.0

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 126 and campaign.level_number(CHI) == 124 and campaign.level_number(AHM) == 125 and campaign.level_number(COL) == 126, "Stable route numbers 124-126")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 52 and odi_total >= 23 and (campaign.route_length() != 126 or (t20_total == 52 and odi_total == 23)), "Level 126 totals: TOUR 51, T20 52, ODI 23")
	for id in [CHI,AHM,COL]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,124):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 44949 and campaign.is_unlocked(CHI) and not campaign.is_unlocked(AHM) and not campaign.is_unlocked(COL), "Level 123 opens only Chittagong")
	select_level(LAU)
	ck(map._current == LAU and not map._action.disabled and campaign.is_cleared(LAU) and not map._reward.visible, "Verified Lauderhill gate remains cleared")
	select_level(COL_122)
	ck(map._venue.text == "R Premadasa Stadium" and map._matchup.text == "Zimbabwe vs Sri Lanka" and map._lighting.text == "Rooftop lighting: Dusk", "Level 122 keeps the same Colombo ground as a separate dusk match")

	start_level(CHI)
	ck(map._city.tooltip_text == "Chittagong, Bangladesh" and map._venue.text == "Zahur Ahmed Chowdhury Stadium" and map._matchup.text == "New Zealand vs Netherlands" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +630 coins", "Chittagong map, dusk, and reward")
	ck(press("PLAY"), "Chittagong launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 123 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 152 and m.story.active_participants() == {"striker":"Corey","partner":"Brendon","bowler":"Timm"}, "Chittagong exact 29-off-24 checkpoint and dusk scene")
	ck("Corey" in m.match_card.names and "Brendon" in m.match_card.names and "James" in m.match_card.names, "Chittagong display names stay first-name only")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.level.remaining_bowlers.size() == 3 and m.story.bowler_index(114) == 2 and m.story.active_participants().bowler == "Mudassar", "Forced 20th uses Mudassar as the engine fallback")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[2].b == 12, "The Chittagong fallback path charges twelve balls to Mudassar")
	await finish(CHI,"loss",123,3,120,44949,"New Zealand reached 152/4 in 19 overs and won by six wickets. Brendon made 65.")
	clear_stale_banner()
	await shot("story-124-chittagong-forced-loss-844")
	ck(not campaign.is_unlocked(AHM) and press("RETRY"), "Chittagong forced-over loss is unpaid; retry restarts the chase")
	deliver(1)
	deliver(6)
	ck(m.runs == 130 and m.match_card.bat[2].r == 61 and m.match_card.bat[2].six == 1, "Brendon's six starts the 16th-over burst")
	deliver(0)
	deliver(4)
	ck(m.match_card.bat[2].r == 65, "Brendon reaches 65 before the catch")
	deliver(0,"",true,"caught")
	ck(m.wickets == 4 and m.match_card.bat[2].out and m.story.active_participants().striker == "James", "Brendon caught at 16.5 in the source path; James enters")
	m.swap_strike()
	ck(m.story.active_participants() == {"striker":"Corey","partner":"James","bowler":"Timm"}, "Crossed ends mean Corey, not James, faces 16.6")
	clear_stale_banner()
	await shot("story-124-chittagong-crossed-ends-844")
	deliver(1)
	m.next_ball()
	ck(m.runs == 135 and m.balls == 102 and m.story.active_participants() == {"striker":"Corey","partner":"James","bowler":"Ahsan"}, "Corey's single closes the 17th")
	for r in [6,1,1,1,1,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 145 and m.balls == 108 and m.story.active_participants() == {"striker":"James","partner":"Corey","bowler":"Mudassar"}, "Ahsan's 18th ends with James facing Mudassar")
	for r in [1,1,0,2,0]: deliver(r)
	deliver(0,"W")
	ck(m.runs == 150 and m.balls == 113 and m.match_card.extras.W == 1 and m.story.active_participants().striker == "James", "The wide comes immediately before James's final two")
	clear_stale_banner()
	deliver(2)
	ck(m.runs == 152 and m.balls == 114 and m.match_card.bat[5].r == 7 and m.wickets == 4, "James's final two wins at 152/4")
	await shot("story-124-chittagong-win-844")
	await finish(CHI,"win",152,4,114,45579,"New Zealand reached 152/4 in 19 overs and won by six wickets. Brendon made 65.")
	ck(campaign.is_unlocked(AHM) and not campaign.is_unlocked(COL) and press("MAP") and map._chapter == T20 and map._current == CHI and not map._reward.visible, "Chittagong pays 630 and opens only Ahmedabad")

	start_level(AHM)
	ck(map._city.tooltip_text == "Ahmedabad, India" and map._venue.text == "Narendra Modi Stadium" and map._matchup.text == "Netherlands vs India" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +635 coins", "Ahmedabad night map and reward")
	ck(press("PLAY"), "Ahmedabad launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 136 and m.wickets == 6 and m.balls == 102 and m.flow.chase_target == 194 and m.story.active_participants() == {"striker":"Zach","partner":"Noah","bowler":"Arshdeep"}, "Ahmedabad exact 58-off-18 checkpoint")
	ck("Zach" in m.match_card.names and "Noah" in m.match_card.names and "Logan" in m.match_card.names, "Ahmedabad display names stay first-name only")
	deliver(1)
	deliver(4)
	var noah_before: Dictionary = m.match_card.bat[7].duplicate()
	deliver(1,"LB")
	ck(m.runs == 142 and m.balls == 105 and m.match_card.bat[7].r == noah_before.r and m.match_card.bat[7].b == noah_before.b + 1 and m.match_card.extras.LB == 1 and m.story.active_participants().striker == "Zach", "The 18th-over leg bye is team-only and rotates strike")
	for r in [1,1,4]: deliver(r)
	m.next_ball()
	ck(m.runs == 148 and m.balls == 108 and m.story.active_participants() == {"striker":"Noah","partner":"Zach","bowler":"Hardik"}, "Arshdeep's 18th closes at 148/6")
	deliver(1)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 155 and m.match_card.bat[6].r == 19 and m.match_card.bat[6].six == 1, "Zach's six lands in the 19th")
	await shot("story-125-ahmedabad-zach-six-844")
	deliver(1)
	deliver(2)
	deliver(4)
	deliver(4)
	m.next_ball()
	ck(m.runs == 166 and m.balls == 114 and m.match_card.bat[7].four == 3 and m.story.active_participants() == {"striker":"Zach","partner":"Noah","bowler":"Shivam"}, "Noah's consecutive fours close the 19th")
	for r in [2,2,2]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[6].out and m.story.active_participants().striker == "Logan", "Zach caught at 19.4 in the source path; Logan enters")
	deliver(0)
	deliver(4)
	ck(m.runs == 176 and m.balls == 120 and m.match_card.bat[8].four == 1, "Logan's last-ball four completes the actual 176/7")
	await finish(AHM,"loss",176,7,120,45579,"The Netherlands finished 176/7 in 20 overs. India won by 17 runs.")
	clear_stale_banner()
	await shot("story-125-ahmedabad-honest-loss-844")
	ck(not campaign.is_unlocked(COL) and press("RETRY"), "Ahmedabad historical loss is unpaid; retry restarts the chase")
	for r in [6,6,6,6,6,6]: deliver(r)
	m.next_ball()
	for r in [6,6,6,4]: deliver(r)
	await finish(AHM,"win",194,6,112,46214,"The Netherlands finished 176/7 in 20 overs. India won by 17 runs.")
	ck(campaign.is_unlocked(COL) and press("MAP") and map._chapter == T20 and map._current == AHM and not map._reward.visible, "Ahmedabad alternate 194 pays 635, retains the real margin, and opens Colombo")

	start_level(COL)
	ck(map._city.tooltip_text == "Colombo, Sri Lanka" and map._venue.text == "R Premadasa Stadium" and map._matchup.text == "England vs New Zealand" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +640 coins", "Colombo night map and reward")
	ck(press("PLAY"), "Colombo launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 114 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 160 and m.story.active_participants() == {"striker":"Will","partner":"Tom","bowler":"Rachin"}, "Colombo exact 46-off-24 checkpoint and night scene")
	ck("Will" in m.match_card.names and "Tom" in m.match_card.names and "Rehan" in m.match_card.names, "Colombo display names stay first-name only")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.bowler_index(114) == 3 and m.story.active_participants().bowler == "Matt", "Colombo reaches the recorded 20th-over bowler")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[3].b == 6, "The Colombo forced path charges Matt for the 20th")
	await finish(COL,"loss",114,5,120,46214,"England reached 161/6 in 19.3 overs and won by four wickets. Will hit the winning four and finished on 32 not out, with Rehan on 19 not out.")
	clear_stale_banner()
	await shot("story-126-colombo-forced-loss-844")
	ck(press("RETRY"), "Colombo forced-over loss is unpaid; retry restarts the chase")
	for r in [1,1,0,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[4].out and m.story.active_participants().striker == "Rehan", "Tom caught at 16.5 in the source path; Rehan enters")
	deliver(0)
	m.next_ball()
	ck(m.runs == 117 and m.balls == 102 and m.story.active_participants() == {"striker":"Will","partner":"Rehan","bowler":"Glenn"}, "Rachin's 17th closes with Will facing Glenn")
	var will_before: Dictionary = m.match_card.bat[6].duplicate()
	deliver(1,"LB")
	ck(m.runs == 118 and m.balls == 103 and m.match_card.bat[6].r == will_before.r and m.match_card.extras.LB == 1 and m.story.active_participants().striker == "Rehan", "Glenn's 18th starts with a team-only leg bye")
	for r in [6,1,6,4,4]: deliver(r)
	m.next_ball()
	ck(m.runs == 139 and m.balls == 108 and m.match_card.figures[1].r == 21 and m.match_card.bat[6].six == 1 and m.match_card.bat[7].six == 1 and m.story.active_participants() == {"striker":"Rehan","partner":"Will","bowler":"Mitchell"}, "Glenn's 18th goes for 22 team runs, with sixes from both batters")
	for r in [4,1,2,2,1,6]: deliver(r)
	m.next_ball()
	ck(m.runs == 155 and m.balls == 114 and m.match_card.bat[7].r == 18 and m.match_card.bat[7].six == 2 and m.story.active_participants() == {"striker":"Will","partner":"Rehan","bowler":"Matt"}, "Rehan's six ends the 19th")
	deliver(1)
	deliver(1)
	clear_stale_banner()
	deliver(4)
	ck(m.runs == 161 and m.balls == 117 and m.match_card.bat[6].r == 32 and not m.match_card.bat[6].out and m.match_card.bat[7].r == 19, "Will's four at 19.3 wins it; Will 32 not out and Rehan 19 not out")
	await shot("story-126-colombo-winning-four-844")
	await finish(COL,"win",161,6,117,46854,"England reached 161/6 in 19.3 overs and won by four wickets. Will hit the winning four and finished on 32 not out, with Rehan on 19 not out.")
	ck(press("MAP") and map._chapter == T20 and map._current == COL and ("T20 52/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Colombo pays 640 and returns to Map; T20 52 cleared")
	print("CHASE PATHS 124-126: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
