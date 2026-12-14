extends SceneTree
## T20 regulation paths for Levels 118-120. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const CHE := "nam-usa-2026-chennai"
const KAN := "eng-pak-2026-kandy"
const MIR := "ind-sa-2014-mirpur-semi"
const MEL := "eng-pak-2022-melbourne-final"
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
	ck(campaign.route_length() >= 120 and campaign.level_number(CHE) == 118 and campaign.level_number(KAN) == 119 and campaign.level_number(MIR) == 120, "Stable route numbers 118-120")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 46 and odi_total >= 23 and (campaign.route_length() != 120 or (t20_total == 46 and odi_total == 23)), "Level 120 totals: TOUR 51, T20 46, ODI 23")
	for id in [CHE,KAN,MIR]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,118):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 41274 and campaign.is_unlocked(CHE) and not campaign.is_unlocked(KAN) and not campaign.is_unlocked(MIR), "Level 117 opens only Chennai")
	select_level(MEL)
	ck(map._current == MEL and not map._action.disabled and campaign.is_cleared(MEL) and not map._reward.visible, "Verified Melbourne gate remains cleared")

	start_level(CHE)
	ck(map._city.tooltip_text == "Chennai, India" and map._venue.text == "MA Chidambaram Stadium" and map._matchup.text == "Namibia vs United States of America" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +600 coins", "Chennai map, dusk, and reward")
	ck(press("PLAY"), "Chennai launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 149 and m.wickets == 5 and m.balls == 108 and m.flow.chase_target == 200 and m.story.active_participants() == {"striker":"JJ","partner":"Ruben","bowler":"Shadley"}, "Chennai exact 51-off-12 checkpoint and dusk scene")
	ck("JJ" in m.match_card.names and "Zane" in m.match_card.names and "Shadley" in m.match_card.bowl_names, "Chennai display names stay first-name only")
	ck(m.match_card.bat[5].out and m.match_card.bat[5].appeared and m.match_card.bat[5].r == 18 and m.match_card.bat[5].b == 13 and m.match_card.bat[4].r == 15 and m.match_card.bat[6].appeared and m.wickets == 5, "Zane's retired out is preloaded on the starting card, not simulated")
	for r in [2,2,0]: deliver(r)
	deliver(6)
	ck(m.runs == 159 and m.balls == 112 and m.match_card.bat[4].r == 25 and m.match_card.bat[4].six == 1 and m.story.active_participants().bowler == "Shadley", "JJ's six lands at 18.4 in the source path")
	await shot("story-118-chennai-jj-six-844")
	deliver(1)
	deliver(2)
	m.next_ball()
	ck(m.runs == 162 and m.balls == 114 and m.story.active_participants() == {"striker":"JJ","partner":"Ruben","bowler":"Ali"}, "Ali starts the 20th at 162/5")
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(4)
	ck(m.runs == 168 and m.balls == 118 and m.match_card.bat[4].r == 31 and m.match_card.bat[4].four == 1, "JJ's four at 19.4 takes him to 31")
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[4].out and m.match_card.bat[7].appeared and m.match_card.bat[5].out, "JJ caught at 19.5; Zane remains a preloaded out")
	deliver(0)
	await finish(CHE,"loss",168,6,120,41274,"Namibia finished 168/6 in 20 overs. The United States won by 31 runs.")
	clear_stale_banner()
	await shot("story-118-chennai-honest-loss-844")
	ck(not campaign.is_unlocked(KAN) and press("RETRY"), "Chennai historical loss is unpaid; retry resets the chase")
	for r in [6,6,6,6,6,6]: deliver(r)
	m.next_ball()
	for r in [6,6,4]: deliver(r)
	await finish(CHE,"win",201,5,117,41874,"Namibia finished 168/6 in 20 overs. The United States won by 31 runs.")
	clear_stale_banner()
	await shot("story-118-chennai-alternate-win-844")
	ck(campaign.is_unlocked(KAN) and not campaign.is_unlocked(MIR) and press("MAP") and map._chapter == T20 and map._current == CHE and not map._reward.visible, "Chennai alternate pays 600 and opens only Kandy")

	start_level(KAN)
	ck(map._city.tooltip_text == "Kandy, Sri Lanka" and map._venue.text == "Pallekele International Cricket Stadium" and map._matchup.text == "England vs Pakistan" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +605 coins", "Kandy night map and reward")
	ck(press("PLAY"), "Kandy launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 138 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 165 and m.story.active_participants() == {"striker":"Will","partner":"Harry","bowler":"Shaheen"}, "Kandy exact 27-off-24 checkpoint")
	ck("Will" in m.match_card.names and "Harry" in m.match_card.names and "Jamie" in m.match_card.names and "Jofra" in m.match_card.names, "Kandy display names stay first-name only")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.level.remaining_bowlers.size() == 4 and m.story.bowler_index(114) == 3 and m.story.active_participants().bowler == "Salman", "Forced 20th uses Salman as the engine fallback")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[3].b == 6, "The Kandy fallback path charges the 20th to Salman")
	await finish(KAN,"loss",138,5,120,41874,"England reached 166/8 in 19.1 overs and won by two wickets. Harry made 100 and Jofra hit the winning four.")
	clear_stale_banner()
	await shot("story-119-kandy-forced-loss-844")
	ck(not campaign.is_unlocked(MIR) and press("RETRY"), "Kandy forced-over loss is unpaid; retry restarts the chase")
	for r in [2,4,1]: deliver(r)
	deliver(6)
	ck(m.runs == 151 and m.balls == 100 and m.match_card.bat[2].r == 96 and m.match_card.bat[2].six == 1, "Harry's six moves him to 96")
	deliver(4)
	ck(m.runs == 155 and m.balls == 101 and m.match_card.bat[2].r == 100 and m.match_card.bat[2].four == 1 and m.ui.banner.text == "Harry · 100", "Harry's next four brings up exactly 100")
	await shot("story-119-kandy-harry-hundred-844")
	deliver(0,"",true,"bowled")
	ck(m.wickets == 6 and m.match_card.bat[2].out and m.match_card.figures[0].w == 1 and m.match_card.striker == 7 and m.match_card.partner == 6, "Harry bowled at 16.6 in the source path; Jamie enters")
	m.next_ball()
	ck(m.story.active_participants() == {"striker":"Will","partner":"Jamie","bowler":"Salman"}, "Over change puts Will back on strike for the 18th")
	deliver(0,"W")
	deliver(2)
	deliver(0,"W")
	for r in [0,0,0,0]: deliver(r)
	deliver(1)
	m.next_ball()
	ck(m.runs == 160 and m.balls == 108 and m.match_card.extras.W == 2 and m.match_card.figures[1].b == 6 and m.story.active_participants() == {"striker":"Will","partner":"Jamie","bowler":"Mohammad"}, "Two wides and the single close the 18th at 160/6")
	deliver(0,"",true,"bowled")
	ck(m.wickets == 7 and m.match_card.bat[6].out and m.story.active_participants().striker == "Liam", "Will bowled at 18.1 in the source path; Liam enters")
	deliver(1)
	deliver(0)
	deliver(0)
	deliver(0,"",true,"stumped")
	ck(m.wickets == 8 and m.match_card.bat[7].out and m.story.active_participants().striker == "Jofra", "Jamie stumped at 18.5 in the source path; Jofra enters")
	deliver(1)
	m.next_ball()
	ck(m.runs == 162 and m.balls == 114 and m.story.active_participants() == {"striker":"Jofra","partner":"Liam","bowler":"Salman"}, "Jofra faces the first ball of the 20th")
	deliver(4)
	ck(m.match_card.bat[9].r == 5 and m.match_card.bat[9].four == 1, "Jofra's first scoring shot is the winning four")
	await finish(KAN,"win",166,8,115,42479,"England reached 166/8 in 19.1 overs and won by two wickets. Harry made 100 and Jofra hit the winning four.")
	clear_stale_banner()
	await shot("story-119-kandy-jofra-winning-four-844")
	ck(campaign.is_unlocked(MIR) and press("MAP") and map._chapter == T20 and map._current == KAN and not map._reward.visible, "Kandy pays 605 and opens Mirpur")

	start_level(MIR)
	ck(map._city.tooltip_text == "Mirpur, Bangladesh" and map._venue.text == "Shere Bangla National Stadium" and map._matchup.text == "India vs South Africa" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +610 coins", "Mirpur semifinal map and reward")
	ck(press("PLAY"), "Mirpur launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 133 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 173 and m.story.active_participants() == {"striker":"Suresh","partner":"Virat","bowler":"Wayne"}, "Mirpur exact 40-off-24 checkpoint")
	ck("Suresh" in m.match_card.names and "Virat" in m.match_card.names and "Mahendra" in m.match_card.names and "Dale" in m.match_card.bowl_names and "Wayne" in m.match_card.bowl_names, "Mirpur display names stay first-name only")
	for k in range(3): over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.level.remaining_bowlers.size() == 4 and m.story.bowler_index(114) == 3 and m.story.active_participants().bowler == "Dale", "Forced 20th uses Dale as the engine fallback")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[3].b == 6, "The Mirpur fallback path charges the 20th to Dale")
	await finish(MIR,"loss",133,3,120,42479,"India won the semi-final by six wickets, reaching 176/4 in 19.1 overs. Virat hit the winning four and finished on 72 not out.")
	clear_stale_banner()
	await shot("story-120-mirpur-forced-loss-844")
	ck(press("RETRY"), "Mirpur forced-over loss is unpaid; retry restarts the chase")
	deliver(0)
	deliver(0,"W")
	for r in [6,2,4,4,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 150 and m.balls == 102 and m.match_card.bat[4].r == 16 and m.match_card.extras.W == 1 and m.story.active_participants() == {"striker":"Virat","partner":"Suresh","bowler":"Dale"}, "The 17th produces 17; Suresh has 16 and Virat faces Dale")
	deliver(0,"W")
	for r in [1,1,4,0,2,4]: deliver(r)
	m.next_ball()
	ck(m.runs == 163 and m.balls == 108 and m.match_card.bat[4].r == 17 and m.match_card.bat[2].r == 63 and m.story.active_participants() == {"striker":"Suresh","partner":"Virat","bowler":"Beuran"}, "Dale's 18th closes with Suresh on 17 and strike rotated")
	deliver(4)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 4 and m.match_card.bat[4].out and m.match_card.bat[4].r == 21 and m.story.active_participants().striker == "Mahendra", "Suresh caught at 18.3 in the source path; Mahendra enters")
	m.swap_strike()
	ck(m.story.active_participants() == {"striker":"Virat","partner":"Mahendra","bowler":"Beuran"}, "Crossed ends put Virat, not Mahendra, on strike next")
	deliver(4)
	deliver(1)
	deliver(0)
	m.next_ball()
	ck(m.runs == 172 and m.balls == 114 and m.match_card.bat[5].b == 1 and m.story.active_participants() == {"striker":"Virat","partner":"Mahendra","bowler":"Dale"}, "Mahendra's 19th-over dot is retained; Virat faces Dale")
	deliver(4)
	ck(m.match_card.bat[2].r == 72 and not m.match_card.bat[2].out and m.match_card.bat[2].four == 4, "Virat's winning four takes him to 72 not out")
	await finish(MIR,"win",176,4,115,43089,"India won the semi-final by six wickets, reaching 176/4 in 19.1 overs. Virat hit the winning four and finished on 72 not out.")
	clear_stale_banner()
	await shot("story-120-mirpur-winning-four-844")
	ck(press("MAP") and map._chapter == T20 and map._current == MIR and ("T20 46/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Mirpur pays 610 and returns to Map; T20 46 cleared")
	print("CHASE PATHS 118-120: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
