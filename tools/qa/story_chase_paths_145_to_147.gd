extends SceneTree
## T20 regulation paths for Levels 145-147. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const ITA := "ita-wi-2026-kolkata"
const SCO := "sco-nam-2024-bridgetown"
const PAK := "pak-ind-2021-dubai"
const NY := "sa-ned-2024-nassau"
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
	ck(campaign.route_length() >= 147 and campaign.level_number(ITA) == 145 and campaign.level_number(SCO) == 146 and campaign.level_number(PAK) == 147 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 145-147 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 72 and odi_total >= 24 and (campaign.route_length() != 147 or (t20_total == 72 and odi_total == 24)), "Level 147 totals: TOUR 51, T20 72, ODI 24")
	for item in [[ITA,T20],[SCO,T20],[PAK,T20]]:
		select_level(item[0], item[1])
		ck(map._current == item[0] and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + item[0])
	for n in range(1,145):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 59229 and campaign.is_unlocked(ITA) and not campaign.is_unlocked(SCO) and not campaign.is_unlocked(PAK), "Level 144 opens only Kolkata")
	select_level(NY)
	ck(map._current == NY and not map._action.disabled and campaign.is_cleared(NY) and not map._reward.visible, "Verified New York gate remains cleared")

	start_level(ITA)
	ck(map._city.tooltip_text == "Kolkata, India" and map._venue.text == "Eden Gardens" and map._matchup.text == "Italy vs West Indies" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +735 coins", "Kolkata daylight map and reward")
	ck(press("PLAY"), "Kolkata launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 115 and m.wickets == 7 and m.balls == 96 and m.flow.chase_target == 166 and m.story.active_participants() == {"striker":"Gian-Piero","partner":"Crishan","bowler":"Matthew"}, "Kolkata exact 51-off-24 checkpoint and daylight scene")
	ck("Gian-Piero" in m.match_card.names and "Crishan" in m.match_card.names and "Thomas" in m.match_card.names and "Matthew" in m.match_card.bowl_names and "Shamar" in m.match_card.bowl_names, "Kolkata display names stay first-name only")
	clear_stale_banner()
	await shot("story-145-kolkata-start-844")
	for r in [0,0,0]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[7].out and m.match_card.bat[7].r == 4 and m.story.active_participants().striker == "Thomas", "Gian-Piero is caught in the 17th; Thomas enters")
	for r in [1,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 117 and m.balls == 102 and m.story.active_participants() == {"striker":"Crishan","partner":"Thomas","bowler":"Shamar"}, "Matthew's 17th leaves Crishan facing Shamar")
	deliver(0,"W")
	deliver(0)
	deliver(1)
	deliver(4)
	deliver(0,"",true,"caught")
	ck(m.runs == 123 and m.wickets == 9 and m.match_card.bat[9].out and m.match_card.bat[9].r == 5 and m.story.active_participants().striker == "Ali", "Shamar removes Thomas after the 18th-over four")
	clear_stale_banner()
	await shot("story-145-kolkata-shamar-wicket-844")
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.runs == 123 and m.balls == 108 and m.wickets == 10 and m.match_card.bat[10].out and m.match_card.bat[10].r == 0 and m.match_card.bat[10].b == 2 and m.match_card.bat[8].r == 2 and not m.match_card.bat[8].out, "Shamar's second wicket ends Italy at 123 all out")
	await finish(ITA,"loss",123,10,108,59229,"Italy were all out for 123 in 18 overs. West Indies won by 42 runs. Shamar took the last two wickets and finished with four wickets.")
	clear_stale_banner()
	await shot("story-145-kolkata-honest-loss-844")
	ck(not campaign.is_unlocked(SCO) and press("RETRY"), "Kolkata historical loss is unpaid; retry restarts the chase")
	for r in [1,1,1,1,1,1]: deliver(r)
	m.next_ball()
	for r in [4,4,4,4,4,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 141 and m.balls == 108 and m.story.level.remaining_bowlers.size() == 2 and m.story.bowler_index(108) == 1 and m.story.active_participants() == {"striker":"Gian-Piero","partner":"Crishan","bowler":"Shamar"}, "Kolkata's forced 19th clamps to Shamar, the last recorded bowler")
	for r in [6,6,6,6,1]: deliver(r)
	ck(m.runs == 166 and m.balls == 113 and m.match_card.figures[1].b == 11, "Kolkata's alternate charges the 19th to the established Shamar fallback")
	await finish(ITA,"win",166,7,113,59964,"Italy were all out for 123 in 18 overs. West Indies won by 42 runs. Shamar took the last two wickets and finished with four wickets.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Kolkata rewrite is explicit and retains West Indies' real 42-run win")
	ck(campaign.is_unlocked(SCO) and not campaign.is_unlocked(PAK) and press("MAP") and map._chapter == T20 and map._current == ITA and not map._reward.visible, "Kolkata alternate pays 735 and opens only Bridgetown")

	start_level(SCO)
	ck(map._city.tooltip_text == "Bridgetown, Barbados" and map._venue.text == "Kensington Oval" and map._matchup.text == "Scotland vs Namibia" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +740 coins", "Bridgetown daylight map and reward")
	ck(press("PLAY"), "Bridgetown launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 116 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 156 and m.story.active_participants() == {"striker":"Richie","partner":"Michael","bowler":"David"}, "Bridgetown exact 40-off-24 checkpoint")
	ck(m.match_card.names[1] == "Jones" and m.match_card.bat[1].out and m.match_card.bat[1].r == 26 and m.match_card.bat[1].b == 20 and m.match_card.names[5] == "Michael" and not m.match_card.bat[5].out, "Bridgetown collision stays Jones dismissed and Michael in the chase")
	ck("Richie" in m.match_card.names and "Greaves" in m.match_card.names and "David" in m.match_card.bowl_names and "Ruben" in m.match_card.bowl_names, "Bridgetown display names stay exact")
	clear_stale_banner()
	await shot("story-146-bridgetown-start-844")
	var richie_before_lb: int = m.match_card.bat[3].r
	deliver(1,"LB")
	ck(m.match_card.bat[3].r == richie_before_lb and m.match_card.extras.LB == 1 and m.story.active_participants().striker == "Michael", "David's opening leg bye is team-only and changes strike")
	deliver(6)
	deliver(1)
	deliver(4)
	deliver(1)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 135 and m.balls == 102 and m.match_card.bat[5].r == 26 and m.match_card.bat[5].six == 2 and m.match_card.bat[3].r == 39, "Michael's second six closes the 17th")
	m.next_ball()
	ck(m.story.active_participants() == {"striker":"Richie","partner":"Michael","bowler":"Ruben"}, "David's 17th leaves Richie facing Ruben")
	deliver(1)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 142 and m.balls == 104 and m.match_card.bat[5].r == 32 and m.match_card.bat[5].six == 3, "Michael's third six cuts the ask to 14")
	await shot("story-146-bridgetown-michael-six-844")
	deliver(2,"NB")
	ck(m.runs == 145 and m.balls == 104 and m.match_card.bat[5].r == 34 and m.match_card.extras.NB == 1, "Ruben's no-ball credits Michael's two plus the penalty")
	deliver(1)
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 5 and m.match_card.bat[5].out and m.match_card.bat[5].r == 35 and m.story.active_participants().striker == "Greaves", "Michael is caught for 35; Greaves enters")
	deliver(1)
	m.next_ball()
	ck(m.runs == 148 and m.balls == 108 and m.match_card.bat[3].r == 41 and m.match_card.bat[6].r == 1 and m.story.active_participants() == {"striker":"Greaves","partner":"Richie","bowler":"David"}, "Ruben's 18th leaves Greaves facing David")
	for r in [2,1]: deliver(r)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 157 and m.balls == 111 and m.match_card.bat[3].r == 47 and m.match_card.bat[3].b == 35 and not m.match_card.bat[3].out and m.match_card.bat[6].r == 4 and not m.match_card.bat[6].out, "Richie's winning six finishes him 47 not out")
	await finish(SCO,"win",157,5,111,60704,"Scotland reached 157/5 in 18.3 overs and won by five wickets. Michael hit four sixes for 35, and Richie struck the winning six to finish 47 not out.")
	clear_stale_banner()
	await shot("story-146-bridgetown-win-844")
	ck(campaign.is_unlocked(PAK) and press("MAP") and map._chapter == T20 and map._current == SCO and not map._reward.visible, "Bridgetown historical win pays 740 and opens Dubai")

	start_level(PAK)
	ck(map._city.tooltip_text == "Dubai, UAE" and map._venue.text == "Dubai International Cricket Stadium" and map._matchup.text == "Pakistan vs India" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +745 coins", "Dubai night map and reward")
	ck(press("PLAY"), "Dubai launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 128 and m.wickets == 0 and m.balls == 96 and m.flow.chase_target == 152 and m.story.active_participants() == {"striker":"Rizwan","partner":"Babar","bowler":"Bhuvneshwar"}, "Dubai exact 24-off-24 checkpoint and night scene")
	ck("Rizwan" in m.match_card.names and "Babar" in m.match_card.names and "Bhuvneshwar" in m.match_card.bowl_names and "Mohammed" in m.match_card.bowl_names, "Dubai display names stay first-name only")
	clear_stale_banner()
	await shot("story-147-dubai-start-844")
	for r in [1,1,0]: deliver(r)
	var rizwan_before_wide: int = m.match_card.bat[0].r
	deliver(0,"W")
	deliver(1)
	ck(m.match_card.bat[0].r == rizwan_before_wide + 1 and m.match_card.extras.W == 1 and m.story.active_participants().striker == "Babar", "Bhuvneshwar's first wide is team-only and keeps Rizwan on strike")
	deliver(0,"W")
	for r in [2,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 135 and m.balls == 102 and m.match_card.extras.W == 2 and m.match_card.bat[0].r == 64 and m.match_card.bat[1].r == 66 and m.story.active_participants() == {"striker":"Rizwan","partner":"Babar","bowler":"Mohammed"}, "Bhuvneshwar's 17th leaves Rizwan facing Mohammed")
	clear_stale_banner()
	deliver(6)
	deliver(4)
	deliver(4)
	ck(m.runs == 149 and m.balls == 105 and m.match_card.bat[0].r == 78 and m.match_card.bat[0].six == 1 and m.match_card.bat[0].four == 2, "Rizwan's six and two fours all but finish Dubai")
	await shot("story-147-dubai-rizwan-fours-844")
	deliver(1)
	clear_stale_banner()
	deliver(2)
	ck(m.runs == 152 and m.balls == 107 and m.match_card.bat[0].r == 79 and m.match_card.bat[0].b == 55 and m.match_card.bat[1].r == 68 and m.match_card.bat[1].b == 52 and not m.match_card.bat[0].out and not m.match_card.bat[1].out, "Babar's winning two seals the ten-wicket chase")
	await finish(PAK,"win",152,0,107,61449,"Pakistan reached 152/0 in 17.5 overs and won by ten wickets. Rizwan hit a six and two fours in the final over to finish 79 not out. Babar hit the winning two and finished 68 not out.")
	clear_stale_banner()
	await shot("story-147-dubai-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == PAK and ("T20 72/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Dubai pays 745 and returns to Map; T20 72 cleared")
	print("CHASE PATHS 145-147: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
