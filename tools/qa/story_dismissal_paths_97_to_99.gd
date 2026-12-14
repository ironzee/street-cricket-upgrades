extends SceneTree
## Cross-format route for Levels 97-99. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const MUM := "nep-eng-2026-mumbai"
const MAN := "aus-sa-2019-manchester"
const DEL := "uae-can-2026-delhi"
const NEP_SCO := "nep-sco-2026-mumbai"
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
	m.end_ball(runs, wicket, dismissal if wicket else ("runs" if runs else "dot"))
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

func show_row(row: Button) -> void:
	row.grab_focus()
	await process_frame
	var scroller: Node = row.get_parent()
	while scroller != null and not (scroller is ScrollContainer): scroller = scroller.get_parent()
	if scroller != null: scroller.ensure_control_visible(row)
	await process_frame

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 99 and campaign.level_number(MAN) == 98 and campaign.level_number(DEL) == 97 and campaign.level_number(MUM) == 99, "Fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 29 and odi_total >= 19 and (campaign.route_length() != 99 or (t20_total == 29 and odi_total == 19)), "Level 99 chapter totals are 51, 29 and 19")
	for id in [MAN, DEL, MUM]:
		select_level(ODI if id == MAN else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,97):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 29829 and not campaign.is_unlocked(MAN), "Level 96 progression opens only Delhi")

	start_level(T20,DEL)
	ck(("T20 27/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +495 coins", "Delhi shows the exact reward and chapter count")
	ck(press("PLAY"), "Delhi launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 112 and m.wickets == 4 and m.balls == 102 and m.flow.chase_target == 151 and m.match_card.bat[0].r == 56 and m.story.active_participants() == {"striker":"Shoaib","partner":"Aryansh","bowler":"Jaskaran"}, "Delhi has the exact T20 checkpoint")
	for r in [4,6]: deliver(r)
	deliver(0,"W")
	over([0,2,0,0])
	ck(m.runs == 125 and m.balls == 108 and m.story.active_participants().bowler == "Kaleem", "Kaleem takes the 19th at 125")
	for r in [2,4,4,1]: deliver(r)
	deliver(0,"NB")
	ck(m.runs == 137 and m.balls == 112 and m.free_hit and m.story.active_participants().striker == "Shoaib", "No-ball uses no legal delivery and sets Shoaib's free hit")
	deliver(4)
	ck(m.runs == 141 and m.balls == 113 and not m.free_hit, "Free-hit four uses one legal delivery")
	over([2])
	ck(m.runs == 143 and m.balls == 114 and m.story.active_participants() == {"striker":"Aryansh","partner":"Shoaib","bowler":"Jaskaran"}, "Legal two closes the 19th and Jaskaran returns")
	for r in [6,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.runs == 150 and m.balls == 117 and m.wickets == 5 and m.story.active_participants().striker == "Arfan", "Arfan replaces Shoaib with one needed")
	deliver(1)
	await finish(DEL,"win",151,5,118,30324,"Aryansh finished unbeaten on 74")
	ck(m.match_card.bat[0].r == 74 and m.match_card.bat[6].r == 1 and m.match_card.bat[6].b == 1, "Aryansh makes 74 and Arfan hits the winning single first ball")
	await shot("story-97-delhi-win-844")
	ck(campaign.is_unlocked(MAN) and not campaign.is_unlocked(MUM) and press("MAP") and map._chapter == T20 and map._current == DEL and not map._reward.visible and m.TOTAL_BALLS != 120, "Delhi pays 495, opens only Manchester and restores ordinary rules")

	start_level(ODI,MAN)
	ck(("ODI 18/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +500 coins", "Manchester shows the exact reward and chapter count")
	ck(press("PLAY"), "Manchester launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 284 and m.wickets == 7 and m.balls == 282 and m.flow.chase_target == 326 and m.story.active_participants() == {"striker":"Usman","partner":"Mitchell","bowler":"Chris"}, "Manchester has the exact ODI checkpoint")
	over([1,6,4,1,4,1])
	ck(m.runs == 301 and m.balls == 288 and m.story.active_participants().bowler == "Kagiso", "Kagiso takes the 49th with Usman on strike")
	deliver(0,"",true,"bowled")
	ck(m.runs == 301 and m.wickets == 8 and m.balls == 289 and m.match_card.bat[2].out and m.story.active_participants() == {"striker":"Jason","partner":"Mitchell","bowler":"Kagiso"}, "Kagiso bowls Usman and Jason enters at 48.1")
	await shot("story-98-manchester-jason-844")
	for r in [2,2,1]: deliver(r)
	deliver(0,"",true,"bowled")
	ck(m.runs == 306 and m.wickets == 9 and m.balls == 293 and m.match_card.bat[8].out and m.story.active_participants() == {"striker":"Nathan","partner":"Jason","bowler":"Kagiso"} and m.match_card.figures[1].w == 2, "Kagiso bowls Mitchell and Nathan enters at 48.5")
	await shot("story-98-manchester-nathan-844")
	over([2])
	ck(m.runs == 308 and m.balls == 294 and m.story.active_participants() == {"striker":"Jason","partner":"Nathan","bowler":"Andile"}, "Andile takes the 50th with Jason on strike")
	deliver(3)
	ck(m.runs == 311 and m.balls == 295 and m.story.active_participants().striker == "Nathan", "One legal three rotates strike to Nathan")
	for r in [1,2,1]: deliver(r)
	deliver(0,"",true,"caught")
	await finish(MAN,"loss",315,10,299,30324,"South Africa won by 10 runs")
	await shot("story-98-manchester-loss-844")
	ck(not campaign.is_unlocked(MUM) and press("RETRY"), "Manchester loss does not pay or open Mumbai")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	deliver(6)
	await finish(MAN,"win",326,7,295,30824,"South Africa won by 10 runs")
	ck(campaign.is_unlocked(MUM) and press("MAP") and map._chapter == ODI and map._current == MAN and not map._reward.visible and m.TOTAL_BALLS != 300, "Manchester pays 500 and opens Mumbai")

	select_level(T20,NEP_SCO)
	ck(map._matchup.text == "Nepal vs Scotland" and map._lighting.text == "Rooftop lighting: Night", "The earlier Nepal match stays a nighttime fixture")
	select_level(T20,MUM)
	ck(map._matchup.text == "Nepal vs England" and map._venue.text == "Wankhede Stadium" and map._lighting.text == "Rooftop lighting: Daylight" and ("T20 28/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +505 coins", "Mumbai shows the distinct daylight match and exact payout")
	await show_row(map._cup_rows[T20][MUM])
	await shot("story-99-mumbai-daylight-map-844")
	map._action.pressed.emit()
	ck(m.story.level.get("id") == MUM and press("PLAY"), "Mumbai launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 139 and m.wickets == 4 and m.balls == 102 and m.flow.chase_target == 185 and m.tod_name == "day" and m.story.active_participants() == {"striker":"Aarif","partner":"Lokesh","bowler":"Jofra"}, "Mumbai starts the exact T20 checkpoint in daylight")
	deliver(0,"W")
	deliver(6)
	deliver(0,"",true,"caught")
	ck(m.story.active_participants().striker == "Gulsan" and m.wickets == 5, "Gulsan comes in for Aarif")
	deliver(1)
	deliver(0,"W")
	over([6,6,1])
	ck(m.runs == 161 and m.balls == 108 and m.story.active_participants().bowler == "Luke", "Luke takes the 19th at 161")
	deliver(4)
	deliver(0,"W")
	deliver(0,"W")
	for r in [0,4]: deliver(r)
	deliver(0,"W")
	for r in [2,1]: deliver(r)
	deliver(0,"",true,"bowled")
	ck(m.story.active_participants().striker == "Karan" and m.wickets == 6, "Karan comes in for Gulsan")
	m.next_ball()
	ck(m.runs == 175 and m.balls == 114 and m.story.active_participants().bowler == "Sam", "Sam takes the 20th at 175")
	for r in [0,1,1,2,0,1]: deliver(r)
	await finish(MUM,"loss",180,6,120,30824,"Lokesh finished unbeaten on 39")
	ck(m.match_card.bat[5].r == 39 and press("RETRY"), "Lokesh finished on 39 and retry resets the checkpoint")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	for r in [6,4]: deliver(r)
	await finish(MUM,"win",185,4,116,31329,"England won by four runs")
	await shot("story-99-mumbai-daylight-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == MUM and ("T20 29/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Mumbai pays 505, hides paid reward and restores ordinary rules")
	print("DISMISSAL PATHS 97-99: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
