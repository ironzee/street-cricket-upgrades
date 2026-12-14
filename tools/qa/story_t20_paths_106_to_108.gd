extends SceneTree
## T20 regulation paths for Levels 106-108. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const ABU := "nz-eng-2021-abu-dhabi-semi"
const KOL := "ita-eng-2026-kolkata"
const KAN := "pak-sl-2026-kandy"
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
	var note := dismissal if wicket else ("SIX" if m.contacted and runs == 6 else ("FOUR" if m.contacted and runs == 4 else ("runs" if runs else "dot")))
	m.end_ball(runs, wicket, note)
	m.running_extra = ""

func settle() -> void:
	for i in range(180):
		if m.story.settled: return
		if m.state == m.RESULT and m.story.settle_t > 0.0:
			m.story.settle_t = 1.61 # Skip waiting on the result card animation in automation.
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
	# The injected deliveries skip time that normally lets the previous banner fade.
	if m.ui.banner_tw and m.ui.banner_tw.is_valid(): m.ui.banner_tw.kill()
	m.ui.banner.hide()

func kandy_to_six_off_two() -> void:
	deliver(1)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.balls == 105 and m.wickets == 6 and m.match_card.bat[3].out and m.story.active_participants().striker == "Dunith", "Pavan caught at 17.3; Dunith enters")
	over([1,4,0])
	ck(m.runs == 167 and m.balls == 108 and m.story.active_participants() == {"striker":"Dunith","partner":"Dasun","bowler":"Shadab"}, "Shadab takes the 19th at 167/6")
	deliver(0,"W")
	for r in [1,6,2]: deliver(r)
	deliver(0,"W")
	over([6,1,0])
	ck(m.runs == 185 and m.balls == 114 and m.story.active_participants() == {"striker":"Dasun","partner":"Dunith","bowler":"Shaheen"}, "Dasun faces Shaheen in the 20th with 28 required")
	for r in [4,6,6,6]:
		ck(m.story.active_participants().striker == "Dasun" and m.story.active_participants().bowler == "Shaheen", "Dasun faces Shaheen at %s" % m.over_text(m.balls))
		deliver(r)
	ck(m.runs == 207 and m.wickets == 6 and m.balls == 118 and m.match_card.bat[6].r == 76 and "NEED 6 OFF 2" in m.flow.target_lbl.text, "Dasun on 76; 207/6 at 19.4, six off two")

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 108 and campaign.level_number(ABU) == 106 and campaign.level_number(KOL) == 107 and campaign.level_number(KAN) == 108, "Fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 36 and odi_total >= 21 and (campaign.route_length() != 108 or (t20_total == 36 and odi_total == 21)), "Level 108 totals: TOUR 51, T20 36, ODI 21")
	for id in [ABU,KOL,KAN]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,106):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 34464 and campaign.is_unlocked(ABU) and not campaign.is_unlocked(KOL) and not campaign.is_unlocked(KAN), "Level 105 opens only Abu Dhabi")

	start_level(ABU)
	ck(map._city.tooltip_text == "Abu Dhabi, UAE" and map._venue.text == "Sheikh Zayed Stadium" and map._matchup.text == "New Zealand vs England" and ("T20 33/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +540 coins", "Abu Dhabi semifinal map and reward")
	ck(press("PLAY"), "Abu Dhabi launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 133 and m.wickets == 4 and m.balls == 102 and m.flow.chase_target == 167 and m.story.active_participants() == {"striker":"James","partner":"Daryl","bowler":"Adil"}, "Abu Dhabi exact checkpoint")
	over([0,0,0,0,0,0])
	over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.level.remaining_bowlers.size() == 2 and m.story.bowler_index(114) == 1 and m.story.active_participants().bowler == "Chris", "Forced 20th uses the engine fallback, not a third historical bowler")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[0].b == 6 and m.match_card.figures[1].b == 12, "Only the fallback path scores twelve balls to Chris")
	await finish(ABU,"loss",133,4,120,34464,"New Zealand finished 167/5 in 19 overs")
	ck(not campaign.is_unlocked(KOL) and press("RETRY"), "Abu Dhabi loss does not pay or open Kolkata")
	for r in [0,6,1,6,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.balls == 108 and m.match_card.bat[5].out and m.story.active_participants().striker == "Mitchell", "James caught on the sixth ball; Mitchell enters")
	m.next_ball()
	ck(m.runs == 147 and m.wickets == 5 and m.story.active_participants() == {"striker":"Daryl","partner":"Mitchell","bowler":"Chris"}, "Daryl faces Chris in the 19th at 147/5")
	for r in [2,6,6,1,1,4]: deliver(r)
	ck(m.match_card.bat[1].r == 72 and not m.match_card.bat[1].out and m.match_card.figures[1].b == 6, "Daryl ends on 72 not out after the winning four; no historical 20th")
	await finish(ABU,"win",167,5,114,35004,"New Zealand finished 167/5 in 19 overs and won the semi-final by five wickets")
	clear_stale_banner()
	await shot("story-106-abu-dhabi-win-844")
	ck(campaign.is_unlocked(KOL) and not campaign.is_unlocked(KAN) and press("MAP") and map._chapter == T20 and map._current == ABU and not map._reward.visible, "Abu Dhabi pays 540 and opens only Kolkata")

	start_level(KOL)
	ck(map._city.tooltip_text == "Kolkata, India" and map._venue.text == "Eden Gardens" and map._matchup.text == "Italy vs England" and map._reward.text == "First clear: +545 coins", "Kolkata map and reward")
	ck(press("PLAY"), "Kolkata launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 139 and m.wickets == 7 and m.balls == 96 and m.flow.chase_target == 203 and m.story.active_participants() == {"striker":"Jaspreet","partner":"Grant","bowler":"Jofra"}, "Kolkata exact four-over checkpoint")
	over([0,1,6,0,0,6])
	ck(m.runs == 152 and m.balls == 102 and m.story.active_participants().bowler == "Adil", "Adil takes the 18th at 152")
	over([1,1,6,1,6,6])
	ck(m.runs == 173 and m.balls == 108 and m.story.active_participants().bowler == "Sam" and m.match_card.bat[5].six == 4, "Grant hits four sixes from the checkpoint; a fifth occurred before it")
	deliver(0,"W")
	for r in [1,0,1]: deliver(r)
	deliver(0,"W")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.runs == 178 and m.balls == 113 and m.match_card.bat[5].r == 45 and m.match_card.bat[5].out and m.story.active_participants().striker == "Crishan", "Grant caught for 45; Crishan enters")
	over([0])
	ck(m.balls == 114 and m.story.active_participants() == {"striker":"Jaspreet","partner":"Crishan","bowler":"Jamie"}, "Jamie takes the final over at 178")
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.balls == 116 and m.wickets == 9 and m.story.active_participants().striker == "Ali", "Jaspreet caught at 19.2; Ali enters")
	for r in [0,0,0]: deliver(r)
	deliver(0,"",true,"bowled")
	ck(m.balls == 120 and m.wickets == 10 and m.match_card.bat[10].out, "Ali bowled at 19.6")
	await finish(KOL,"loss",178,10,120,35004,"England won by 24 runs despite Grant hitting five sixes")
	clear_stale_banner()
	await shot("story-107-kolkata-loss-844")
	ck(not campaign.is_unlocked(KAN) and press("RETRY"), "Kolkata loss does not pay or open Kandy")
	over([6,6,6,6,6,6])
	for r in [6,6,6,6,4]: deliver(r)
	await finish(KOL,"win",203,7,107,35549,"Italy finished 178 all out in 20 overs. England won by 24 runs")
	ck(campaign.is_unlocked(KAN) and press("MAP") and map._chapter == T20 and map._current == KOL and not map._reward.visible, "Kolkata pays 545 only after the alternate clear")

	start_level(KAN)
	ck(map._city.tooltip_text == "Kandy, Sri Lanka" and map._venue.text == "Pallekele International Cricket Stadium" and map._matchup.text == "Sri Lanka vs Pakistan" and map._reward.text == "First clear: +550 coins", "Kandy maps to Pallekele with the correct reward")
	ck(press("PLAY"), "Kandy launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 161 and m.wickets == 5 and m.balls == 102 and m.flow.chase_target == 213 and m.story.active_participants() == {"striker":"Dasun","partner":"Pavan","bowler":"Shaheen"}, "Kandy exact checkpoint")
	kandy_to_six_off_two()
	clear_stale_banner()
	await shot("story-108-kandy-six-off-two-844")
	deliver(0)
	deliver(0)
	await finish(KAN,"loss",207,6,120,35549,"Pakistan won by five runs despite Dasun hitting 4, 6, 6 and 6")
	clear_stale_banner()
	await shot("story-108-kandy-loss-844")
	ck(press("RETRY"), "Kandy loss does not pay; retry returns to the checkpoint")
	kandy_to_six_off_two()
	deliver(6)
	await finish(KAN,"win",213,6,119,36099,"Sri Lanka finished 207/6 in 20 overs. Pakistan won by five runs")
	clear_stale_banner()
	await shot("story-108-kandy-alternate-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == KAN and ("T20 36/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Kandy pays 550 and returns to the map; T20 36 cleared")
	print("T20 PATHS 106-108: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
