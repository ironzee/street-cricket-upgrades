extends SceneTree
## Cross-format route for Levels 76-78. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const MUM := "eng-sa-2016-mumbai"
const NOTT := "wi-aus-2019-nottingham"
const KOL := "ind-wi-2026-kolkata"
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
	m.cur_wide = false
	m.running_extra = extra
	m.cur_noball = false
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
	ck(campaign.route_length() >= 78 and campaign.level_number(MUM) == 76 and campaign.level_number(NOTT) == 77 and campaign.level_number(KOL) == 78, "The new fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 15 and odi_total >= 12 and (campaign.route_length() != 78 or (t20_total == 15 and odi_total == 12)), "Level 78 chapter denominators are 51, 15 and 12")
	for id in [MUM, NOTT, KOL]:
		select_level(ODI if id == NOTT else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides its payout: " + id)
	for n in range(1, 76):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 20325 and not campaign.is_unlocked(NOTT), "Saved Level 75 progression opens only Mumbai")

	start_level(T20,MUM)
	ck(("T20 13/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +414 coins", "Mumbai shows the real first-clear reward and chapter count")
	ck(press("PLAY"), "Mumbai launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 202 and m.wickets == 5 and m.balls == 102 and m.flow.chase_target == 230 and m.story.active_participants() == {"striker":"Joe","partner":"Moeen","bowler":"Chris"}, "Mumbai has the exact 120-ball T20 checkpoint")
	for r in [4,4,4,1,0]: deliver(r)
	deliver(4,"LB")
	m.next_ball()
	ck(m.runs == 219 and m.balls == 108 and m.match_card.extras.LB == 4 and m.story.active_participants().bowler == "Kagiso", "Legal boundary leg-byes complete the 18th, then Kagiso takes over")
	deliver(0)
	deliver(0,"",true)
	ck(m.story.active_participants().striker == "Chris" and m.wickets == 6, "Chris replaces Joe")
	over([4,1,4,1])
	ck(m.runs == 229 and m.balls == 114 and m.story.active_participants().bowler == "Kyle", "Kyle takes over at 229 after 19 overs")
	deliver(0,"",true)
	for r in [0,0,1]: deliver(r)
	await finish(MUM,"win",230,7,118,20739,"England finished 230/8 in 19.4 overs")
	ck(campaign.is_unlocked(NOTT) and not campaign.is_unlocked(KOL) and press("MAP") and map._chapter == T20 and map._current == MUM and not map._reward.visible and m.TOTAL_BALLS != 120, "Mumbai pays 414, opens only Nottingham and returns to T20")

	start_level(ODI,NOTT)
	ck(("ODI 11/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +419 coins", "Nottingham shows the real reward and ODI count")
	ck(press("PLAY"), "Nottingham launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 255 and m.wickets == 8 and m.balls == 282 and m.flow.chase_target == 289 and m.story.active_participants() == {"striker":"Ashley","partner":"Sheldon","bowler":"Mitchell"}, "Nottingham sets the exact 300-ball ODI checkpoint")
	deliver(0)
	deliver(1,"LB")
	deliver(0,"",true)
	ck(m.wickets == 9 and m.story.active_participants().striker == "Oshane" and not m.flow.innings_done(), "Oshane enters after the ninth wicket and play continues")
	over([0,0,0])
	ck(m.balls == 288 and m.story.active_participants().bowler == "Marcus", "Marcus takes over at 48.0")
	over([0,0,0,0,1,0])
	ck(m.balls == 294 and m.story.active_participants().bowler == "Nathan", "Nathan bowls the 50th")
	for r in [0,0,4,4,4,4]: deliver(r)
	await finish(NOTT,"loss",273,9,300,20739,"Australia won by 15 runs")
	ck(not campaign.is_unlocked(KOL) and press("RETRY"), "Losing at 50 overs does not pay or open Kolkata")
	over([6,6,6,0,0,0])
	over([6,6,0,0,0,0])
	deliver(4)
	await finish(NOTT,"win",289,8,295,21158,"Australia won by 15 runs")
	await shot("story-77-nottingham-win-844")
	ck(campaign.is_unlocked(KOL) and press("MAP") and map._chapter == ODI and map._current == NOTT and not map._reward.visible and m.TOTAL_BALLS != 300, "Nottingham pays 419 and opens Kolkata")

	start_level(T20,KOL)
	ck(("T20 14/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +421 coins", "Kolkata shows the real reward and T20 count")
	await shot("story-78-kolkata-intro-844")
	ck(press("PLAY"), "Kolkata launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 179 and m.wickets == 4 and m.balls == 108 and m.flow.chase_target == 196 and m.story.active_participants() == {"striker":"Hardik","partner":"Sanju","bowler":"Shamar"} and m.match_card.bat[1].r == 87, "Kolkata restores 120 balls and Sanju's actual 87")
	for r in [1,6,6,1]: deliver(r)
	ck(m.runs == 193 and m.balls == 112 and m.match_card.bat[1].r == 100 and m.ui.banner.text == "Sanju · 100", "Sanju reaches a playable alternate hundred after 18.4 overs")
	await shot("story-78-kolkata-century-844")
	over([0,0])
	ck(m.story.active_participants().bowler == "Romario" and m.balls == 114, "Romario takes over for the 20th")
	deliver(4)
	await finish(KOL,"win",197,4,115,21579,"Sanju finished unbeaten on 97")
	await shot("story-78-kolkata-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == KOL and ("T20 15/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Kolkata pays 421, hides its paid reward and restores normal limits")
	print("CENTURY PATHS 76-78: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
