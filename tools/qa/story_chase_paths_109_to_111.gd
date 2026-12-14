extends SceneTree
## T20 and ODI regulation paths for Levels 109-111. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const CHI := "hk-ban-2014-chittagong"
const BIR := "ind-eng-2019-birmingham"
const PRO := "wi-png-2024-providence"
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
	var chapter := ODI if id == BIR else T20
	map._tabs[chapter].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(chapter, {})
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

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 111 and campaign.level_number(CHI) == 109 and campaign.level_number(BIR) == 110 and campaign.level_number(PRO) == 111, "Levels 109–111 stay in numbered order")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 38 and odi_total >= 22 and (campaign.route_length() != 111 or (t20_total == 38 and odi_total == 22)), "Level 111 totals: TOUR 51, T20 38, ODI 22")
	for id in [CHI,BIR,PRO]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,109):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 36099 and campaign.is_unlocked(CHI) and not campaign.is_unlocked(BIR) and not campaign.is_unlocked(PRO), "Level 108 opens only Chittagong")

	start_level(CHI)
	ck(map._city.tooltip_text == "Chittagong, Bangladesh" and map._venue.text == "Zahur Ahmed Chowdhury Stadium" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +555 coins", "Chittagong night map and reward")
	ck(press("PLAY"), "Chittagong launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 83 and m.wickets == 6 and m.balls == 96 and m.flow.chase_target == 109 and m.story.active_participants() == {"striker":"Munir","partner":"Tanwir","bowler":"Farhad"}, "Chittagong exact 26-off-24 checkpoint")
	over([4,6,0,4,1,0])
	ck(m.runs == 98 and m.balls == 102 and m.story.active_participants() == {"striker":"Munir","partner":"Tanwir","bowler":"Abdur"}, "Abdur starts the 18th at 98/6")
	deliver(1,"LB")
	for r in [0,0]: deliver(r)
	deliver(1,"LB")
	deliver(0,"",true,"lbw")
	ck(m.balls == 107 and m.match_card.bat[6].out and m.story.active_participants().striker == "Haseeb", "Munir LBW; Haseeb enters")
	over([0])
	ck(m.runs == 100 and m.balls == 108 and m.story.active_participants() == {"striker":"Tanwir","partner":"Haseeb","bowler":"Sabbir"}, "Sabbir starts the 19th at 100/7")
	deliver(0)
	deliver(0)
	deliver(0,"",true,"bowled")
	ck(m.balls == 111 and m.match_card.bat[7].out and m.story.active_participants().striker == "Nadeem", "Tanwir bowled; Nadeem enters")
	over([1,2,0])
	ck(m.runs == 103 and m.balls == 114 and m.story.active_participants() == {"striker":"Nadeem","partner":"Haseeb","bowler":"Abdur"}, "Abdur starts the 20th at 103/8")
	for r in [1,2,2]: deliver(r)
	ck(m.runs == 108 and m.balls == 117 and m.story.active_participants().striker == "Haseeb" and "NEED 1 OFF 3" in m.flow.target_lbl.text, "Haseeb faces at 108/8, one needed off three")
	clear_stale_banner()
	await shot("story-109-chittagong-one-off-three-844")
	deliver(6)
	ck(m.match_card.bat[8].six == 1, "Haseeb records the winning six, not a single")
	await finish(CHI,"win",114,8,118,36654,"Hong Kong won by two wickets, reaching 114/8 in 19.4 overs when Haseeb hit six")
	await shot("story-109-chittagong-win-844")
	ck(campaign.is_unlocked(BIR) and not campaign.is_unlocked(PRO) and press("MAP") and map._chapter == T20 and map._current == CHI and not map._reward.visible, "Chittagong pays 555 and opens only Birmingham")

	start_level(BIR)
	ck(map._city.tooltip_text == "Birmingham, England" and map._venue.text == "Edgbaston" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +560 coins", "Birmingham daylight map and reward")
	ck(press("PLAY"), "Birmingham launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 276 and m.wickets == 5 and m.balls == 276 and m.flow.chase_target == 338 and m.story.active_participants() == {"striker":"Mahendra","partner":"Kedar","bowler":"Jofra"}, "Birmingham exact 62-off-24 ODI checkpoint")
	over([1,1,1,0,1,1])
	ck(m.runs == 281 and m.balls == 282 and m.story.active_participants() == {"striker":"Mahendra","partner":"Kedar","bowler":"Mark"}, "Mark starts the 48th at 281/5")
	for r in [1,1,1,1]: deliver(r)
	deliver(0,"W")
	ck(m.runs == 286 and m.balls == 286 and m.match_card.extras.W == 1 and m.match_card.figures[1].b == 4 and m.match_card.figures[1].r == 5 and m.story.active_participants().striker == "Mahendra", "Mark's wide adds a run but no legal ball or strike change")
	over([0,1])
	ck(m.runs == 287 and m.balls == 288 and m.story.active_participants().bowler == "Jofra", "Jofra returns for the 49th at 287/5")
	over([0,4,1,1,1,0])
	ck(m.runs == 294 and m.balls == 294 and m.story.active_participants().bowler == "Chris", "Chris starts the 50th at 294/5")
	for r in [6,0,1,4,0,1]: deliver(r)
	ck(m.match_card.bat[5].r == 42 and not m.match_card.bat[5].out, "Mahendra finishes 42 not out")
	await finish(BIR,"loss",306,5,300,36654,"India finished 306/5 in 50 overs. England won by 31 runs")
	clear_stale_banner()
	await shot("story-110-birmingham-loss-844")
	ck(not campaign.is_unlocked(PRO) and press("RETRY"), "Birmingham loss does not pay or open Providence")
	over([6,6,6,6,6,6])
	for r in [6,6,6,6,2]: deliver(r)
	await finish(BIR,"win",338,5,287,37214,"India finished 306/5 in 50 overs. England won by 31 runs")
	await shot("story-110-birmingham-alternate-win-844")
	ck(campaign.is_unlocked(PRO) and press("MAP") and map._chapter == ODI and map._current == BIR and not map._reward.visible and m.TOTAL_BALLS != 300, "Birmingham pays 560 on alternate clear; Map restores ordinary rules")

	start_level(PRO)
	ck(map._city.tooltip_text == "Providence, Guyana" and map._venue.text == "Providence Stadium" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +565 coins", "Providence daylight map and reward")
	ck(press("PLAY"), "Providence launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 97 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 137 and m.story.active_participants() == {"striker":"Roston","partner":"Andre","bowler":"John"}, "Providence exact 40-off-24 T20 checkpoint")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.level.remaining_bowlers.size() == 3 and m.story.bowler_index(114) == 2 and m.story.active_participants().bowler == "Kabua", "Forced 20th clamps to Kabua, not a fourth historic row")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[0].b == 6 and m.match_card.figures[1].b == 6 and m.match_card.figures[2].b == 12, "Only the forced-over path charges twelve balls to Kabua")
	await finish(PRO,"loss",97,5,120,37214,"West Indies finished 137/5 in 19 overs")
	ck(press("RETRY"), "Forced-over loss is unpaid; retry restarts the real checkpoint")
	over([0,1,0,0,2,6])
	ck(m.runs == 106 and m.balls == 102 and m.story.active_participants() == {"striker":"Roston","partner":"Andre","bowler":"Assad"}, "Assad starts the 18th at 106/5")
	over([4,1,2,1,6,4])
	ck(m.runs == 124 and m.balls == 108 and m.story.active_participants() == {"striker":"Andre","partner":"Roston","bowler":"Kabua"}, "Kabua starts the historical 19th at 124/5")
	for r in [2,1,4,4,1]: deliver(r)
	ck(m.runs == 136 and m.balls == 113 and m.match_card.bat[3].r == 42 and not m.match_card.bat[3].out and m.story.active_participants().striker == "Andre", "Roston ends unbeaten on 42; Andre faces for the winning single")
	deliver(1)
	ck(m.match_card.figures[2].b == 6, "The historical path only scores six balls to Kabua")
	await finish(PRO,"win",137,5,114,37779,"West Indies finished 137/5 in 19 overs and won by five wickets. Roston finished on 42 not out")
	clear_stale_banner()
	await shot("story-111-providence-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == PRO and ("T20 38/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Providence pays 565 and returns to the map; T20 38 cleared")
	print("CHASE PATHS 109-111: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
