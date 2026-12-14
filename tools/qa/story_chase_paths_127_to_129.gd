extends SceneTree
## ODI/T20 regulation paths for Levels 127-129. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const BAN := "ken-aus-2011-bangalore"
const TAR := "nz-wi-2024-tarouba"
const GRO := "eng-wi-2024-gros-islet"
const COL := "eng-nz-2026-colombo-premadasa"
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

func select_level(id: String, chapter := T20) -> void:
	map._tabs[chapter].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(chapter, {})
	ck(rows.has(id), "Chapter row exists: " + id)
	if rows.has(id): rows[id].pressed.emit()

func start_level(id: String, chapter := T20) -> void:
	select_level(id, chapter)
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
	ck(campaign.route_length() >= 129 and campaign.level_number(BAN) == 127 and campaign.level_number(TAR) == 128 and campaign.level_number(GRO) == 129, "Stable route numbers 127-129")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 54 and odi_total >= 24 and (campaign.route_length() != 129 or (t20_total == 54 and odi_total == 24)), "Level 129 totals: TOUR 51, T20 54, ODI 24")
	for item in [[BAN,ODI],[TAR,T20],[GRO,T20]]:
		select_level(item[0], item[1])
		ck(map._current == item[0] and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + item[0])
	for n in range(1,127):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 46854 and campaign.is_unlocked(BAN) and not campaign.is_unlocked(TAR) and not campaign.is_unlocked(GRO), "Level 126 opens only Bangalore")
	select_level(COL)
	ck(map._current == COL and not map._action.disabled and campaign.is_cleared(COL) and not map._reward.visible, "Verified Colombo gate remains cleared")

	start_level(BAN, ODI)
	ck(map._city.tooltip_text == "Bangalore, India" and map._venue.text == "M Chinnaswamy Stadium" and map._matchup.text == "Kenya vs Australia" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +645 coins", "Bangalore ODI map, night, and reward")
	ck(press("PLAY"), "Bangalore launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 300 and m.runs == 240 and m.wickets == 4 and m.balls == 276 and m.flow.chase_target == 325 and m.story.active_participants() == {"striker":"Thomas","partner":"Collins","bowler":"Mitchell"}, "Bangalore exact 85-off-24 ODI checkpoint")
	ck("Thomas" in m.match_card.names and "Collins" in m.match_card.names and "Rakep" in m.match_card.names, "Bangalore display names stay first-name only")
	for r in [1,0,1,0,1,2]: deliver(r)
	m.next_ball()
	ck(m.runs == 245 and m.balls == 282 and m.story.active_participants() == {"striker":"Thomas","partner":"Collins","bowler":"Shaun"}, "Mitchell's 47th closes at 245/4")
	for r in [1,1]: deliver(r)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 5 and m.match_card.bat[5].out and m.story.active_participants().striker == "Rakep", "Thomas bowled at 47.3 in the source path; Rakep enters")
	for r in [0,4,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 251 and m.balls == 288 and m.story.active_participants() == {"striker":"Collins","partner":"Rakep","bowler":"Mitchell"}, "Shaun's 48th closes with Collins facing Mitchell")
	for r in [0,4,1,1,0,4]: deliver(r)
	m.next_ball()
	ck(m.runs == 261 and m.balls == 294 and m.match_card.bat[2].r == 96 and m.story.active_participants() == {"striker":"Rakep","partner":"Collins","bowler":"Shaun"}, "Collins reaches 96 before the 50th")
	for r in [0,0,1]: deliver(r)
	ck(m.runs == 262 and m.story.active_participants() == {"striker":"Collins","partner":"Rakep","bowler":"Shaun"}, "Rakep's single puts Collins on strike at 49.4")
	var collins_before: int = m.match_card.bat[2].r
	# Simulated settlement only: one completed run, Rakep out at the non-striker's end.
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.running_extra = ""
	m.contacted = true
	m.match_card.delivery_striker = m.match_card.striker
	m.pickup = {"completed":1,"end":-1.0}
	m.finish_field_return(true,"run out (wicket broken)")
	m.swap_strike()
	ck(m.runs == 263 and m.balls == 298 and m.wickets == 6 and m.match_card.bat[6].out and not m.match_card.bat[2].out and m.match_card.bat[2].r == collins_before + 1 and m.match_card.figures[3].w == 0 and m.story.active_participants() == {"striker":"Collins","partner":"Jimmy","bowler":"Shaun"}, "Simulated 49.4 settlement credits Collins, removes Rakep, and leaves Collins facing next")
	deliver(0)
	deliver(1)
	ck(m.runs == 264 and m.balls == 300 and m.match_card.bat[2].r == 98 and not m.match_card.bat[2].out, "Collins finishes 98 not out in the actual 264/6")
	await finish(BAN,"loss",264,6,300,46854,"Kenya finished 264/6 in 50 overs. Australia won by 60 runs, and Collins finished 98 not out.")
	clear_stale_banner()
	await shot("story-127-bangalore-honest-loss-844")
	ck(not campaign.is_unlocked(TAR) and press("RETRY"), "Bangalore historical loss is unpaid; retry restarts the chase")
	for r in [6,6,6,6,6,6,6,6,6,6,6,6,6,6]: deliver(r)
	deliver(1)
	await finish(BAN,"win",325,4,291,47499,"Kenya finished 264/6 in 50 overs. Australia won by 60 runs, and Collins finished 98 not out.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Bangalore rewrite is explicit and retains Australia's real 60-run win")
	ck(campaign.is_unlocked(TAR) and not campaign.is_unlocked(GRO) and press("MAP") and map._chapter == ODI and map._current == BAN and not map._reward.visible, "Bangalore alternate pays 645 and opens only Tarouba")

	start_level(TAR)
	ck(map._city.tooltip_text == "Tarouba, Trinidad and Tobago" and map._venue.text == "Brian Lara Stadium" and map._matchup.text == "New Zealand vs West Indies" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +650 coins", "Tarouba night map and reward")
	ck(press("PLAY"), "Tarouba launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 100 and m.wickets == 6 and m.balls == 102 and m.flow.chase_target == 150 and m.story.active_participants() == {"striker":"Glenn","partner":"Mitchell","bowler":"Alzarri"}, "Tarouba exact 50-off-18 checkpoint")
	ck("Glenn" in m.match_card.names and "Mitchell" in m.match_card.names and "Tim" in m.match_card.names and "Trent" in m.match_card.names, "Tarouba display names stay first-name only")
	deliver(0)
	deliver(4)
	deliver(4)
	ck(m.runs == 108 and m.match_card.bat[5].four == 2, "Glenn's back-to-back fours land in the 18th")
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[5].out and m.story.active_participants().striker == "Tim", "Glenn caught at 17.4 in the source path; Tim enters")
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[8].out and m.story.active_participants().striker == "Trent", "Tim caught and bowled next ball; Trent enters")
	deliver(0)
	m.next_ball()
	ck(m.runs == 108 and m.balls == 108 and m.story.active_participants() == {"striker":"Mitchell","partner":"Trent","bowler":"Andre"}, "Alzarri's double-wicket over closes at 108/8")
	var mitchell_before: Dictionary = m.match_card.bat[7].duplicate()
	deliver(1,"LB")
	ck(m.runs == 109 and m.balls == 109 and m.match_card.bat[7].r == mitchell_before.r and m.match_card.extras.LB == 1 and m.story.active_participants().striker == "Trent", "The opening leg bye of the 19th is team-only")
	for r in [1,0,1,6]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.wickets == 9 and m.match_card.bat[9].out and m.story.active_participants().striker == "Lockie", "Trent's six is followed by his catch; Lockie enters")
	m.next_ball()
	ck(m.runs == 117 and m.balls == 114 and m.story.active_participants() == {"striker":"Mitchell","partner":"Lockie","bowler":"Romario"}, "Mitchell faces the 20th")
	for r in [6,6,0]: deliver(r)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 135 and m.match_card.bat[7].r == 20 and m.match_card.bat[7].six == 3, "Mitchell's third six lands in the 20th")
	await shot("story-128-tarouba-mitchell-third-six-844")
	deliver(0)
	deliver(1)
	ck(m.runs == 136 and m.balls == 120 and m.match_card.bat[7].r == 21 and not m.match_card.bat[7].out, "Mitchell finishes 21 not out in the actual 136/9")
	await finish(TAR,"loss",136,9,120,47499,"New Zealand finished 136/9 in 20 overs. West Indies won by 13 runs despite Mitchell hitting three sixes in the last over.")
	clear_stale_banner()
	await shot("story-128-tarouba-honest-loss-844")
	ck(not campaign.is_unlocked(GRO) and press("RETRY"), "Tarouba historical loss is unpaid; retry restarts the chase")
	for r in [6,6,6,6,6,6,6,6]: deliver(r)
	deliver(2)
	await finish(TAR,"win",150,6,111,48149,"New Zealand finished 136/9 in 20 overs. West Indies won by 13 runs despite Mitchell hitting three sixes in the last over.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Tarouba rewrite is explicit and retains the real 13-run margin")
	ck(campaign.is_unlocked(GRO) and press("MAP") and map._chapter == T20 and map._current == TAR and not map._reward.visible, "Tarouba alternate 150 pays 650 and opens Gros Islet")

	start_level(GRO)
	ck(map._city.tooltip_text == "Gros Islet, Saint Lucia" and map._venue.text == "Daren Sammy National Cricket Stadium" and map._matchup.text == "England vs West Indies" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +655 coins", "Gros Islet night map and reward")
	ck(press("PLAY"), "Gros Islet launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 141 and m.wickets == 2 and m.balls == 90 and m.flow.chase_target == 181 and m.story.active_participants() == {"striker":"Phil","partner":"Jonny","bowler":"Romario"}, "Gros Islet exact 40-off-30 checkpoint")
	ck("Phil" in m.match_card.names and "Jonny" in m.match_card.names and m.story.level.remaining_bowlers.size() == 3, "Gros Islet display names and recorded bowlers stay exact")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 108 and m.story.level.remaining_bowlers.size() == 3 and m.story.bowler_index(114) == 2 and m.story.active_participants().bowler == "Alzarri", "After Gudakesh, later forced overs clamp to Alzarri with no fabricated row")
	for k in range(2): over([0,0,0,0,0,0])
	ck(m.match_card.figures[2].b == 18, "The Gros Islet forced path charges only the recorded Alzarri row after over 18")
	await finish(GRO,"loss",141,2,120,48149,"England reached 181/2 in 17.3 overs and won by eight wickets. Phil hit 30 in the 16th over and finished on 87 not out. Jonny hit the winning single and finished on 48 not out.")
	clear_stale_banner()
	await shot("story-129-gros-islet-forced-loss-844")
	ck(press("RETRY"), "Gros Islet forced-over loss is unpaid; retry restarts the chase")
	for r in [4,6,4,6,6]: deliver(r)
	clear_stale_banner()
	deliver(4)
	ck(m.runs == 171 and m.balls == 96 and m.match_card.bat[0].r == 79 and m.match_card.figures[0].r == 30, "Phil's last four completes the 30-run 16th over")
	await shot("story-129-gros-islet-phil-thirty-844")
	m.next_ball()
	for r in [1,4,1,0,0,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 177 and m.balls == 102 and m.match_card.bat[0].r == 84 and m.match_card.bat[3].r == 47 and m.story.active_participants() == {"striker":"Phil","partner":"Jonny","bowler":"Alzarri"}, "Gudakesh's 17th leaves Alzarri as the last recorded bowler")
	for r in [2,1]: deliver(r)
	clear_stale_banner()
	deliver(1)
	ck(m.runs == 181 and m.balls == 105 and m.match_card.bat[0].r == 87 and not m.match_card.bat[0].out and m.match_card.bat[3].r == 48 and not m.match_card.bat[3].out, "Jonny's winning single leaves Phil 87 not out and Jonny 48 not out")
	await finish(GRO,"win",181,2,105,48804,"England reached 181/2 in 17.3 overs and won by eight wickets. Phil hit 30 in the 16th over and finished on 87 not out. Jonny hit the winning single and finished on 48 not out.")
	clear_stale_banner()
	await shot("story-129-gros-islet-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == GRO and ("T20 54/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Gros Islet pays 655 and returns to Map; T20 54 cleared")
	print("CHASE PATHS 127-129: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
