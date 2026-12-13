extends SceneTree
## Cross-format route for Levels 94-96. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const MUM := "eng-ind-2026-mumbai-semi"
const GQE := "wi-nz-2003-gqeberha"
const PER := "sa-ind-2022-perth"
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

func deliver(runs: int, extra := "", wicket := false) -> void:
	m.cur_wide = extra == "W"
	m.running_extra = extra
	m.cur_noball = extra == "NB"
	m.trial_live = false
	m.contacted = runs in [4,6] and extra.is_empty()
	m.runs_started = runs in [1, 2, 3] # Exercise the normal completed-run branch without animating contact.
	m.match_card.delivery_striker = m.match_card.striker
	m.end_ball(runs, wicket, "wicket" if wicket else ("runs" if runs else "dot"))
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
	ck(campaign.route_length() >= 96 and campaign.level_number(MUM) == 94 and campaign.level_number(GQE) == 95 and campaign.level_number(PER) == 96, "Fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 27 and odi_total >= 18 and (campaign.route_length() != 96 or (t20_total == 27 and odi_total == 18)), "Level 96 chapter totals are 51, 27 and 18")
	for id in [MUM, GQE, PER]:
		select_level(ODI if id == GQE else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1, 94):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 28359 and not campaign.is_unlocked(GQE), "Level 93 progression opens only Mumbai")

	start_level(T20,MUM)
	ck(("T20 25/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +486 coins", "Mumbai shows the exact reward and chapter count")
	ck(press("PLAY"), "Mumbai launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 209 and m.wickets == 5 and m.balls == 102 and m.flow.chase_target == 254 and m.match_card.bat[3].r == 94 and m.story.active_participants() == {"striker":"Sam","partner":"Jacob","bowler":"Jasprit"}, "Mumbai starts Jacob on 94 at the exact T20 checkpoint")
	over([0,1,1,2,1,1])
	ck(m.runs == 215 and m.balls == 108 and m.match_card.bat[3].r == 96 and m.story.active_participants() == {"striker":"Jacob","partner":"Sam","bowler":"Hardik"}, "Two singles put Jacob on 96 to face Hardik")
	deliver(6)
	ck(m.runs == 221 and m.balls == 109 and m.match_card.bat[3].r == 102 and m.ui.banner.text == "Jacob · 100", "Six at 18.1 reaches 102 and shows the century banner")
	await shot("story-94-mumbai-century-844")
	deliver(1)
	deliver(0,"",true)
	ck(m.story.active_participants().striker == "Jamie", "Jamie enters for Sam")
	over([1,1,0])
	ck(m.runs == 224 and m.balls == 114 and m.story.active_participants().bowler == "Shivam", "Shivam takes the 20th")
	# Match the score, not the recorded run-out: wicket without a run, then
	# an extra completed run later on the replacement sequence.
	deliver(0,"",true)
	ck(m.story.active_participants().striker == "Jofra", "Jofra enters in the score-matched path")
	for r in [1,2,6]: deliver(r)
	deliver(0,"W")
	for r in [6,6]: deliver(r)
	await finish(MUM,"loss",246,7,120,28359,"India won by seven runs. Jacob made 105.")
	ck(not campaign.is_unlocked(GQE) and press("RETRY"), "Score-matched loss does not pay or unlock Gqeberha")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	for r in [6,3]: deliver(r)
	await finish(MUM,"win",254,5,116,28845,"India won by seven runs. Jacob made 105.")
	await shot("story-94-mumbai-semi-win-844")
	ck(campaign.is_unlocked(GQE) and not campaign.is_unlocked(PER) and press("MAP") and map._chapter == T20 and map._current == MUM and not map._reward.visible and m.TOTAL_BALLS != 120, "Mumbai pays 486 and opens only Gqeberha")

	start_level(ODI,GQE)
	ck(("ODI 17/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +491 coins", "Gqeberha shows the exact reward and chapter count")
	ck(press("PLAY"), "Gqeberha launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 200 and m.wickets == 8 and m.balls == 282 and m.flow.chase_target == 242 and m.story.active_participants() == {"striker":"Vasbert","partner":"Nixon","bowler":"Andre"}, "Gqeberha has the exact ODI checkpoint")
	# A legal-ball wicket matches the team score, not the non-striker run-out.
	deliver(0,"",true)
	ck(m.wickets == 9 and m.story.active_participants().striker == "Mervyn", "Mervyn enters in the score-matched nine-down path")
	over([2,0,1,1,1])
	ck(m.runs == 205 and m.balls == 288 and m.story.active_participants().bowler == "Shane", "Shane takes the 49th at 205")
	over([4,2,1,2,2,2])
	ck(m.runs == 218 and m.balls == 294 and m.story.active_participants().bowler == "Andre", "Andre returns for the 50th")
	for r in [1,1,1]: deliver(r)
	deliver(0,"",true)
	await finish(GQE,"loss",221,10,298,28845,"New Zealand won by 20 runs")
	ck(not campaign.is_unlocked(PER) and press("RETRY"), "All-out loss leaves Perth locked and retry resets the checkpoint")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	deliver(6)
	await finish(GQE,"win",242,8,295,29336,"New Zealand won by 20 runs")
	await shot("story-95-gqeberha-win-844")
	ck(campaign.is_unlocked(PER) and press("MAP") and map._chapter == ODI and map._current == GQE and not map._reward.visible and m.TOTAL_BALLS != 300, "Gqeberha pays 491, opens Perth and restores ordinary rules")

	start_level(T20,PER)
	ck(("T20 26/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +493 coins", "Perth shows the exact reward and chapter count")
	ck(press("PLAY"), "Perth launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 109 and m.wickets == 4 and m.balls == 102 and m.flow.chase_target == 134 and m.match_card.bat[4].r == 34 and m.story.active_participants() == {"striker":"David","partner":"Tristan","bowler":"Ravichandran"}, "Perth restores the T20 cap and exact checkpoint")
	for r in [6,6]: deliver(r)
	deliver(1,"LB")
	deliver(0,"",true)
	ck(m.story.active_participants().striker == "Wayne" and m.wickets == 5, "Wayne enters for Tristan")
	over([0,0])
	ck(m.runs == 122 and m.balls == 108 and m.match_card.extras.LB == 1 and m.story.active_participants().bowler == "Mohammed", "Legal leg-bye and Mohammed takes the 19th at 122")
	over([4,0,0,1,1,0])
	ck(m.runs == 128 and m.balls == 114 and m.story.active_participants().bowler == "Bhuvneshwar", "Bhuvneshwar takes the 20th at 128")
	for r in [0,1,4,4]: deliver(r)
	await finish(PER,"win",137,5,118,29829,"David finished unbeaten on 59")
	ck(m.match_card.bat[4].r == 59, "David finishes the played chase unbeaten on 59")
	await shot("story-96-perth-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == PER and ("T20 27/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Perth pays 493, hides the paid reward and restores ordinary rules")
	print("CENTURY PATHS 94-96: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
