extends SceneTree
## Cross-format route for Levels 70-72. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const NORTH := "usa-sa-2024-north-sound"
const HOBART := "zim-ire-2015-hobart"
const SHARJAH := "sa-sl-2021-sharjah"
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
	m.contacted = false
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
	ck(campaign.route_length() >= 72 and campaign.level_number(NORTH) == 70 and campaign.level_number(HOBART) == 71 and campaign.level_number(SHARJAH) == 72, "The three levels append in T20 / ODI / T20 order")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 11 and odi_total >= 10, "Chapter denominators include the Levels 70-72 fixtures")
	for n in range(1, 70):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck("TOUR 51/51" in map._progress.text and campaign.coin_balance() == 17925 and not campaign.is_unlocked(HOBART), "Map and baseline balance reflect the previous milestone")

	start_level(T20, NORTH)
	ck(("T20 9/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +390 coins", "North Sound shows its chapter count and exact reward")
	ck(press("PLAY"), "North Sound launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 167 and m.wickets == 5 and m.balls == 108 and m.flow.chase_target == 195 and m.story.active_participants() == {"striker":"Harmeet","partner":"Andries","bowler":"Kagiso"}, "North Sound starts the exact two-over T20 chase")
	deliver(0, "", true)
	ck(m.wickets == 6 and m.story.active_participants().striker == "Jasdeep", "Harmeet's wicket brings Jasdeep in")
	over([0,0,1,1,0])
	ck(m.balls == 114 and m.story.active_participants() == {"striker":"Andries","partner":"Jasdeep","bowler":"Anrich"}, "The 20th starts on the right strike with Anrich")
	for r in [1,1,0,4,1,0]: deliver(r)
	await finish(NORTH,"loss",176,6,120,17925,"South Africa won by 18 runs")
	ck(not campaign.is_unlocked(HOBART) and press("RETRY"), "North Sound's loss leaves Hobart locked and retry available")
	over([6,6,0,0,0,0])
	for r in [6,6,4]: deliver(r)
	await finish(NORTH,"win",195,5,117,18315,"South Africa won by 18 runs")
	ck(press("MAP") and map._chapter == T20 and map._current == NORTH and not map._reward.visible and m.TOTAL_BALLS != 120, "North Sound returns to its T20 card and hides its paid reward")

	start_level(ODI,HOBART)
	ck(("ODI 9/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +395 coins", "Hobart shows its chapter count and exact reward")
	ck(press("PLAY"), "Hobart launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 306 and m.wickets == 8 and m.balls == 288 and m.flow.chase_target == 332 and m.story.active_participants() == {"striker":"Regis","partner":"Tawanda","bowler":"Kevin"}, "Hobart switches to the exact 50-over ODI checkpoint")
	over([1,2,4,4,6,2])
	ck(m.runs == 325 and m.balls == 294 and m.story.active_participants().bowler == "Alex", "Alex starts Hobart's final over")
	deliver(0,"",true)
	ck(m.wickets == 9 and m.story.active_participants().striker == "Tendai" and not m.flow.innings_done(), "Tendai arrives at nine down and the chase stays live")
	deliver(1)
	deliver(0,"",true)
	await finish(HOBART,"loss",326,10,297,18315,"Ireland won by five runs")
	await shot("story-71-hobart-all-out-844")
	ck(not campaign.is_unlocked(SHARJAH) and press("RETRY"), "Hobart's all-out loss does not open Sharjah")
	over([1,2,4,4,6,2])
	deliver(6)
	deliver(1)
	await finish(HOBART,"win",332,8,296,18710,"Ireland won by five runs")
	await shot("story-71-hobart-win-844")
	ck(press("MAP") and map._chapter == ODI and map._current == HOBART and not map._reward.visible and m.TOTAL_BALLS != 300, "Hobart returns to its ODI card and hides its paid reward")

	start_level(T20,SHARJAH)
	ck(("T20 10/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +400 coins", "Sharjah shows its chapter count and exact reward")
	await shot("story-72-sharjah-intro-844")
	ck(press("PLAY"), "Sharjah launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 112 and m.wickets == 4 and m.balls == 102 and m.flow.chase_target == 143 and m.story.active_participants() == {"striker":"Temba","partner":"David","bowler":"Wanindu"}, "Sharjah restores the T20 cap and exact checkpoint")
	deliver(0,"",true)
	ck(m.wickets == 5 and m.story.active_participants().striker == "Dwaine", "First wicket brings Dwaine in")
	deliver(0,"",true)
	ck(m.wickets == 6 and m.story.active_participants().striker == "Kagiso" and m.match_card.figures[0].w == 2, "Second wicket brings Kagiso in; Wanindu gets both played wickets")
	deliver(1,"LB")
	over([2,2,1])
	ck(m.balls == 108 and m.match_card.extras.LB == 1 and m.story.active_participants().bowler == "Dushmantha", "Sharjah rotates to Dushmantha for the 19th")
	over([1,1,1,6,0,1])
	ck(m.balls == 114 and m.story.active_participants() == {"striker":"Kagiso","partner":"David","bowler":"Lahiru"}, "Lahiru starts the 20th against Kagiso")
	for r in [1,6,6,1,4]: deliver(r)
	await finish(SHARJAH,"win",146,6,119,19110,"hat-trick across two overs")
	await shot("story-72-sharjah-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == SHARJAH and ("T20 11/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Sharjah returns to its chapter with the updated clear count and hides its paid reward")
	print("WICKET PATHS 70-72: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
