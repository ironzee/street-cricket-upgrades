extends SceneTree
## Cross-format route for Levels 103-105. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const NAG := "wi-sa-2016-nagpur"
const BRI := "zim-pak-2015-brisbane"
const DUB := "aus-pak-2021-dubai-semi"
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
	ck(campaign.route_length() >= 105 and campaign.level_number(NAG) == 103 and campaign.level_number(BRI) == 104 and campaign.level_number(DUB) == 105, "Fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 33 and odi_total >= 21 and (campaign.route_length() != 105 or (t20_total == 33 and odi_total == 21)), "Level 105 chapter totals are 51, 33 and 21")
	for id in [NAG, BRI, DUB]:
		select_level(ODI if id == BRI else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,103):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 32874 and campaign.is_unlocked(NAG) and not campaign.is_unlocked(BRI) and not campaign.is_unlocked(DUB), "Level 102 progression opens only Nagpur")

	start_level(T20,NAG)
	ck(map._city.tooltip_text == "Nagpur, India" and map._venue.text == "Vidarbha Cricket Association Stadium" and map._matchup.text == "West Indies vs South Africa" and ("T20 31/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +525 coins", "Nagpur is the Level 103 T20 and shows its first-clear reward")
	ck(press("PLAY"), "Nagpur launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 100 and m.wickets == 6 and m.balls == 102 and m.flow.chase_target == 123 and m.story.active_participants() == {"striker":"Marlon","partner":"Carlos","bowler":"David"}, "Nagpur has the exact T20 checkpoint")
	over([1,1,1,0,0,0])
	ck(m.runs == 103 and m.balls == 108 and m.story.active_participants() == {"striker":"Marlon","partner":"Carlos","bowler":"Chris"}, "Morris takes the 19th at 103 with Marlon facing")
	deliver(4)
	deliver(1)
	deliver(1)
	deliver(4)
	ck(m.runs == 113 and m.balls == 112, "Marlon keeps the 19th moving")
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.story.active_participants().striker == "Denesh", "Marlon is caught in the 19th and Denesh enters")
	m.swap_strike() # The batters crossed before the catch in the 2016 match.
	deliver(1)
	m.next_ball()
	ck(m.runs == 114 and m.wickets == 7 and m.balls == 114 and m.story.active_participants() == {"striker":"Carlos","partner":"Denesh","bowler":"Kagiso"}, "Carlos faces Kagiso at the start of the 20th")
	deliver(0)
	deliver(6)
	ck(m.runs == 120 and m.balls == 116, "Carlos hits six off Kagiso in the 20th")
	deliver(0,"W")
	ck(m.runs == 121 and m.balls == 116, "The wide adds one without costing a ball")
	deliver(1)
	ck(m.runs == 122 and m.story.active_participants().striker == "Denesh", "Carlos turns the strike over")
	deliver(1)
	await finish(NAG,"win",123,7,118,33399,"West Indies finished 123/7 in 19.4 overs and won by three wickets")
	await shot("story-103-nagpur-win-844")
	ck(campaign.is_unlocked(BRI) and not campaign.is_unlocked(DUB) and press("MAP") and map._chapter == T20 and map._current == NAG and not map._reward.visible, "Nagpur pays 525 and opens only Brisbane")

	start_level(ODI,BRI)
	ck(map._city.tooltip_text == "Brisbane, Australia" and map._venue.text == "Brisbane Cricket Ground" and map._matchup.text == "Zimbabwe vs Pakistan" and ("ODI 20/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +530 coins", "Brisbane is the Level 104 ODI and shows its first-clear reward")
	ck(press("PLAY"), "Brisbane launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 202 and m.wickets == 8 and m.balls == 282 and m.flow.chase_target == 236 and m.story.active_participants() == {"striker":"Elton","partner":"Tinashe","bowler":"Wahab"}, "Brisbane has the exact ODI checkpoint")
	over([1,1,0,0,4,0])
	ck(m.runs == 208 and m.balls == 288 and m.story.active_participants() == {"striker":"Tinashe","partner":"Elton","bowler":"Mohammad"}, "Mohammad takes the 49th at 208 with Tinashe facing")
	over([0,0,0,1,2,1])
	ck(m.runs == 212 and m.balls == 294 and m.story.active_participants() == {"striker":"Elton","partner":"Tinashe","bowler":"Wahab"}, "Wahab takes the last over at 212 with Elton facing")
	deliver(0)
	deliver(3)
	ck(m.runs == 215 and m.story.active_participants().striker == "Tinashe", "Elton's three puts Tinashe on strike")
	# Supply the recorded striker run-out at the striker's end to field-return settlement.
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.contacted = false
	m.running_extra = ""
	m.match_card.delivery_striker = m.match_card.striker
	m.pickup = {"completed":0, "end":-1.0}
	m.finish_field_return(true, "run out (wicket broken)")
	ck(m.balls == 297 and m.wickets == 9 and m.match_card.bat[9].out and not m.match_card.bat[7].out and m.match_card.figures[2].w == 0, "Tinashe is run out at 49.3; Elton survives and Wahab is not credited")
	m.swap_strike() # The batters crossed during the attempted run in the 2015 match.
	deliver(0,"",true,"caught")
	ck(m.balls == 298 and m.wickets == 10 and m.match_card.bat[7].out and m.match_card.figures[2].w == 1, "Elton is caught at 49.4, all out")
	await finish(BRI,"loss",215,10,298,33399,"Zimbabwe finished 215 all out in 49.4 overs. Pakistan won by 20 runs.")
	await shot("story-104-brisbane-loss-844")
	ck(not campaign.is_unlocked(DUB) and press("RETRY"), "Brisbane loss does not pay or open Dubai")
	over([6,6,6,0,0,0])
	for r in [6,6,4]: deliver(r)
	await finish(BRI,"win",236,8,291,33929,"Pakistan won by 20 runs")
	ck(campaign.is_unlocked(DUB) and press("MAP") and map._chapter == ODI and map._current == BRI and not map._reward.visible and m.TOTAL_BALLS != 300, "Brisbane pays 530 and opens Dubai")

	start_level(T20,DUB)
	# The automated map-to-play transition skips the prior match banner fade.
	if m.ui.banner_tw and m.ui.banner_tw.is_valid(): m.ui.banner_tw.kill()
	m.ui.banner.hide()
	ck(map._city.tooltip_text == "Dubai, UAE" and map._venue.text == "Dubai International Cricket Stadium" and map._matchup.text == "Australia vs Pakistan" and ("T20 32/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +535 coins", "Dubai is the Level 105 semi-final and shows its first-clear reward")
	ck(press("PLAY"), "Dubai launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 140 and m.wickets == 5 and m.balls == 102 and m.flow.chase_target == 177 and m.story.active_participants() == {"striker":"Marcus","partner":"Matthew","bowler":"Hasan"}, "Dubai has the exact semi-final checkpoint")
	over([0,0,0,0,0,0])
	over([0,0,0,0,0,0])
	ck(m.runs == 140 and m.balls == 114 and m.story.level.remaining_bowlers.size() == 2 and m.story.bowler_index(114) == 1 and m.story.active_participants().bowler == "Shaheen", "The clamp reuses Shaheen when a 20th over is forced")
	await shot("story-105-dubai-20th-over-clamp-844")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[0].b == 6 and m.match_card.figures[1].b == 12, "The extra over is scored to Shaheen as well as named in the HUD")
	await finish(DUB,"loss",140,5,120,33929,"Australia finished 177/5 in 19 overs and won the semi-final by five wickets")
	ck(press("RETRY"), "Dubai loss does not pay; retry resets the checkpoint")
	over([1,2,6,1,1,4])
	ck(m.runs == 155 and m.balls == 108 and m.story.active_participants() == {"striker":"Marcus","partner":"Matthew","bowler":"Shaheen"}, "Shaheen takes the 19th at 155 with Marcus facing")
	deliver(0)
	deliver(1,"LB")
	ck(m.runs == 156 and m.story.active_participants().striker == "Matthew", "The leg-bye brings Matthew on strike")
	deliver(0,"W")
	ck(m.runs == 157 and m.balls == 110, "The wide adds one without costing a ball")
	deliver(2)
	deliver(6)
	deliver(6)
	ck(m.runs == 171 and m.balls == 113, "Matthew hits back-to-back sixes off Shaheen")
	# Remove the earlier wide banner; it lingers when deliveries are injected in one frame.
	if m.ui.banner_tw and m.ui.banner_tw.is_valid(): m.ui.banner_tw.kill()
	m.ui.banner.hide()
	await shot("story-105-dubai-six-needed-844")
	deliver(6)
	ck(m.match_card.bat[6].six == 4 and m.match_card.bat[6].r == 41, "Matthew finishes with three straight sixes off Shaheen and 41 not out")
	await finish(DUB,"win",177,5,114,34464,"Australia finished 177/5 in 19 overs and won the semi-final by five wickets")
	await shot("story-105-dubai-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == DUB and ("T20 33/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Dubai pays 535, closes the chapter at 33 and restores ordinary rules")
	ck(campaign.coin_balance() == 34464 and campaign.chapter_progress(TOUR).total == 51 and (campaign.route_length() != 105 or (t20_total == 33 and odi_total == 21)), "Final balance 34,464 with chapters 51, 33 and 21")
	print("FINAL OVERS 103-105: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
