extends SceneTree
## Cross-format route for Levels 88-90. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const SSC := "pak-ned-2026-colombo-ssc"
const PRE := "sl-pak-2011-colombo-premadasa"
const ADE := "sa-ned-2022-adelaide"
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
	ck(campaign.route_length() >= 90 and campaign.level_number(SSC) == 88 and campaign.level_number(PRE) == 89 and campaign.level_number(ADE) == 90, "The new fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 23 and odi_total >= 16 and (campaign.route_length() != 90 or (t20_total == 23 and odi_total == 16)), "Level 90 chapter denominators are 51, 23 and 16")
	for id in [SSC, PRE, ADE]:
		select_level(ODI if id == PRE else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides its payout: " + id)
	for n in range(1, 88):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 25539 and not campaign.is_unlocked(PRE), "Saved Level 87 progression opens only SSC")

	select_level(T20,SSC)
	var row: Button = map._cup_rows[T20][SSC]
	ck(map._city.text == "Colombo, Sri Lanka" and map._venue.text == "Sinhalese Sports Club Ground" and map._matchup.text == "Pakistan vs Netherlands" and map._lighting.text == "Rooftop lighting: Daylight" and "Sinhalese Sports Club Ground" in row.tooltip_text, "SSC is the distinct daylight T20 venue in Colombo")
	ck(("T20 21/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +459 coins", "SSC shows the exact reward and chapter count")
	await show_row(row)
	await shot("story-88-colombo-ssc-map-844")
	map._action.pressed.emit()
	ck(m.story.level.get("id") == SSC and "Sinhalese Sports Club Ground, Colombo, Sri Lanka" in m.story.card_sub.text and press("PLAY"), "SSC intro and play match the selected fixture")
	ck(m.TOTAL_BALLS == 120 and m.runs == 115 and m.wickets == 7 and m.balls == 102 and m.flow.chase_target == 148 and m.tod_name == "day" and m.story.active_participants() == {"striker":"Shaheen","partner":"Faheem","bowler":"Paul"}, "SSC has the exact T20 checkpoint and daylight setting")
	over([0,1,1,2,0,0])
	ck(m.runs == 119 and m.balls == 108 and m.story.active_participants() == {"striker":"Faheem","partner":"Shaheen","bowler":"Logan"}, "Faheem faces Logan in the 19th")
	over([6,2,6,0,6,4])
	ck(m.runs == 143 and m.balls == 114 and m.match_card.bat[7].r == 25 and m.story.active_participants().bowler == "Bas", "Faheem scores 24 in the 19th and Bas takes the 20th")
	for r in [1,0,4]: deliver(r)
	await finish(SSC,"win",148,7,117,25998,"Faheem finished unbeaten on 29")
	ck(m.match_card.bat[7].r == 29, "Faheem finishes the played chase unbeaten on 29")
	await shot("story-88-colombo-ssc-win-844")
	ck(campaign.is_unlocked(PRE) and not campaign.is_unlocked(ADE) and press("MAP") and map._chapter == T20 and map._current == SSC and not map._reward.visible and m.TOTAL_BALLS != 120, "SSC pays 459 and opens only Premadasa")

	select_level(ODI,PRE)
	row = map._cup_rows[ODI][PRE]
	ck(map._city.text == "Colombo, Sri Lanka" and map._venue.text == "R Premadasa Stadium" and map._matchup.text == "Sri Lanka vs Pakistan" and map._lighting.text == "Rooftop lighting: Night" and "R Premadasa Stadium" in row.tooltip_text, "Premadasa is the distinct nighttime ODI venue in Colombo")
	ck(("ODI 15/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +464 coins", "Premadasa shows the exact reward and chapter count")
	await show_row(row)
	await shot("story-89-colombo-premadasa-map-844")
	map._action.pressed.emit()
	ck(m.story.level.get("id") == PRE and "R Premadasa Stadium, Colombo, Sri Lanka" in m.story.card_sub.text and "46 off 24 to win" in m.story.card_body.text and press("PLAY"), "Premadasa intro and play match the four-over fixture")
	ck(m.TOTAL_BALLS == 300 and m.runs == 232 and m.wickets == 7 and m.balls == 276 and m.flow.chase_target == 278 and m.tod_name == "night" and m.story.active_participants() == {"striker":"Chamara","partner":"Nuwan","bowler":"Abdur"}, "Premadasa has the exact ODI checkpoint and nighttime setting")
	# The real wicket was a stumping on this wide. The game uses a separate
	# legal wicket instead, replacing a later dot to preserve the total balls.
	deliver(0,"W")
	ck(m.runs == 233 and m.balls == 276 and m.wickets == 7 and m.match_card.extras.W == 1, "The wide adds one and uses no legal ball in the alternate path")
	deliver(0,"",true)
	ck(m.wickets == 8 and m.balls == 277 and m.story.active_participants().striker == "Rangana", "A separate legal wicket brings Rangana in; this is not a replay of the stumping")
	deliver(1,"LB")
	over([4,0,3,1])
	ck(m.runs == 242 and m.balls == 282 and m.story.active_participants().bowler == "Shoaib", "Shoaib takes the 48th at 242")
	deliver(0)
	deliver(1,"B")
	over([1,1,2,2])
	ck(m.runs == 249 and m.balls == 288 and m.story.active_participants().bowler == "Mohammad", "Mohammad takes the 49th at 249")
	deliver(1,"LB")
	for r in [1,1,1]: deliver(r)
	deliver(1,"LB")
	over([6])
	ck(m.runs == 260 and m.balls == 294 and m.story.active_participants().bowler == "Umar", "Umar takes the 50th at 260")
	for r in [0,1,4,0]: deliver(r)
	deliver(0,"",true)
	ck(m.wickets == 9 and m.story.active_participants().striker == "Muttiah", "Muttiah enters at nine down")
	deliver(1,"LB")
	await finish(PRE,"loss",266,9,300,25998,"Pakistan won by 11 runs")
	ck(not campaign.is_unlocked(ADE) and press("RETRY"), "Score-matched loss pays nothing and Adelaide stays locked")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	for r in [6,4]: deliver(r)
	await finish(PRE,"win",278,7,290,26462,"Pakistan won by 11 runs")
	await shot("story-89-colombo-premadasa-win-844")
	ck(campaign.is_unlocked(ADE) and press("MAP") and map._chapter == ODI and map._current == PRE and not map._reward.visible and m.TOTAL_BALLS != 300, "Premadasa pays 464, opens Adelaide and restores normal rules")

	start_level(T20,ADE)
	ck(("T20 22/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +469 coins", "Adelaide shows the exact reward and chapter count")
	ck(press("PLAY"), "Adelaide launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 118 and m.wickets == 6 and m.balls == 102 and m.flow.chase_target == 159 and m.tod_name == "day" and m.story.active_participants() == {"striker":"Heinrich","partner":"Keshav","bowler":"Bas"}, "Adelaide restores the 120-ball T20 cap and exact checkpoint")
	for r in [1,1]: deliver(r)
	deliver(0,"",true)
	ck(m.wickets == 7 and m.story.active_participants().striker == "Kagiso", "Kagiso comes in for Heinrich")
	over([1,1,1])
	ck(m.runs == 123 and m.balls == 108 and m.story.active_participants().bowler == "Logan", "Logan takes the 19th at 123")
	over([1,1,1,6,0,1])
	ck(m.runs == 133 and m.balls == 114 and m.story.active_participants().bowler == "Bas", "Bas returns for the 20th at 133")
	deliver(1)
	deliver(0,"W")
	deliver(2,"NB")
	ck(m.runs == 138 and m.balls == 115 and m.match_card.extras.W == 1 and m.match_card.extras.NB == 1, "Wide and two off a no-ball add four without using legal balls")
	for r in [2,0,1]: deliver(r)
	deliver(0,"",true)
	ck(m.wickets == 8 and m.story.active_participants().striker == "Anrich", "Anrich comes in for Keshav")
	deliver(4)
	await finish(ADE,"loss",145,8,120,26462,"Netherlands won by 13 runs")
	ck(press("RETRY"), "Adelaide retries from the same checkpoint")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	for r in [4,1]: deliver(r)
	await finish(ADE,"win",159,6,116,26931,"Netherlands won by 13 runs")
	await shot("story-90-adelaide-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == ADE and ("T20 23/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Adelaide pays 469, hides its paid reward and restores normal rules")
	print("COLOMBO PATHS 88-90: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
