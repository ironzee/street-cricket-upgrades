extends SceneTree
## T20 regulation paths for Levels 139-141. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const SHJ := "ban-wi-2021-sharjah"
const SEMI := "eng-nz-2016-delhi-semi"
const USA := "usa-can-2024-dallas"
const DALLAS_ONE := "usa-pak-2024-dallas"
const DEL := "sa-zim-2026-delhi"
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

func select_level(id: String, chapter := T20) -> void:
	map._tabs[chapter].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(chapter, {})
	ck(rows.has(id), "Chapter row exists: " + id)
	if rows.has(id): rows[id].pressed.emit()

func start_level(id: String, chapter := T20) -> void:
	select_level(id, chapter)
	ck(map._current == id and not map._action.disabled, "Unlocked tournament challenge: " + id)
	map._action.pressed.emit()
	ck(m.story.level.get("id") == id, "Fixture intro loaded: " + id)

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
	if m.ui.oc_pill:
		m.ui.oc_t = 0.0
		m.ui.oc_pill.hide()
	if m.meta.toast:
		m.meta.toast_q.clear()
		m.meta.toast_busy = false
		m.meta.toast.hide()
		m.meta.toast.position.y = -60.0

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 141 and campaign.level_number(SHJ) == 139 and campaign.level_number(SEMI) == 140 and campaign.level_number(USA) == 141 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 139-141 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 66 and odi_total >= 24 and (campaign.route_length() != 141 or (t20_total == 66 and odi_total == 24)), "Level 141 totals: TOUR 51, T20 66, ODI 24")
	for item in [[SHJ,T20],[SEMI,T20],[USA,T20]]:
		select_level(item[0], item[1])
		ck(map._current == item[0] and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + item[0])
	for n in range(1,139):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 54924 and campaign.is_unlocked(SHJ) and not campaign.is_unlocked(SEMI) and not campaign.is_unlocked(USA), "Level 138 opens only Sharjah")
	select_level(DEL)
	ck(map._current == DEL and not map._action.disabled and campaign.is_cleared(DEL) and not map._reward.visible, "Verified Delhi gate remains cleared")

	start_level(SHJ)
	ck(map._city.tooltip_text == "Sharjah, United Arab Emirates" and map._venue.text == "Sharjah Cricket Stadium" and map._matchup.text == "Bangladesh vs West Indies" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +705 coins", "Sharjah daylight map and reward")
	ck(press("PLAY"), "Sharjah launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 110 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 143 and m.story.active_participants() == {"striker":"Litton","partner":"Mahmudullah","bowler":"Dwayne"}, "Sharjah exact 33-off-24 checkpoint and daylight scene")
	ck("Litton" in m.match_card.names and "Mahmudullah" in m.match_card.names and "Afif" in m.match_card.names and "Dwayne" in m.match_card.bowl_names and "Andre" in m.match_card.bowl_names, "Sharjah display names stay first-name only")
	clear_stale_banner()
	await shot("story-139-sharjah-start-844")
	for r in [0,0,1,0,2,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 113 and m.balls == 102 and m.story.active_participants() == {"striker":"Litton","partner":"Mahmudullah","bowler":"Ravi"}, "Dwayne's 17th closes at 113/4")
	for r in [4,1,1,1]: deliver(r)
	var mah_before_bye: int = m.match_card.bat[5].r
	deliver(1,"B")
	ck(m.match_card.bat[5].r == mah_before_bye and m.story.active_participants().striker == "Litton", "Sharjah's 18th-over bye is team-only and changes strike")
	deliver(0)
	m.next_ball()
	ck(m.runs == 121 and m.balls == 108 and m.match_card.bat[2].r == 43 and m.match_card.bat[5].r == 17 and m.story.active_participants() == {"striker":"Mahmudullah","partner":"Litton","bowler":"Dwayne"}, "Ravi's 18th closes with Mahmudullah facing the 19th")
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 127 and m.match_card.bat[5].r == 23 and m.match_card.bat[5].six == 1, "Mahmudullah's six opens the 19th")
	await shot("story-139-sharjah-mahmudullah-six-844")
	for r in [0,1,1,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.wickets == 5 and m.match_card.bat[2].out and m.match_card.bat[2].r == 44 and m.story.active_participants().striker == "Afif", "Litton is caught on the last ball of the 19th")
	m.match_card.swap()
	ck(m.story.active_participants().striker == "Mahmudullah" and m.story.active_participants().partner == "Afif", "Crossed-ends scorebook restored after Litton's catch")
	m.next_ball()
	ck(m.story.active_participants() == {"striker":"Afif","partner":"Mahmudullah","bowler":"Andre"}, "The end swap leaves Afif facing Andre's last over")
	deliver(2)
	mah_before_bye = m.match_card.bat[5].r
	deliver(1,"B")
	ck(m.match_card.bat[5].r == mah_before_bye and m.match_card.extras.B == 2 and m.story.active_participants().striker == "Mahmudullah", "Sharjah's last-over bye is team-only and changes strike")
	for r in [2,2,2,0]: deliver(r)
	ck(m.runs == 139 and m.balls == 120 and m.match_card.bat[5].r == 31 and not m.match_card.bat[5].out, "Andre defends four off the last ball; Mahmudullah finishes 31 not out")
	await finish(SHJ,"loss",139,5,120,54924,"Bangladesh finished 139/5 in 20 overs. West Indies won by three runs after Andre defended four off the last ball. Mahmudullah finished 31 not out.")
	clear_stale_banner()
	await shot("story-139-sharjah-honest-loss-844")
	ck(not campaign.is_unlocked(SEMI) and press("RETRY"), "Sharjah historical loss is unpaid; retry restarts the chase")
	for r in [6,6,6,6,6]: deliver(r)
	deliver(3)
	await finish(SHJ,"win",143,4,102,55629,"Bangladesh finished 139/5 in 20 overs. West Indies won by three runs after Andre defended four off the last ball. Mahmudullah finished 31 not out.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Sharjah rewrite is explicit and retains West Indies' real three-run win")
	ck(campaign.is_unlocked(SEMI) and not campaign.is_unlocked(USA) and press("MAP") and map._chapter == T20 and map._current == SHJ and not map._reward.visible, "Sharjah alternate pays 705 and opens only Delhi semifinal")

	start_level(SEMI)
	ck(map._city.tooltip_text == "Delhi, India" and map._venue.text == "Feroz Shah Kotla" and map._matchup.text == "England vs New Zealand" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +710 coins", "Delhi semifinal night map and reward")
	ck(press("PLAY"), "Delhi semifinal launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 131 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 154 and m.story.active_participants() == {"striker":"Joe","partner":"Jos","bowler":"Ish"}, "Delhi semifinal exact 23-off-24 checkpoint")
	ck("Joe" in m.match_card.names and "Jos" in m.match_card.names and "Ish" in m.match_card.bowl_names and "Mitchell" in m.match_card.bowl_names, "Delhi semifinal display names stay first-name only")
	clear_stale_banner()
	await shot("story-140-delhi-semi-start-844")
	for r in [4,1,4,6]: deliver(r)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 152 and m.balls == 101 and m.match_card.bat[4].r == 25 and m.match_card.bat[4].six == 2, "Jos's consecutive sixes turn the 17th")
	clear_stale_banner()
	await shot("story-140-delhi-semi-jos-sixes-844")
	deliver(1)
	m.next_ball()
	ck(m.runs == 153 and m.balls == 102 and m.match_card.bat[2].r == 27 and m.match_card.bat[4].r == 26 and m.story.active_participants() == {"striker":"Jos","partner":"Joe","bowler":"Mitchell"}, "Ish's 17th leaves Jos one hit from the final")
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 159 and m.balls == 103 and m.match_card.bat[4].r == 32 and not m.match_card.bat[4].out and m.match_card.bat[2].r == 27 and not m.match_card.bat[2].out, "Jos's third six seals the semifinal: Jos 32 not out, Joe 27 not out")
	await finish(SEMI,"win",159,3,103,56339,"England reached 159/3 in 17.1 overs and won by seven wickets to reach the final. Jos hit three sixes in the closing two overs and finished on 32 not out, with Joe on 27 not out.")
	clear_stale_banner()
	await shot("story-140-delhi-semi-win-844")
	ck(campaign.is_unlocked(USA) and press("MAP") and map._chapter == T20 and map._current == SEMI and not map._reward.visible, "Delhi semifinal historical win pays 710 and opens USA-Dallas")

	start_level(USA)
	ck(map._city.tooltip_text == "Dallas, TX" and map._venue.text == "Grand Prairie Stadium" and map._matchup.text == "United States of America vs Canada" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +715 coins", "USA Dallas night map and reward")
	ck(press("PLAY"), "USA Dallas launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 174 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 195 and m.story.active_participants() == {"striker":"Corey","partner":"Aaron","bowler":"Kaleem"}, "USA Dallas exact 21-off-24 checkpoint")
	ck("Corey" in m.match_card.names and "Aaron" in m.match_card.names and "Kaleem" in m.match_card.bowl_names and "Nikhil" in m.match_card.bowl_names, "USA Dallas display names stay first-name only")
	clear_stale_banner()
	await shot("story-141-usa-dallas-start-844")
	for r in [0,1,1,1,0]: deliver(r)
	var aaron_before_wide: int = m.match_card.bat[3].r
	deliver(2,"W")
	ck(m.match_card.bat[3].r == aaron_before_wide and m.match_card.extras.W == 3 and m.story.active_participants().striker == "Aaron", "Kaleem's three wides add no Aaron run and keep him on strike")
	deliver(1)
	m.next_ball()
	ck(m.runs == 181 and m.balls == 102 and m.match_card.bat[3].r == 78 and m.match_card.bat[4].r == 3 and m.story.active_participants() == {"striker":"Aaron","partner":"Corey","bowler":"Nikhil"}, "Kaleem's 17th leaves Aaron facing Nikhil")
	deliver(4)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 191 and m.balls == 104 and m.match_card.bat[3].r == 88 and m.match_card.bat[3].six == 1, "Aaron's first 18th-over six leaves four to win")
	await shot("story-141-usa-dallas-aaron-six-844")
	deliver(0)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 197 and m.balls == 106 and m.match_card.bat[3].r == 94 and m.match_card.bat[3].b == 40 and not m.match_card.bat[3].out and m.match_card.bat[4].r == 3 and not m.match_card.bat[4].out, "Aaron's winning six finishes him 94 not out off 40")
	await finish(USA,"win",197,3,106,57054,"USA reached 197/3 in 17.4 overs and won by seven wickets. Aaron hit the winning six and finished 94 not out off 40 balls.")
	clear_stale_banner()
	await shot("story-141-usa-dallas-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == USA and ("T20 66/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "USA Dallas pays 715 and returns to Map; T20 66 cleared")
	print("CHASE PATHS 139-141: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
