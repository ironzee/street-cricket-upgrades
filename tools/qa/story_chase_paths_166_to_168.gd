extends SceneTree
## T20 regulation paths for Levels 166-168. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const NOT := "sa-pak-2009-nottingham"
const BAN := "ban-sl-2024-dallas"
const WI := "wi-eng-2016-mumbai"
const SHJ := "nam-ire-2021-sharjah"
const DALLAS_ONE := "usa-pak-2024-dallas"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
var m: Node
var map: Control
var campaign: RefCounted
var failures := 0
var have_shot_camera := false
var shot_camera_transform := Transform3D.IDENTITY
var shot_camera_fov := 0.0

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
		if not have_shot_camera:
			shot_camera_transform = m.cam.global_transform
			shot_camera_fov = m.cam.fov
			have_shot_camera = true
		else:
			var pos: Vector3 = shot_camera_transform.origin
			var look: Vector3 = pos - shot_camera_transform.basis.z
			m.cam_rig.cine_t = 1.0
			m.cam_rig.cine_pos = pos
			m.cam_rig.cine_look = look
			m.cam_rig.hold_t = 0.0
			m.cam_rig.big_track = 0.0
			m.cam_rig.track_batters = false
			m.cam_rig.entry_track = false
			m.cam_rig.skippable = false
			m.cam_rig.pos = pos
			m.cam_rig.look = look
			m.cam_rig.fov = shot_camera_fov
			m.cam.global_transform = shot_camera_transform
			m.cam.fov = shot_camera_fov
		for i in range(2): await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))

func deliver(runs: int, extra := "", wicket := false, dismissal := "wicket") -> void:
	m.cur_wide = extra == "W"
	m.running_extra = extra
	m.cur_noball = extra == "NB"
	m.trial_live = false
	m.contacted = (runs in [4,6] and extra.is_empty()) or (extra == "NB" and runs > 0)
	m.runs_started = runs in [1, 2, 3]
	m.match_card.delivery_striker = m.match_card.striker
	var note := dismissal if wicket else ("SIX" if m.contacted and runs == 6 else ("FOUR" if m.contacted and runs == 4 else ("runs" if runs else "dot")))
	m.end_ball(runs, wicket, note)
	m.running_extra = ""

func over(sequence: Array) -> void:
	for runs in sequence: deliver(runs)
	m.next_ball()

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
	ck(campaign.route_length() >= 168 and campaign.level_number(NOT) == 166 and campaign.level_number(BAN) == 167 and campaign.level_number(WI) == 168 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 166-168 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 92 and odi_total >= 25 and (campaign.route_length() != 168 or (t20_total == 92 and odi_total == 25)), "Level 168 totals: TOUR 51, T20 92, ODI 25")
	for id in [NOT,BAN,WI]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,166):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 75714 and campaign.is_unlocked(NOT) and not campaign.is_unlocked(BAN) and not campaign.is_unlocked(WI), "Level 165 opens only Nottingham")
	select_level(SHJ)
	ck(map._current == SHJ and not map._action.disabled and campaign.is_cleared(SHJ) and not map._reward.visible, "Verified Sharjah gate remains cleared")

	start_level(NOT)
	ck(map._city.tooltip_text == "Nottingham, England" and map._venue.text == "Trent Bridge" and map._matchup.text == "South Africa vs Pakistan" and map._lighting.text == "Rooftop lighting: Golden hour" and map._reward.text == "First clear: +840 coins", "Nottingham golden-hour map and reward")
	ck(press("PLAY"), "Nottingham launches")
	ck(m.tod_name == "golden" and m.TOTAL_BALLS == 120 and m.runs == 105 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 150 and m.story.active_participants() == {"striker":"JP","partner":"Jacques","bowler":"Umar"}, "Nottingham exact 45-off-24 checkpoint and golden-hour scene")
	ck(m.match_card.names[4] == "JP" and m.match_card.names[0] == "Jacques" and m.story.level.bowling_xi[8] == "Umar" and m.story.level.bowling_xi[10] == "Mohammad", "Nottingham keeps JP, Jacques, Umar and Mohammad exact")
	clear_stale_banner()
	await shot("story-166-nottingham-start-844")
	deliver(0)
	deliver(1,"LB")
	deliver(1)
	deliver(1)
	deliver(2)
	deliver(1)
	m.next_ball()
	ck(m.runs == 111 and m.balls == 102 and m.match_card.extras.LB == 1 and m.match_card.bat[4].r == 21 and m.match_card.bat[0].r == 64 and m.story.active_participants() == {"striker":"Jacques","partner":"JP","bowler":"Saeed"}, "Umar's 17th keeps the leg bye team-only")
	deliver(0,"",true,"caught")
	ck(m.wickets == 4 and m.match_card.bat[0].out and m.match_card.bat[0].r == 64, "Saeed removes Jacques with the first ball of the 18th")
	m.swap_strike()
	deliver(1)
	deliver(1,"LB")
	deliver(4)
	ck(m.runs == 117 and m.balls == 106 and m.match_card.bat[4].r == 26 and m.match_card.bat[4].four == 1, "JP's four answers Saeed in the 18th")
	clear_stale_banner()
	await shot("story-166-nottingham-jp-four-844")
	deliver(4,"LB")
	deliver(0)
	m.next_ball()
	ck(m.runs == 121 and m.balls == 108 and m.match_card.extras.LB == 6 and m.match_card.bat[4].r == 26 and m.match_card.bat[5].r == 0 and m.story.active_participants() == {"striker":"Albie","partner":"JP","bowler":"Umar"}, "Saeed's 18th keeps all five leg byes team-only")
	deliver(1)
	deliver(1)
	deliver(1,"LB")
	deliver(1)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 127 and m.balls == 114 and m.match_card.extras.LB == 7 and m.match_card.bat[4].r == 29 and m.match_card.bat[5].r == 2 and m.story.active_participants() == {"striker":"JP","partner":"Albie","bowler":"Mohammad"}, "Umar's 19th leaves JP facing Mohammad")
	deliver(0)
	deliver(6)
	ck(m.runs == 133 and m.balls == 116 and m.match_card.bat[4].r == 35 and m.match_card.bat[4].six == 1, "JP's six answers Mohammad in the 20th")
	m.match_card.striker = 5
	m.match_card.partner = 4
	m.match_card.delivery_striker = 4
	m.last_return = {"end": 0.0}
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.contacted = false
	m.runs_started = false
	m.end_ball(1, true, "run out")
	m.match_card.swap()
	ck(m.wickets == 5 and m.match_card.bat[5].out and m.match_card.bat[5].r == 2 and m.match_card.bat[4].r == 36 and m.story.active_participants() == {"striker":"JP","partner":"Mark","bowler":"Mohammad"}, "Albie's run out keeps JP on strike with Mark new")
	deliver(2)
	deliver(4)
	deliver(2)
	ck(m.runs == 142 and m.balls == 120 and m.match_card.bat[4].r == 44 and not m.match_card.bat[4].out and m.match_card.bat[6].r == 0 and not m.match_card.bat[6].out, "Mohammad's 20th closes South Africa 142/5 with JP 44 not out")
	await finish(NOT,"loss",142,5,120,75714,"South Africa finished 142/5 in 20 overs. Pakistan won by seven runs and reached the final after Saeed removed Jacques with the first ball of the 18th over.")
	clear_stale_banner()
	await shot("story-166-nottingham-honest-loss-844")
	ck(not campaign.is_unlocked(BAN) and press("RETRY"), "Nottingham historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(6)
	deliver(6)
	await finish(NOT,"win",153,3,104,76554,"South Africa finished 142/5 in 20 overs. Pakistan won by seven runs and reached the final after Saeed removed Jacques with the first ball of the 18th over.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Nottingham rewrite is explicit and retains Pakistan's real seven-run win")
	ck(campaign.is_unlocked(BAN) and not campaign.is_unlocked(WI) and press("MAP") and map._chapter == T20 and map._current == NOT and not map._reward.visible, "Nottingham alternate pays 840 and opens only Dallas")

	start_level(BAN)
	ck(map._city.tooltip_text == "Dallas, United States" and map._venue.text == "Grand Prairie Stadium" and map._matchup.text == "Bangladesh vs Sri Lanka" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +845 coins", "Dallas night map and reward")
	ck(press("PLAY"), "Dallas launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 108 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 125 and m.story.active_participants() == {"striker":"Mahmudullah","partner":"Shakib","bowler":"Matheesha"}, "Dallas exact 17-off-24 checkpoint and night scene")
	ck(m.match_card.names[6] == "Mahmudullah" and m.match_card.names[5] == "Shakib" and m.story.level.bowling_xi[9] == "Matheesha" and m.story.level.bowling_xi[7] == "Dasun", "Dallas keeps Mahmudullah, Shakib, Matheesha and Dasun exact")
	clear_stale_banner()
	await shot("story-167-dallas-start-844")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[5].out and m.match_card.bat[5].r == 8, "Matheesha removes Shakib in the 17th")
	deliver(1)
	deliver(0)
	deliver(1)
	deliver(0)
	m.next_ball()
	ck(m.runs == 111 and m.balls == 102 and m.match_card.bat[6].r == 6 and m.match_card.bat[7].r == 1 and m.story.active_participants() == {"striker":"Mahmudullah","partner":"Rishad","bowler":"Nuwan"}, "Matheesha's 17th leaves Mahmudullah facing Nuwan")
	deliver(0)
	deliver(1)
	deliver(0,"W")
	deliver(0,"",true,"bowled")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 1, "Nuwan bowls Rishad in the 18th")
	deliver(0,"",true,"lbw")
	ck(m.wickets == 8 and m.match_card.bat[8].out and m.match_card.bat[8].r == 0, "Nuwan traps Taskin first ball")
	deliver(0,"W")
	deliver(0)
	deliver(0)
	m.next_ball()
	ck(m.runs == 114 and m.balls == 108 and m.match_card.extras.W == 2 and m.match_card.bat[6].r == 7 and m.match_card.bat[9].r == 0 and m.story.active_participants() == {"striker":"Mahmudullah","partner":"Tanzim","bowler":"Dasun"}, "Nuwan's two wides stay team-only; Mahmudullah faces Dasun")
	deliver(6)
	ck(m.runs == 120 and m.balls == 109 and m.match_card.bat[6].r == 13 and m.match_card.bat[6].six == 1, "Mahmudullah's six opens the 19th")
	clear_stale_banner()
	await shot("story-167-dallas-mahmudullah-six-844")
	deliver(1)
	deliver(0)
	deliver(1)
	deliver(0)
	deliver(0,"W")
	deliver(2)
	ck(m.runs == 125 and m.balls == 114 and m.match_card.extras.W == 3 and m.match_card.bat[6].r == 16 and not m.match_card.bat[6].out and m.match_card.bat[9].r == 1 and not m.match_card.bat[9].out, "Mahmudullah's winning two beats Sri Lanka in the 19th")
	await finish(BAN,"win",125,8,114,77399,"Bangladesh reached 125/8 in 19 overs and won by two wickets. Mahmudullah finished 16 not out with a six and the winning two in the last over.")
	clear_stale_banner()
	await shot("story-167-dallas-win-844")
	ck(campaign.is_unlocked(WI) and press("MAP") and map._chapter == T20 and map._current == BAN and not map._reward.visible, "Dallas historical win pays 845 and opens Mumbai")

	start_level(WI)
	ck(map._city.tooltip_text == "Mumbai, India" and map._venue.text == "Wankhede Stadium" and map._matchup.text == "West Indies vs England" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +850 coins", "Mumbai night map and reward")
	ck(press("PLAY"), "Mumbai launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 169 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 183 and m.story.active_participants() == {"striker":"Chris","partner":"Andre","bowler":"Jordan"}, "Mumbai exact 14-off-24 checkpoint and night scene")
	ck(m.match_card.names[1] == "Chris" and m.match_card.names[5] == "Andre" and m.match_card.names[2] == "Marlon" and m.story.level.bowling_xi[7] == "Jordan" and m.story.level.bowling_xi[10] == "Reece", "Mumbai keeps Chris, Andre, Marlon, Jordan and Reece exact")
	clear_stale_banner()
	await shot("story-168-mumbai-start-844")
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(1)
	deliver(0)
	deliver(0)
	m.next_ball()
	ck(m.runs == 172 and m.balls == 102 and m.match_card.bat[1].r == 99 and m.match_card.bat[5].r == 8 and m.story.active_participants() == {"striker":"Chris","partner":"Andre","bowler":"Ben"}, "Jordan's 17th leaves Chris one short of a hundred facing Ben")
	deliver(1)
	ck(m.runs == 173 and m.balls == 103 and m.match_card.bat[1].r == 100, "Chris reaches 100 in the 18th")
	clear_stale_banner()
	await shot("story-168-mumbai-chris-hundred-844")
	deliver(4,"NB")
	ck(m.runs == 178 and m.balls == 103 and m.match_card.extras.NB == 1 and m.match_card.bat[5].r == 12 and m.match_card.bat[5].four == 1, "Andre's no-ball four answers Ben")
	deliver(0)
	deliver(0)
	deliver(2)
	deliver(0,"W")
	deliver(1)
	deliver(0)
	m.next_ball()
	ck(m.runs == 182 and m.balls == 108 and m.match_card.extras.W == 1 and m.match_card.bat[1].r == 100 and m.match_card.bat[5].r == 15 and m.story.active_participants() == {"striker":"Andre","partner":"Chris","bowler":"Reece"}, "Ben's 18th leaves Andre facing Reece")
	deliver(1)
	ck(m.runs == 183 and m.balls == 109 and m.match_card.bat[5].r == 16 and not m.match_card.bat[5].out and m.match_card.bat[1].r == 100 and not m.match_card.bat[1].out, "Andre's winning single finishes Chris 100 not out")
	await finish(WI,"win",183,4,109,78249,"West Indies reached 183/4 in 18.1 overs and won by six wickets. Chris finished 100 not out and Andre hit the winning single.")
	clear_stale_banner()
	await shot("story-168-mumbai-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == WI and ("T20 92/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Mumbai pays 850 and returns to Map; T20 92 cleared")
	print("CHASE PATHS 166-168: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
