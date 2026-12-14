extends SceneTree
## T20 regulation paths for Levels 121-123. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const CHE := "nz-uae-2026-chennai"
const COL := "zim-sl-2026-colombo-premadasa"
const LAU := "pak-ire-2024-lauderhill"
const MIR := "ind-sa-2014-mirpur-semi"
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
	m.runs_started = runs in [1, 2, 3]
	m.match_card.delivery_striker = m.match_card.striker
	var note := dismissal if wicket else ("SIX" if m.contacted and runs == 6 else ("FOUR" if m.contacted and runs == 4 else ("runs" if runs else "dot")))
	m.end_ball(runs, wicket, note)
	m.running_extra = ""

func settle() -> void:
	for i in range(180):
		if m.story.settled: return
		if m.state == m.RESULT and m.story.settle_t > 0.0:
			m.story.settle_t = 1.61
		await process_frame

func select_level(id: String) -> void:
	map._tabs[T20].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(T20, {})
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
	if m.ui.banner_tw and m.ui.banner_tw.is_valid(): m.ui.banner_tw.kill()
	m.ui.banner.hide()
	if m.timing_tw and m.timing_tw.is_valid(): m.timing_tw.kill()
	m.hud_timing.modulate.a = 0.0

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 123 and campaign.level_number(CHE) == 121 and campaign.level_number(COL) == 122 and campaign.level_number(LAU) == 123, "Stable route numbers 121-123")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 49 and odi_total >= 23 and (campaign.route_length() != 123 or (t20_total == 49 and odi_total == 23)), "Level 123 totals: TOUR 51, T20 49, ODI 23")
	for id in [CHE,COL,LAU]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,121):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 43089 and campaign.is_unlocked(CHE) and not campaign.is_unlocked(COL) and not campaign.is_unlocked(LAU), "Level 120 opens only Chennai")
	select_level(MIR)
	ck(map._current == MIR and not map._action.disabled and campaign.is_cleared(MIR) and not map._reward.visible, "Verified Mirpur gate remains cleared")

	start_level(CHE)
	ck(map._city.tooltip_text == "Chennai, India" and map._venue.text == "MA Chidambaram Stadium" and map._matchup.text == "New Zealand vs United Arab Emirates" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +615 coins", "Chennai map, dusk, and reward")
	ck(press("PLAY"), "Chennai launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 162 and m.wickets == 0 and m.balls == 84 and m.flow.chase_target == 174 and m.story.active_participants() == {"striker":"Tim","partner":"Finn","bowler":"Junaid"}, "Chennai exact 12-off-36 checkpoint and dusk scene")
	ck("Tim" in m.match_card.names and "Finn" in m.match_card.names and "Muhammad" in m.match_card.bowl_names, "Chennai display names stay first-name only")
	for k in range(5): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.level.remaining_bowlers.size() == 2 and m.story.bowler_index(114) == 1 and m.story.active_participants().bowler == "Muhammad", "Later forced overs clamp to Muhammad, the last recorded bowler")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[1].b == 30, "The Chennai fallback path charges Muhammad beyond his recorded over")
	await finish(CHE,"loss",162,0,120,43089,"New Zealand reached 175/0 in 15.2 overs and won by ten wickets. Tim finished on 89 not out and Finn on 84 not out.")
	clear_stale_banner()
	await shot("story-121-chennai-forced-loss-844")
	ck(not campaign.is_unlocked(COL) and press("RETRY"), "Chennai forced-over loss is unpaid; retry restarts the chase")
	for r in [1,1,1,1,1,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 168 and m.balls == 90 and m.match_card.bat[0].r == 83 and m.match_card.bat[1].r == 83 and m.story.active_participants() == {"striker":"Finn","partner":"Tim","bowler":"Muhammad"}, "Six singles keep both openers level into the 16th")
	deliver(1)
	ck(m.match_card.bat[1].r == 84 and m.story.active_participants().striker == "Tim", "Finn's single leaves Tim on strike")
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 175 and m.balls == 92 and m.match_card.bat[0].r == 89 and m.match_card.bat[0].six == 1 and m.wickets == 0, "Tim's six at 15.2 seals the ten-wicket win")
	await shot("story-121-chennai-winning-six-844")
	await finish(CHE,"win",175,0,92,43704,"New Zealand reached 175/0 in 15.2 overs and won by ten wickets. Tim finished on 89 not out and Finn on 84 not out.")
	ck(campaign.is_unlocked(COL) and not campaign.is_unlocked(LAU) and press("MAP") and map._chapter == T20 and map._current == CHE and not map._reward.visible, "Chennai pays 615 and opens only Colombo")

	start_level(COL)
	ck(map._city.tooltip_text == "Colombo, Sri Lanka" and map._venue.text == "R Premadasa Stadium" and map._matchup.text == "Zimbabwe vs Sri Lanka" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +620 coins", "Colombo map, dusk, and reward")
	ck(press("PLAY"), "Colombo launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 146 and m.wickets == 2 and m.balls == 96 and m.flow.chase_target == 179 and m.story.active_participants() == {"striker":"Sikandar","partner":"Brian","bowler":"Dilshan"}, "Colombo exact 33-off-24 checkpoint and dusk scene")
	ck("Sikandar" in m.match_card.names and "Brian" in m.match_card.names and "Tony" in m.match_card.names and "Tashinga" in m.match_card.names, "Colombo display names stay first-name only")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.bowler_index(114) == 3 and m.story.active_participants().bowler == "Maheesh", "Colombo reaches the recorded 20th-over bowler")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[3].b == 6, "The Colombo forced path charges Maheesh for the 20th")
	await finish(COL,"loss",146,2,120,43704,"Zimbabwe reached 182/4 in 19.3 overs and won by six wickets. Brian finished on 63 not out and hit the winning four.")
	clear_stale_banner()
	await shot("story-122-colombo-forced-loss-844")
	ck(not campaign.is_unlocked(LAU) and press("RETRY"), "Colombo forced-over loss is unpaid; retry restarts the chase")
	for r in [6,1]: deliver(r)
	deliver(0,"W")
	for r in [1,0,1,4]: deliver(r)
	m.next_ball()
	ck(m.runs == 160 and m.balls == 102 and m.match_card.bat[0].r == 54 and m.match_card.extras.W == 1 and m.story.active_participants() == {"striker":"Sikandar","partner":"Brian","bowler":"Dunith"}, "Brian passes fifty in the 17th with the wide retained")
	for r in [1,1,1,1,1,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 166 and m.balls == 108 and m.story.active_participants() == {"striker":"Brian","partner":"Sikandar","bowler":"Dushan"}, "Six singles close the 18th")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 3 and m.match_card.bat[3].out and m.story.active_participants().striker == "Tashinga", "Sikandar caught at 18.2 in the source path; Tashinga enters")
	deliver(1)
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 4 and m.match_card.bat[4].out and m.story.active_participants().striker == "Tony", "Tashinga caught at 18.5 in the source path; Tony enters")
	deliver(0,"W")
	deliver(1)
	m.next_ball()
	ck(m.runs == 171 and m.balls == 114 and m.story.active_participants() == {"striker":"Tony","partner":"Brian","bowler":"Maheesh"}, "Tony faces the last over after the wide and single")
	deliver(6)
	ck(m.match_card.bat[5].six == 1 and m.runs == 177, "Tony's six starts the last over")
	deliver(1)
	clear_stale_banner()
	deliver(4)
	ck(m.runs == 182 and m.balls == 117 and m.match_card.bat[0].r == 63 and not m.match_card.bat[0].out and m.match_card.bat[0].four == 2, "Brian's four at 19.3 wins it and leaves him 63 not out")
	await shot("story-122-colombo-brian-winning-four-844")
	await finish(COL,"win",182,4,117,44324,"Zimbabwe reached 182/4 in 19.3 overs and won by six wickets. Brian finished on 63 not out and hit the winning four.")
	ck(campaign.is_unlocked(LAU) and press("MAP") and map._chapter == T20 and map._current == COL and not map._reward.visible, "Colombo pays 620 and opens Lauderhill")

	start_level(LAU)
	ck(map._city.tooltip_text == "Lauderhill, FL" and map._venue.text == "Central Broward Regional Park Stadium" and map._matchup.text == "Pakistan vs Ireland" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +625 coins", "Lauderhill daytime map and reward")
	ck(press("PLAY"), "Lauderhill launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 90 and m.wickets == 6 and m.balls == 96 and m.flow.chase_target == 107 and m.story.active_participants() == {"striker":"Abbas","partner":"Babar","bowler":"Gareth"}, "Lauderhill exact 17-off-24 checkpoint and daytime scene")
	ck("Abbas" in m.match_card.names and "Babar" in m.match_card.names and "Shaheen" in m.match_card.names and "Gareth" in m.match_card.bowl_names and "Ben" in m.match_card.bowl_names, "Lauderhill display names stay first-name only")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.level.remaining_bowlers.size() == 3 and m.story.bowler_index(114) == 2 and m.story.active_participants().bowler == "Gareth", "Forced 20th clamps to Gareth, the last recorded bowler")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[2].b == 12, "The Lauderhill fallback path charges Gareth beyond the historical finish")
	await finish(LAU,"loss",90,6,120,44324,"Pakistan reached 111/7 in 18.5 overs and won by three wickets. Shaheen hit two sixes in the last over of the chase.")
	clear_stale_banner()
	await shot("story-123-lauderhill-forced-loss-844")
	ck(press("RETRY"), "Lauderhill forced-over loss is unpaid; retry restarts the chase")
	for r in [0,0,1,1,0,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 93 and m.balls == 102 and m.match_card.bat[7].r == 16 and m.match_card.bat[2].r == 29 and m.story.active_participants() == {"striker":"Abbas","partner":"Babar","bowler":"Ben"}, "Gareth's 17th keeps Abbas on strike")
	for r in [0,1,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[8].appeared and m.story.active_participants().striker == "Shaheen", "Abbas caught at 17.4 in the source path; Shaheen enters")
	deliver(0)
	deliver(0)
	m.next_ball()
	ck(m.runs == 95 and m.balls == 108 and m.story.active_participants() == {"striker":"Babar","partner":"Shaheen","bowler":"Gareth"}, "Ben's 18th closes with Babar facing Gareth")
	deliver(1)
	deliver(6)
	ck(m.runs == 102 and m.match_card.bat[8].six == 1, "Shaheen's first six lands in the 19th")
	deliver(0,"W")
	deliver(1)
	deliver(1)
	ck(m.runs == 105 and m.balls == 112 and m.match_card.extras.W == 1 and m.story.active_participants().striker == "Shaheen", "The wide between Shaheen's sixes is retained")
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 111 and m.balls == 113 and m.match_card.bat[8].r == 13 and m.match_card.bat[8].six == 2, "Shaheen's second six at 18.5 seals the three-wicket win")
	await shot("story-123-lauderhill-winning-six-844")
	await finish(LAU,"win",111,7,113,44949,"Pakistan reached 111/7 in 18.5 overs and won by three wickets. Shaheen hit two sixes in the last over of the chase.")
	ck(press("MAP") and map._chapter == T20 and map._current == LAU and ("T20 49/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Lauderhill pays 625 and returns to Map; T20 49 cleared")
	print("CHASE PATHS 121-123: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
