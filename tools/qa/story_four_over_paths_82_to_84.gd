extends SceneTree
## Cross-format route for Levels 82-84. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const GRO := "aus-sco-2024-gros-islet"
const CHE := "wi-sl-2019-chester-le-street"
const KIN := "nep-ban-2024-kingstown"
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
	ck(campaign.route_length() >= 84 and campaign.level_number(GRO) == 82 and campaign.level_number(CHE) == 83 and campaign.level_number(KIN) == 84, "The new fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 19 and odi_total >= 14 and (campaign.route_length() != 84 or (t20_total == 19 and odi_total == 14)), "Level 84 chapter denominators are 51, 19 and 14")
	for id in [GRO, CHE, KIN]:
		select_level(ODI if id == CHE else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides its payout: " + id)
	for n in range(1, 82):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 22863 and not campaign.is_unlocked(CHE), "Saved Level 81 progression opens only Gros Islet")

	select_level(T20,GRO)
	var venue := "Daren Sammy National Cricket Stadium"
	var city := "Gros Islet, Saint Lucia"
	var fixture_row: Button = map._cup_rows[T20][GRO]
	ck(map._venue.text == venue and map._city.text == city and venue + ", " + city in fixture_row.tooltip_text, "Full city and venue in selected map card and list tooltip")
	ck(("T20 17/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +435 coins", "Gros Islet shows the real first-clear reward and chapter count")
	var scroller: Node = fixture_row.get_parent()
	while scroller != null and not (scroller is ScrollContainer): scroller = scroller.get_parent()
	if scroller != null: scroller.ensure_control_visible(fixture_row)
	await shot("story-82-gros-islet-map-844")
	ck(not map._action.disabled, "Level 82 start enabled")
	map._action.pressed.emit()
	ck(m.story.level.get("id") == GRO and venue + ", " + city in m.story.card_sub.text and "36 off 24 to win" in m.story.card_body.text, "Intro preserves full venue, city and four-over chase")
	await shot("story-82-gros-islet-intro-844")
	ck(press("PLAY"), "Gros Islet launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 145 and m.wickets == 4 and m.balls == 96 and m.TOTAL_BALLS - m.balls == 24 and m.flow.chase_target == 181 and m.story.active_participants() == {"striker":"Tim","partner":"Marcus","bowler":"Mark"} and m.match_card.bat[4].r == 51, "16-over checkpoint has 24 legal balls and Marcus on 51")
	deliver(0)
	deliver(0,"W")
	for r in [1,0,4,4]: deliver(r)
	deliver(0,"",true)
	m.next_ball()
	ck(m.runs == 155 and m.balls == 102 and m.wickets == 5 and m.story.active_participants() == {"striker":"Tim","partner":"Matthew","bowler":"Brad"}, "Marcus falls, Matthew enters and Brad takes the 18th")
	for r in [0,4]: deliver(r)
	deliver(4,"LB")
	over([4,1,0])
	ck(m.runs == 168 and m.balls == 108 and m.match_card.extras.LB == 4 and m.story.active_participants().bowler == "Safyaan", "Legal leg-bye boundary and Safyaan takes the 19th")
	for r in [1,2,0,1,2]: deliver(r)
	deliver(0,"W")
	over([1])
	ck(m.runs == 176 and m.balls == 114 and m.match_card.extras.W == 2 and m.story.active_participants().bowler == "Brad", "Second wide does not consume a ball, Brad returns for the fourth over")
	for r in [1,1,3]: deliver(r)
	await finish(GRO,"win",181,5,117,23298,"Australia finished 186/5 in 19.4 overs")
	await shot("story-82-gros-islet-win-844")
	ck(campaign.is_unlocked(CHE) and not campaign.is_unlocked(KIN) and press("MAP") and map._chapter == T20 and map._current == GRO and not map._reward.visible and m.TOTAL_BALLS != 120, "Gros Islet pays 435 and opens only Chester-le-Street")

	start_level(ODI,CHE)
	ck(("ODI 13/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +440 coins", "Chester-le-Street shows the real first-clear reward and chapter count")
	ck(press("PLAY"), "Chester-le-Street launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 308 and m.wickets == 7 and m.balls == 282 and m.flow.chase_target == 339 and m.story.active_participants() == {"striker":"Nicholas","partner":"Sheldon","bowler":"Angelo"} and m.match_card.bat[4].r == 118, "ODI loads the sourced checkpoint with Nicholas on 118")
	deliver(0,"",true)
	ck(m.wickets == 8 and m.story.active_participants().striker == "Oshane", "Angelo removes Nicholas and Oshane comes in")
	over([0,0,1,2,0])
	ck(m.runs == 311 and m.balls == 288 and m.story.active_participants().bowler == "Lasith", "Lasith takes the 49th")
	for r in [0,0]: deliver(r)
	deliver(0,"",true)
	ck(m.wickets == 9 and m.story.active_participants().striker == "Shannon", "Shannon comes in at nine down")
	over([0,0,1])
	ck(m.runs == 312 and m.balls == 294 and m.story.active_participants().bowler == "Angelo", "Angelo returns for the 50th")
	for r in [0,0,1,1,1,0]: deliver(r)
	await finish(CHE,"loss",315,9,300,23298,"Sri Lanka won by 23 runs. Nicholas made 118.")
	ck(not campaign.is_unlocked(KIN) and press("RETRY"), "Real-score loss does not pay or unlock Kingstown")
	over([6,6,6,0,0,0])
	for r in [6,6,1]: deliver(r)
	await finish(CHE,"win",339,7,291,23738,"Sri Lanka won by 23 runs. Nicholas made 118.")
	await shot("story-83-chester-le-street-win-844")
	ck(campaign.is_unlocked(KIN) and press("MAP") and map._chapter == ODI and map._current == CHE and not map._reward.visible and m.TOTAL_BALLS != 300, "Chester-le-Street pays 440, opens Kingstown and restores normal rules")

	start_level(T20,KIN)
	ck(("T20 18/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +445 coins", "Kingstown shows the real first-clear reward and chapter count")
	ck(press("PLAY"), "Kingstown launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 78 and m.wickets == 6 and m.balls == 102 and m.flow.chase_target == 107 and m.story.active_participants() == {"striker":"Dipendra","partner":"Gulsan","bowler":"Taskin"}, "Kingstown restores the 120-ball T20 cap and exact checkpoint")
	for r in [6,0,1,0]: deliver(r)
	deliver(0,"",true)
	ck(m.wickets == 7 and m.story.active_participants().striker == "Sompal", "Sompal replaces Gulsan")
	over([0])
	ck(m.runs == 85 and m.balls == 108 and m.story.active_participants().bowler == "Mustafizur", "Mustafizur takes the 19th at 85")
	for r in range(5): deliver(0)
	deliver(0,"",true)
	m.next_ball()
	ck(m.wickets == 8 and m.balls == 114 and m.story.active_participants() == {"striker":"Sompal","partner":"Sandeep","bowler":"Shakib"}, "Sandeep enters and Shakib takes the 20th")
	deliver(0,"",true)
	ck(m.wickets == 9 and m.story.active_participants().striker == "Abinash", "Abinash enters at nine down")
	deliver(0,"",true)
	await finish(KIN,"loss",85,10,116,23738,"Bangladesh won by 21 runs")
	ck(press("RETRY"), "Kingstown retries after the two wickets in successive balls")
	over([6,6,6,0,0,0])
	for r in [6,4,1]: deliver(r)
	await finish(KIN,"win",107,6,111,24183,"Bangladesh won by 21 runs")
	await shot("story-84-kingstown-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == KIN and ("T20 19/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Kingstown pays 445, hides its paid reward and restores normal rules")
	print("FOUR-OVER PATHS 82-84: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
