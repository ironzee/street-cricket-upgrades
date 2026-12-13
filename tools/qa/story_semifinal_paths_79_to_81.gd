extends SceneTree
## Cross-format route for Levels 79-81. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const SYD := "pak-nz-2022-sydney-semi"
const MOH := "pak-ind-2011-mohali-semi"
const DUR := "aus-ind-2007-durban-semi"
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
	ck(campaign.route_length() >= 81 and campaign.level_number(SYD) == 79 and campaign.level_number(MOH) == 80 and campaign.level_number(DUR) == 81, "The semifinals append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 17 and odi_total >= 13 and (campaign.route_length() != 81 or (t20_total == 17 and odi_total == 13)), "Level 81 chapter denominators are 51, 17 and 13")
	for id in [SYD, MOH, DUR]:
		select_level(ODI if id == MOH else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides its payout: " + id)
	for n in range(1, 79):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 21579 and not campaign.is_unlocked(MOH), "Saved Level 78 progression opens only Sydney")

	start_level(T20,SYD)
	ck(("T20 15/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +423 coins", "Sydney shows the real first-clear reward and chapter count")
	await shot("story-79-sydney-intro-844")
	ck(press("PLAY"), "Sydney launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 132 and m.wickets == 2 and m.balls == 102 and m.flow.chase_target == 153 and m.story.active_participants() == {"striker":"Haris","partner":"Shan","bowler":"Lockie"}, "Sydney has the exact T20 semifinal checkpoint")
	deliver(1,"B")
	over([1,0,4,6,1])
	ck(m.runs == 145 and m.balls == 108 and m.match_card.extras.B == 1 and m.story.active_participants().bowler == "Mitchell", "One legal bye and Mitchell takes the 19th")
	for r in [0,1,1,1]: deliver(r)
	deliver(3,"B")
	deliver(0,"",true)
	m.next_ball()
	ck(m.runs == 151 and m.wickets == 3 and m.balls == 114 and m.match_card.extras.B == 4 and m.story.active_participants() == {"striker":"Shan","partner":"Iftikhar","bowler":"Tim"}, "Haris falls, Iftikhar enters and Tim takes the 20th")
	deliver(0,"W")
	ck(m.runs == 152 and m.balls == 114 and m.match_card.extras.W == 1, "Final-over wide leaves one run and does not count as a ball")
	deliver(1)
	await finish(SYD,"win",153,3,115,22002,"Pakistan finished 153/3 in 19.1 overs")
	await shot("story-79-sydney-win-844")
	ck(campaign.is_unlocked(MOH) and not campaign.is_unlocked(DUR) and press("MAP") and map._chapter == T20 and map._current == SYD and not map._reward.visible and m.TOTAL_BALLS != 120, "Sydney pays 423 and only opens Mohali")

	start_level(ODI,MOH)
	ck(("ODI 12/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +428 coins", "Mohali shows the real first-clear reward and chapter count")
	ck(press("PLAY"), "Mohali launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 210 and m.wickets == 9 and m.balls == 282 and m.flow.chase_target == 261 and m.story.active_participants() == {"striker":"Misbah","partner":"Saeed","bowler":"Zaheer"}, "Mohali has the exact last-wicket ODI checkpoint")
	deliver(4,"W")
	ck(m.runs == 215 and m.balls == 282 and m.match_card.extras.W == 5 and m.story.active_participants().striker == "Misbah", "Five wides preserve the 48th-over ball and striker")
	over([0,0,4,0,4,1])
	ck(m.runs == 224 and m.balls == 288 and m.story.active_participants().bowler == "Munaf", "Munaf takes the 49th at 224")
	over([0,6,0,0,1,0])
	ck(m.runs == 231 and m.balls == 294 and m.story.active_participants().bowler == "Zaheer", "Zaheer returns for the 50th at 231")
	for r in [0,0,0,0]: deliver(r)
	deliver(0,"",true)
	await finish(MOH,"loss",231,10,299,22002,"India won by 29 runs")
	await shot("story-80-mohali-loss-844")
	ck(not campaign.is_unlocked(DUR) and press("RETRY"), "The final wicket settles an unpaid loss and retry keeps Durban locked")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	for r in [6,6,3]: deliver(r)
	await finish(MOH,"win",261,9,297,22430,"India won by 29 runs")
	await shot("story-80-mohali-win-844")
	ck(campaign.is_unlocked(DUR) and press("MAP") and map._chapter == ODI and map._current == MOH and not map._reward.visible and m.TOTAL_BALLS != 300, "Mohali pays 428, opens Durban and restores ordinary rules")

	start_level(T20,DUR)
	ck(("T20 16/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +433 coins", "Durban shows the real first-clear reward and chapter count")
	ck(press("PLAY"), "Durban launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 159 and m.wickets == 4 and m.balls == 102 and m.flow.chase_target == 189 and m.story.active_participants() == {"striker":"Michael","partner":"Mike","bowler":"Harbhajan"} and m.match_card.bat[4].r == 11, "Durban has the exact T20 checkpoint and unique short names")
	deliver(0,"",true)
	ck(m.story.active_participants().striker == "Brad" and m.wickets == 5, "Brad enters when Michael falls")
	over([1,0,0,1,1])
	ck(m.runs == 162 and m.story.active_participants().bowler == "RP", "RP takes the 19th at 162")
	for r in [0,0]: deliver(r)
	deliver(0,"NB")
	ck(m.balls == 110 and m.runs == 163 and m.match_card.extras.NB == 1, "Durban no-ball adds one without using a legal delivery")
	over([1,1,0,2])
	ck(m.runs == 167 and m.story.active_participants() == {"striker":"Mike","partner":"Brad","bowler":"Joginder"}, "Joginder bowls the 20th with Mike on strike")
	for r in [0,0]: deliver(r)
	deliver(0,"",true)
	ck(m.wickets == 6 and m.story.active_participants().striker == "Brett", "Brett comes in for Mike")
	deliver(2)
	deliver(0,"",true)
	ck(m.wickets == 7 and m.story.active_participants().striker == "Mitchell", "Mitchell comes in for Brett")
	deliver(4)
	await finish(DUR,"loss",173,7,120,22430,"India won by 15 runs")
	ck(press("RETRY"), "Durban replays after the real-score loss")
	over([6,6,6,0,0,0])
	over([6,0,0,0,0,0])
	deliver(6)
	await finish(DUR,"win",189,4,115,22863,"India won by 15 runs")
	await shot("story-81-durban-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == DUR and ("T20 17/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Durban pays 433, hides its paid reward and restores ordinary rules")
	print("SEMIFINAL PATHS 79-81: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
