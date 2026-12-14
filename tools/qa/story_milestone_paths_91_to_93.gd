extends SceneTree
## Cross-format route for Levels 91-93. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const MUM := "nep-sco-2026-mumbai"
const NOT := "eng-pak-2019-nottingham"
const BRI := "zim-ban-2022-brisbane"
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
	ck(campaign.route_length() >= 93 and campaign.level_number(MUM) == 91 and campaign.level_number(NOT) == 92 and campaign.level_number(BRI) == 93, "The new fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 25 and odi_total >= 17 and (campaign.route_length() != 93 or (t20_total == 25 and odi_total == 17)), "Level 93 chapter denominators are 51, 25 and 17")
	for id in [MUM, NOT, BRI]:
		select_level(ODI if id == NOT else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides its payout: " + id)
	for n in range(1, 91):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 26931 and not campaign.is_unlocked(NOT), "Saved Level 90 progression opens only Mumbai")

	start_level(T20,MUM)
	ck(("T20 23/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +471 coins", "Mumbai shows the exact reward and chapter count")
	ck(press("PLAY"), "Mumbai launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 143 and m.wickets == 3 and m.balls == 102 and m.flow.chase_target == 171 and m.match_card.bat[3].r == 35 and m.story.active_participants() == {"striker":"Gulsan","partner":"Dipendra","bowler":"Brad"}, "Mumbai starts Dipendra on 35 at the exact T20 checkpoint")
	over([0,0,1,2,6,4])
	ck(m.runs == 156 and m.balls == 108 and m.match_card.bat[3].r == 47 and m.story.active_participants().bowler == "Bradley", "Bradley takes the 19th with Dipendra on 47")
	over([6,0,1,1,1,1])
	ck(m.runs == 166 and m.balls == 114 and m.match_card.bat[3].r == 49 and m.story.active_participants() == {"striker":"Dipendra","partner":"Gulsan","bowler":"Brad"}, "Brad returns for the 20th with Dipendra one away from fifty")
	deliver(1)
	ck(m.runs == 167 and m.balls == 115 and m.match_card.bat[3].r == 50 and m.ui.banner.text == "Dipendra · 50" and m.story.active_participants().striker == "Gulsan", "Dipendra reaches 50 then hands strike to Gulsan")
	await shot("story-91-mumbai-fifty-844")
	deliver(4)
	await finish(MUM,"win",171,3,116,27402,"Dipendra finished unbeaten on 50")
	await shot("story-91-mumbai-win-844")
	ck(campaign.is_unlocked(NOT) and not campaign.is_unlocked(BRI) and press("MAP") and map._chapter == T20 and map._current == MUM and not map._reward.visible and m.TOTAL_BALLS != 120, "Mumbai pays 471 and opens only Nottingham")

	start_level(ODI,NOT)
	ck(("ODI 16/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +476 coins", "Nottingham shows the exact reward and chapter count")
	ck(press("PLAY"), "Nottingham launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 296 and m.wickets == 6 and m.balls == 276 and m.flow.chase_target == 349 and m.story.active_participants() == {"striker":"Chris","partner":"Moeen","bowler":"Mohammad"}, "Nottingham starts 53 off 24 at the exact ODI checkpoint")
	for r in [2,2,4,0]: deliver(r)
	deliver(0,"W")
	deliver(0,"W")
	deliver(1,"LB")
	over([4])
	ck(m.runs == 311 and m.balls == 282 and m.match_card.extras.W == 2 and m.match_card.extras.LB == 1 and m.story.active_participants().bowler == "Wahab", "Two wides and one legal leg-bye; Wahab takes the 48th")
	for r in [2,0,6,1]: deliver(r)
	# Match the score, wickets and bowling order without simulating the 2019
	# crossed-batters rule after the first catch.
	deliver(0,"",true)
	ck(m.wickets == 7 and m.story.active_participants().striker == "Jofra", "Jofra enters after the seventh wicket")
	deliver(0,"",true)
	ck(m.wickets == 8 and m.story.active_participants().striker == "Adil", "Adil enters after the eighth wicket in the score-matched route")
	m.next_ball()
	ck(m.runs == 320 and m.balls == 288 and m.story.active_participants().bowler == "Mohammad", "Mohammad returns for the 49th")
	for r in [1,0,1]: deliver(r)
	deliver(0,"",true)
	ck(m.wickets == 9 and m.story.active_participants().striker == "Mark", "Mark enters at nine down")
	over([1,1])
	ck(m.runs == 324 and m.balls == 294 and m.story.active_participants().bowler == "Wahab", "Wahab returns for the 50th")
	for r in [0,4,0,1,1,4]: deliver(r)
	await finish(NOT,"loss",334,9,300,27402,"Pakistan won by 14 runs")
	ck(not campaign.is_unlocked(BRI) and press("RETRY"), "Score-matched loss pays nothing and Brisbane stays locked")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	for r in [6,6,4,1]: deliver(r)
	await finish(NOT,"win",349,6,292,27878,"Pakistan won by 14 runs")
	ck(campaign.is_unlocked(BRI) and press("MAP") and map._chapter == ODI and map._current == NOT and not map._reward.visible and m.TOTAL_BALLS != 300, "Nottingham pays 476, opens Brisbane and restores normal rules")

	start_level(T20,BRI)
	ck(("T20 24/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +481 coins", "Brisbane shows the exact reward and chapter count")
	ck(press("PLAY"), "Brisbane launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 111 and m.wickets == 5 and m.balls == 102 and m.flow.chase_target == 151 and m.story.active_participants() == {"striker":"Ryan","partner":"Sean","bowler":"Hasan"}, "Brisbane restores the T20 cap and exact checkpoint")
	deliver(1)
	deliver(0,"W")
	over([2,1,1,4,4])
	ck(m.runs == 125 and m.balls == 108 and m.story.active_participants().bowler == "Shakib", "Shakib takes the 19th at 125")
	# Score-matched path, not a reenactment of the non-striker-end run-out.
	for r in [1,2,4]: deliver(r)
	deliver(0,"",true)
	ck(m.wickets == 6 and m.story.active_participants().striker == "Brad", "Brad enters in the score-matched six-down path")
	over([2,1])
	ck(m.runs == 135 and m.balls == 114 and m.story.active_participants().bowler == "Mosaddek", "Mosaddek starts the 20th at 135")
	deliver(1,"LB")
	deliver(0,"",true)
	deliver(4,"LB")
	deliver(6)
	deliver(0,"",true)
	ck(m.wickets == 8 and m.balls == 119 and m.runs == 146 and m.story.active_participants().striker == "Blessing", "Blessing enters before the last legal ball")
	# A standard no-ball tests the rebowl. The game does not simulate the keeper review.
	deliver(0,"NB")
	ck(m.runs == 147 and m.balls == 119 and m.match_card.extras.NB == 1 and not m.flow.innings_done(), "No-ball at 19.5 adds one and does not end the match")
	deliver(0)
	var note := "The final delivery was rebowled after a no-ball."
	await finish(BRI,"loss",147,8,120,27878,note)
	await shot("story-93-brisbane-rebowled-loss-844")
	ck(press("RETRY"), "Brisbane retries from the same checkpoint")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	deliver(4)
	await finish(BRI,"win",151,5,115,28359,note)
	await shot("story-93-brisbane-rebowled-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == BRI and ("T20 25/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Brisbane pays 481, hides its paid reward and restores normal rules")
	print("MILESTONE PATHS 91-93: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
