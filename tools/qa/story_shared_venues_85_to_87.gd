extends SceneTree
## Cross-format route for Levels 85-87. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const FIRST_GRO := "aus-sco-2024-gros-islet"
const GRO := "eng-sa-2024-gros-islet"
const CAP := "wi-sl-2003-cape-town"
const MOH := "ind-aus-2016-mohali"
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
	ck(campaign.route_length() >= 87 and campaign.level_number(GRO) == 85 and campaign.level_number(CAP) == 86 and campaign.level_number(MOH) == 87, "The new fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 21 and odi_total >= 15 and (campaign.route_length() != 87 or (t20_total == 21 and odi_total == 15)), "Level 87 chapter denominators are 51, 21 and 15")
	for id in [GRO, CAP, MOH]:
		select_level(ODI if id == CAP else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides its payout: " + id)
	for n in range(1, 85):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 24183 and not campaign.is_unlocked(CAP), "Saved Level 84 progression opens only England at Gros Islet")

	select_level(T20,FIRST_GRO)
	var venue := "Daren Sammy National Cricket Stadium"
	var rows: Dictionary = map._cup_rows[T20]
	ck(map._venue.text == venue and map._matchup.text == "Australia vs Scotland" and campaign.level_number(FIRST_GRO) == 82 and campaign.is_cleared(FIRST_GRO), "Level 82 remains a distinct cleared match at the shared venue")
	await show_row(rows[FIRST_GRO])
	await shot("story-82-gros-islet-aus-sco-list-844")
	select_level(T20,GRO)
	ck(map._venue.text == venue and map._matchup.text == "England vs South Africa" and venue in rows[GRO].tooltip_text and "England vs South Africa" in rows[GRO].tooltip_text and "Australia vs Scotland" in rows[FIRST_GRO].tooltip_text and not map._action.disabled, "Level 85 points at England vs South Africa, not the other Gros Islet match")
	ck(("T20 19/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +447 coins", "Gros Islet shows the real reward and chapter count")
	await show_row(rows[GRO])
	await shot("story-85-gros-islet-eng-sa-list-844")
	map._action.pressed.emit()
	ck(m.story.level.get("id") == GRO and "46 off 24 to win" in m.story.card_body.text and press("PLAY"), "Level 85 launches with its own four-over chase")
	ck(m.TOTAL_BALLS == 120 and m.runs == 118 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 164 and m.story.active_participants() == {"striker":"Liam","partner":"Harry","bowler":"Ottneil"}, "Gros Islet has the exact start")
	over([4,4,6,2,1,4])
	ck(m.runs == 139 and m.balls == 102 and m.story.active_participants().bowler == "Kagiso", "Kagiso takes the 18th at 139")
	deliver(0)
	deliver(0,"",true)
	ck(m.story.active_participants().striker == "Sam" and m.wickets == 5, "Sam comes in for Liam")
	over([1,1,1,1])
	ck(m.runs == 143 and m.balls == 108 and m.story.active_participants().bowler == "Marco", "Marco takes the 19th at 143")
	over([0,2,1,1,1,2])
	ck(m.runs == 150 and m.balls == 114 and m.story.active_participants().bowler == "Anrich", "Anrich takes the 20th at 150")
	deliver(0,"",true)
	ck(m.story.active_participants().striker == "Jofra" and m.wickets == 6, "Jofra comes in for Harry")
	for r in [1,4,0,1,0]: deliver(r)
	await finish(GRO,"loss",156,6,120,24183,"South Africa won by seven runs")
	ck(not campaign.is_unlocked(CAP) and press("RETRY"), "Gros Islet loss pays nothing and Cape Town stays locked")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	for r in [6,4]: deliver(r)
	await finish(GRO,"win",164,4,110,24630,"South Africa won by seven runs")
	ck(campaign.is_unlocked(CAP) and not campaign.is_unlocked(MOH) and press("MAP") and map._chapter == T20 and map._current == GRO and not map._reward.visible and m.TOTAL_BALLS != 120, "Gros Islet pays 447 and returns to the same fixture")

	start_level(ODI,CAP)
	ck(("ODI 14/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +452 coins", "Cape Town shows the real reward and chapter count")
	ck(press("PLAY"), "Cape Town launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 200 and m.wickets == 8 and m.balls == 282 and m.flow.chase_target == 229 and m.story.active_participants() == {"striker":"Mervyn","partner":"Ramnaresh","bowler":"Aravinda"}, "Cape Town loads the exact ODI checkpoint")
	over([1,6,2,2,1,1])
	ck(m.runs == 213 and m.balls == 288 and m.story.active_participants().bowler == "Muttiah", "Muttiah takes the 49th at 213")
	over([0,1,0,1,0,0])
	ck(m.runs == 215 and m.balls == 294 and m.story.active_participants().bowler == "Prabath", "Prabath takes the 50th at 215")
	# Same score path, without claiming the recorded non-striker run-out was replayed.
	for r in [0,4,0,1]: deliver(r)
	deliver(0,"",true)
	ck(m.wickets == 9 and m.story.active_participants().striker == "Pedro", "Pedro enters at nine down")
	deliver(2)
	await finish(CAP,"loss",222,9,300,24630,"Sri Lanka won by six runs")
	ck(not campaign.is_unlocked(MOH) and press("RETRY"), "Cape Town loss pays nothing and Mohali stays locked")
	over([6,6,6,0,0,0])
	for r in [6,4,1]: deliver(r)
	await finish(CAP,"win",229,8,291,25082,"Sri Lanka won by six runs")
	ck(campaign.is_unlocked(MOH) and press("MAP") and map._chapter == ODI and map._current == CAP and not map._reward.visible and m.TOTAL_BALLS != 300, "Cape Town pays 452, opens Mohali and restores normal rules")

	select_level(T20,MOH)
	var mohali_venue := "Punjab Cricket Association IS Bindra Stadium, Mohali"
	ck(map._venue.text == mohali_venue and map._city.text == "Chandigarh, India" and ("T20 20/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +457 coins", "Mohali preserves the full map venue and shows the real reward")
	await show_row(rows[MOH])
	await shot("story-87-mohali-map-844")
	map._action.pressed.emit()
	ck(m.story.level.get("id") == MOH and m.story.card_title.text == "39 off 18 in Mohali" and mohali_venue + ", Chandigarh, India" in m.story.card_sub.text and "Dhoni at the other end" in m.story.card_body.text, "Mohali keeps the authored title, venue, and Dhoni display")
	await shot("story-87-mohali-intro-844")
	ck(press("PLAY"), "Mohali launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 122 and m.wickets == 4 and m.balls == 102 and m.flow.chase_target == 161 and m.story.active_participants() == {"striker":"Virat","partner":"Dhoni","bowler":"James"} and m.match_card.bat[2].r == 50 and m.match_card.bat[5].r == 12, "Mohali loads Virat on 50 and Dhoni on 12 at the exact T20 checkpoint")
	for r in [4,4,6,2]: deliver(r)
	deliver(1,"LB")
	over([2])
	ck(m.runs == 141 and m.balls == 108 and m.match_card.extras.LB == 1 and m.story.active_participants().bowler == "Nathan", "One legal leg-bye lets Nathan take over at 141")
	over([0,4,4,4,0,4])
	ck(m.runs == 157 and m.balls == 114 and m.match_card.bat[2].r == 82 and m.story.active_participants() == {"striker":"Dhoni","partner":"Virat","bowler":"James"}, "Virat reaches 82, leaving Dhoni to face the returning James")
	deliver(4)
	await finish(MOH,"win",161,4,115,25539,"Virat finished unbeaten on 82")
	await shot("story-87-mohali-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == MOH and ("T20 21/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Mohali pays 457, hides its paid reward and restores normal rules")
	print("SHARED VENUES 85-87: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
