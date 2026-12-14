extends SceneTree
## T20 and ODI regulation paths for Levels 112-114. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const MIR := "sl-ind-2014-mirpur-final"
const OVA := "aus-ind-2019-london-oval"
const AMA := "ban-sco-2021-al-amarat"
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
	var chapter := ODI if id == OVA else T20
	map._tabs[chapter].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(chapter, {})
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

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 114 and campaign.level_number(MIR) == 112 and campaign.level_number(OVA) == 113 and campaign.level_number(AMA) == 114, "Stable route numbers 112–114")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 40 and odi_total >= 23 and (campaign.route_length() != 114 or (t20_total == 40 and odi_total == 23)), "Level 114 totals: TOUR 51, T20 40, ODI 23")
	for id in [MIR,OVA,AMA]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,112):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 37779 and campaign.is_unlocked(MIR) and not campaign.is_unlocked(OVA) and not campaign.is_unlocked(AMA), "Level 111 opens only Mirpur")

	start_level(MIR)
	ck(map._city.tooltip_text == "Mirpur, Bangladesh" and map._venue.text == "Shere Bangla National Stadium" and map._matchup.text == "Sri Lanka vs India" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +570 coins", "Mirpur final map and reward")
	ck(press("PLAY"), "Mirpur launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 104 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 131 and m.story.active_participants() == {"striker":"Kumar","partner":"Thisara","bowler":"Amit"}, "Mirpur exact 27-off-24 checkpoint")
	over([0,0,0,0,0,0])
	over([0,0,0,0,0,0])
	ck(m.balls == 108 and m.story.level.remaining_bowlers.size() == 2 and m.story.bowler_index(108) == 1 and m.story.active_participants().bowler == "Ravichandran", "Forced 19th uses Ravichandran only as the fallback")
	over([0,0,0,0,0,0])
	ck(m.balls == 114 and m.story.bowler_index(114) == 1 and m.story.active_participants().bowler == "Ravichandran", "Forced 20th uses the same fallback")
	over([0,0,0,0,0,0])
	ck(m.match_card.figures[0].b == 6 and m.match_card.figures[1].b == 18, "Only the forced path charges 18 legal balls to Ravichandran")
	await finish(MIR,"loss",104,4,120,37779,"Sri Lanka won the final by six wickets")
	ck(not campaign.is_unlocked(OVA) and press("RETRY"), "Forced-over loss is unpaid; retry resets Mirpur")
	for r in [4,1,6,2]: deliver(r)
	deliver(1,"LB")
	over([1])
	ck(m.runs == 119 and m.balls == 102 and m.story.active_participants() == {"striker":"Kumar","partner":"Thisara","bowler":"Ravichandran"}, "Ravichandran's historical 18th starts at 119/4")
	for r in [4,4,0,1]: deliver(r)
	ck(m.runs == 128 and m.balls == 106 and m.match_card.bat[3].r == 52 and not m.match_card.bat[3].out and m.story.active_participants().striker == "Thisara", "Kumar on 52 not out; Thisara faces the winning ball")
	deliver(6)
	ck(m.match_card.bat[5].six == 2 and m.match_card.figures[1].b == 5, "Winning six is credited; no further historical over")
	await finish(MIR,"win",134,4,107,38349,"Kumar finished on 52 not out and Thisara hit the winning six")
	clear_stale_banner()
	await shot("story-112-mirpur-title-win-844")
	ck(campaign.is_unlocked(OVA) and not campaign.is_unlocked(AMA) and press("MAP") and map._chapter == T20 and map._current == MIR and not map._reward.visible, "Mirpur pays 570 and opens only The Oval")

	start_level(OVA)
	ck(map._city.tooltip_text == "London, England" and map._venue.text == "The Oval" and map._matchup.text == "Australia vs India" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +575 coins", "The Oval daylight map and reward")
	ck(press("PLAY"), "The Oval launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 291 and m.wickets == 7 and m.balls == 276 and m.flow.chase_target == 353 and m.story.active_participants() == {"striker":"Alex","partner":"Pat","bowler":"Jasprit"}, "The Oval exact 62-off-24 ODI checkpoint")
	for r in [1,4,2,1,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.match_card.bat[8].out and m.story.active_participants().striker == "Mitch", "Pat caught and Mitch enters")
	m.next_ball()
	over([4,1,0,1,1,2])
	ck(m.runs == 309 and m.balls == 288 and m.story.active_participants() == {"striker":"Alex","partner":"Mitch","bowler":"Jasprit"}, "Jasprit starts the 49th at 309/8")
	for r in [0,0,0]: deliver(r)
	var alex_before: int = m.match_card.bat[6].r
	var jasprit_before: int = m.match_card.figures[2].r
	deliver(2,"B")
	ck(m.runs == 311 and m.balls == 292 and m.match_card.extras.B == 2 and m.match_card.bat[6].r == alex_before and m.match_card.figures[2].r == jasprit_before, "The two byes count to the total and legal balls only, not batter or bowler runs")
	over([0,1])
	ck(m.runs == 312 and m.balls == 294 and m.story.active_participants() == {"striker":"Alex","partner":"Mitch","bowler":"Bhuvneshwar"}, "Bhuvneshwar starts the 50th at 312/8")
	# Inject the adjudicated return: one completed run, Mitch out at the non-striker's end.
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.running_extra = ""
	m.contacted = true
	m.match_card.delivery_striker = m.match_card.striker
	m.pickup = {"completed":1,"end":-1.0}
	m.finish_field_return(true,"run out (wicket broken)")
	ck(m.runs == 313 and m.balls == 295 and m.wickets == 9 and m.match_card.bat[9].out and not m.match_card.bat[6].out and m.match_card.bat[6].r == alex_before + 2 and m.match_card.figures[3].w == 0, "Mitch is run out at 49.1 with one credited to Alex, not a wicket to Bhuvneshwar")
	m.swap_strike() # Apply the recorded ends for 49.2 after the attempted second run.
	ck(m.story.active_participants().striker == "Alex" and m.story.active_participants().partner == "Adam", "Alex faces 49.2 with Adam at the other end")
	clear_stale_banner()
	await shot("story-113-oval-after-run-out-844")
	for r in [1,0,1,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.balls == 300 and m.match_card.bat[10].out and m.match_card.figures[3].w == 1 and m.match_card.bat[6].r == 55 and not m.match_card.bat[6].out, "Adam caught at 49.6, Bhuvneshwar's only wicket of the over; Alex 55 not out")
	await finish(OVA,"loss",316,10,300,38349,"India won by 36 runs. Alex finished on 55 not out")
	clear_stale_banner()
	await shot("story-113-oval-loss-844")
	ck(not campaign.is_unlocked(AMA) and press("RETRY"), "The Oval loss is unpaid and does not open Al Amarat")
	over([6,6,6,6,6,6])
	for r in [6,6,6,6,2]: deliver(r)
	await finish(OVA,"win",353,7,287,38924,"Australia finished 316 all out in 50 overs. India won by 36 runs")
	ck(campaign.is_unlocked(AMA) and press("MAP") and map._chapter == ODI and map._current == OVA and not map._reward.visible and m.TOTAL_BALLS != 300, "The Oval pays 575 on alternate clear and restores ordinary rules")

	start_level(AMA)
	ck(map._city.tooltip_text == "Al Amarat, Oman" and map._venue.text == "Al Amerat Cricket Ground" and map._matchup.text == "Bangladesh vs Scotland" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +580 coins", "Al Amarat night map and reward")
	ck(press("PLAY"), "Al Amarat launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 92 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 141 and m.story.active_participants() == {"striker":"Mahmudullah","partner":"Afif","bowler":"Josh"}, "Al Amarat exact 49-off-24 T20 checkpoint")
	over([1,4,1,1,1,4])
	ck(m.runs == 104 and m.balls == 102 and m.story.active_participants().bowler == "Mark", "Mark starts the 18th at 104/4")
	for r in [1,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.match_card.bat[5].out and m.story.active_participants().striker == "Nurul", "Afif caught; Nurul enters")
	m.swap_strike() # The 2021 sequence records crossed ends after the catch.
	over([1,0,2])
	ck(m.runs == 109 and m.balls == 108 and m.story.active_participants() == {"striker":"Mahmudullah","partner":"Nurul","bowler":"Brad"}, "Brad starts the 19th at 109/5")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.match_card.bat[6].out and m.story.active_participants().striker == "Mahedi", "Nurul caught; Mahedi enters")
	m.swap_strike() # Record Mahmudullah facing the next ball.
	for r in [6,0]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.match_card.bat[4].out and m.story.active_participants().striker == "Mohammad", "Mahmudullah caught; Mohammad enters")
	m.swap_strike() # Mahedi faced the last ball of the 19th.
	over([1])
	ck(m.runs == 117 and m.balls == 114 and m.story.active_participants() == {"striker":"Mahedi","partner":"Mohammad","bowler":"Safyaan"}, "Safyaan starts the 20th at 117/7")
	for r in [1,4,1]: deliver(r)
	ck(m.story.active_participants().striker == "Mahedi", "Mahedi faces for the two late boundaries")
	deliver(6)
	deliver(4)
	ck(m.runs == 133 and m.balls == 119 and m.match_card.bat[7].six == 1 and m.match_card.bat[7].four == 1, "Mahedi hits six at 19.4 and four at 19.5, leaving eight off one")
	deliver(1)
	await finish(AMA,"loss",134,7,120,38924,"Bangladesh finished 134/7 in 20 overs. Scotland won by six runs")
	clear_stale_banner()
	await shot("story-114-al-amarat-loss-844")
	ck(press("RETRY"), "Al Amarat loss unpaid; retry resets the checkpoint")
	over([6,6,6,6,6,6])
	for r in [6,6,1]: deliver(r)
	await finish(AMA,"win",141,4,105,39504,"Bangladesh finished 134/7 in 20 overs. Scotland won by six runs")
	clear_stale_banner()
	await shot("story-114-al-amarat-alternate-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == AMA and ("T20 40/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Al Amarat pays 580 and returns to Map; T20 40 cleared")
	print("CHASE PATHS 112-114: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
