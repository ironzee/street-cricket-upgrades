extends SceneTree
## T20 regulation paths for Levels 115-117. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const CHI := "ned-sa-2014-chittagong"
const CHI_109 := "hk-ban-2014-chittagong"
const AHM := "sa-nz-2026-ahmedabad"
const MEL := "eng-pak-2022-melbourne-final"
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
	m.runs_started = runs in [1, 2, 3] # Exercise the normal completed-run branch without animating contact.
	m.match_card.delivery_striker = m.match_card.striker
	var note := dismissal if wicket else ("SIX" if m.contacted and runs == 6 else ("FOUR" if m.contacted and runs == 4 else ("runs" if runs else "dot")))
	m.end_ball(runs, wicket, note)
	m.running_extra = ""

func settle() -> void:
	for i in range(180):
		if m.story.settled: return
		if m.state == m.RESULT and m.story.settle_t > 0.0:
			m.story.settle_t = 1.61 # Skip waiting on the result card animation in automation.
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
	# The injected deliveries skip time that normally lets the previous banner fade.
	if m.ui.banner_tw and m.ui.banner_tw.is_valid(): m.ui.banner_tw.kill()
	m.ui.banner.hide()
	if m.timing_tw and m.timing_tw.is_valid(): m.timing_tw.kill()
	m.hud_timing.modulate.a = 0.0

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 117 and campaign.level_number(CHI) == 115 and campaign.level_number(AHM) == 116 and campaign.level_number(MEL) == 117, "Stable route numbers 115–117")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 43 and odi_total >= 23 and (campaign.route_length() != 117 or (t20_total == 43 and odi_total == 23)), "Level 117 totals: TOUR 51, T20 43, ODI 23")
	for id in [CHI,AHM,MEL]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,115):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 39504 and campaign.is_unlocked(CHI) and not campaign.is_unlocked(AHM) and not campaign.is_unlocked(MEL), "Level 114 opens only Chittagong")
	select_level(CHI_109)
	ck(map._venue.text == "Zahur Ahmed Chowdhury Stadium" and map._matchup.text == "Hong Kong vs Bangladesh" and map._lighting.text == "Rooftop lighting: Night", "Level 109 retains the same ground as a separate nighttime match")

	start_level(CHI)
	ck(map._city.tooltip_text == "Chittagong, Bangladesh" and map._venue.text == "Zahur Ahmed Chowdhury Stadium" and map._matchup.text == "Netherlands vs South Africa" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +585 coins", "New Chittagong matchup, dusk, and reward")
	ck(press("PLAY"), "Chittagong launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 128 and m.wickets == 8 and m.balls == 96 and m.flow.chase_target == 146 and m.story.active_participants() == {"striker":"Timm","partner":"Mudassar","bowler":"Dale"}, "Chittagong exact 18-off-24 checkpoint and dusk scene")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.level.remaining_bowlers.size() == 3 and m.story.bowler_index(114) == 2 and m.story.active_participants().bowler == "Beuran", "Forced 20th uses Beuran as an engine fallback")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[2].b == 12, "The fallback path charges twelve balls to Beuran")
	await finish(CHI,"loss",128,8,120,39504,"South Africa won by six runs")
	ck(not campaign.is_unlocked(AHM) and press("RETRY"), "Forced-over loss unpaid; retry resets Chittagong")
	over([1,0,0,3,0,0])
	ck(m.runs == 132 and m.balls == 102 and m.story.active_participants() == {"striker":"Mudassar","partner":"Timm","bowler":"Lonwabo"}, "Lonwabo starts the 18th at 132/8")
	for r in [0,1,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.balls == 106 and m.match_card.bat[6].out and m.story.active_participants().striker == "Ahsan", "Mudassar caught at 17.4; Ahsan enters")
	m.swap_strike() # 2014 crossed batters: enter Ahsan at the other end for 17.5.
	ck(m.story.active_participants() == {"striker":"Timm","partner":"Ahsan","bowler":"Lonwabo"}, "Crossed ends mean Timm, not the incoming Ahsan, faces next")
	clear_stale_banner()
	await shot("story-115-chittagong-crossed-ends-844")
	over([2,1])
	ck(m.runs == 137 and m.balls == 108 and m.story.active_participants() == {"striker":"Timm","partner":"Ahsan","bowler":"Beuran"}, "Beuran starts the 19th at 137/9")
	for r in [1,1,0]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.balls == 112 and m.match_card.bat[9].out and m.match_card.figures[2].w == 1, "Timm caught at 18.4; all out")
	await finish(CHI,"loss",139,10,112,39504,"South Africa won by six runs")
	clear_stale_banner()
	await shot("story-115-chittagong-loss-844")
	ck(not campaign.is_unlocked(AHM) and press("RETRY"), "Historic loss unpaid and does not open Ahmedabad")
	for r in [6,6,6]: deliver(r)
	await finish(CHI,"win",146,8,99,40089,"The Netherlands finished 139 all out in 18.4 overs. South Africa won by six runs")
	ck(campaign.is_unlocked(AHM) and not campaign.is_unlocked(MEL) and press("MAP") and map._chapter == T20 and map._current == CHI and not map._reward.visible, "Chittagong alternate pays 585 and opens only Ahmedabad")

	start_level(AHM)
	ck(map._city.tooltip_text == "Ahmedabad, India" and map._venue.text == "Narendra Modi Stadium" and map._matchup.text == "South Africa vs New Zealand" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +590 coins", "Ahmedabad debut map and reward")
	ck(press("PLAY"), "Ahmedabad launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 148 and m.wickets == 3 and m.balls == 90 and m.flow.chase_target == 176 and m.story.active_participants() == {"striker":"Aiden","partner":"David","bowler":"Jacob"}, "Ahmedabad exact 28-off-30 checkpoint")
	for r in [2,4,1,4]: deliver(r)
	deliver(0,"W")
	over([1,1])
	ck(m.runs == 162 and m.balls == 96 and m.story.active_participants() == {"striker":"Aiden","partner":"David","bowler":"Matt"}, "Matt starts the 17th at 162/3")
	var aiden_before: Dictionary = m.match_card.bat[0].duplicate()
	# Simulated scoring only: feed one completed run plus four overthrows into return settlement.
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.contacted = true
	m.running_extra = ""
	m.match_card.delivery_striker = m.match_card.striker
	m.runs_started = true
	m.live_run_count = 5
	m.run_elapsed = m.RUN_LEG_TIME * 5.1
	m.pickup = {"completed":5,"at_throw_completed":1,"end":-1.0,"extra_run":true}
	m.finish_field_return(false,"fielded overthrow")
	ck(m.runs == 167 and m.balls == 97 and m.last_return.overthrow_runs == 4 and m.match_card.bat[0].r == aiden_before.r + 5 and m.match_card.bat[0].four == aiden_before.four and m.match_card.bat[0].six == aiden_before.six and m.match_card.figures[1].r == 5 and m.story.active_participants().striker == "David", "Simulated 16.1 overthrow scores five to Aiden's bat, no batting boundary, swaps strike")
	await shot("story-116-ahmedabad-simulated-five-844")
	over([1,1,1,1,1])
	ck(m.runs == 172 and m.balls == 102 and m.match_card.bat[0].r == 86 and not m.match_card.bat[0].out and m.story.active_participants() == {"striker":"David","partner":"Aiden","bowler":"Lockie"}, "Aiden reaches 86 not out; David faces Lockie")
	deliver(6)
	ck(m.match_card.bat[4].six == 1, "David's six at 17.1 is a batting boundary")
	await finish(AHM,"win",178,3,103,40679,"Aiden finished 86 not out and David hit the winning six")
	clear_stale_banner()
	await shot("story-116-ahmedabad-win-844")
	ck(campaign.is_unlocked(MEL) and press("MAP") and map._chapter == T20 and map._current == AHM and not map._reward.visible, "Ahmedabad pays 590 and opens Melbourne")

	start_level(MEL)
	ck(map._city.tooltip_text == "Melbourne, Australia" and map._venue.text == "Melbourne Cricket Ground" and map._matchup.text == "England vs Pakistan" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +595 coins", "Melbourne final map and reward")
	ck(press("PLAY"), "Melbourne launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 110 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 138 and m.story.level.remaining_bowlers[0].over == 17 and m.story.active_participants() == {"striker":"Moeen","partner":"Ben","bowler":"Mohammad"}, "Melbourne exact checkpoint starts after the historical split 16th over")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.level.remaining_bowlers.size() == 3 and m.story.bowler_index(114) == 2 and m.story.active_participants().bowler == "Mohammad", "Forced 20th uses Mohammad only as the fallback")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[2].b == 12, "Only the forced path scores twelve balls to the final bowler row")
	await finish(MEL,"loss",110,4,120,40679,"England won the final by five wickets")
	ck(press("RETRY"), "Forced-over loss unpaid; retry restarts Melbourne")
	for r in [4,4,1]: deliver(r)
	ck(m.runs == 119 and m.balls == 99 and m.match_card.bat[5].four == 2 and m.story.active_participants().striker == "Ben", "Moeen hits 4, 4, 1 from the checkpoint")
	over([2,1,4])
	ck(m.runs == 126 and m.balls == 102 and m.story.active_participants().bowler == "Haris", "Haris starts the 18th at 126/4")
	over([1,1,2,0,0,1])
	ck(m.runs == 131 and m.balls == 108 and m.story.active_participants() == {"striker":"Ben","partner":"Moeen","bowler":"Mohammad"}, "Mohammad starts the historical 19th at 131/4")
	deliver(1)
	deliver(0,"",true,"bowled")
	ck(m.balls == 110 and m.match_card.bat[5].out and m.story.active_participants().striker == "Liam", "Moeen bowled at 18.2; Liam enters")
	for r in [1,4,0]: deliver(r)
	ck(m.runs == 137 and m.balls == 113 and m.story.active_participants().striker == "Ben", "Ben faces the title-winning single with one needed")
	deliver(1)
	ck(m.match_card.bat[3].r == 52 and not m.match_card.bat[3].out and m.match_card.figures[2].b == 6, "Ben 52 not out; no 20th over in the historical path")
	await finish(MEL,"win",138,5,114,41274,"England won the final by five wickets, reaching 138/5 in 19 overs. Ben finished on 52 not out and hit the winning single")
	clear_stale_banner()
	await shot("story-117-melbourne-title-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == MEL and ("T20 43/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Melbourne pays 595 and returns to Map; T20 43 cleared")
	print("CHASE PATHS 115-117: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
