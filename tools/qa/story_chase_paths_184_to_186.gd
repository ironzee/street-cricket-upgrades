extends SceneTree
## T20 regulation paths for Levels 184-186. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const COLF := "sl-wi-2012-colombo-final"
const LONF := "pak-sl-2009-london-final"
const AUS := "aus-sa-2012-colombo"
const SEMI := "nz-pak-2007-cape-town-semi"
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
	if wicket and dismissal.begins_with("run out"):
		m.last_return = {"end": 1.0}  # the live run-out path sets this before end_ball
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
	ck(campaign.route_length() >= 186 and campaign.level_number(COLF) == 184 and campaign.level_number(LONF) == 185 and campaign.level_number(AUS) == 186 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 184-186 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 110 and odi_total >= 25 and (campaign.route_length() != 186 or (t20_total == 110 and odi_total == 25)), "Level 186 totals: TOUR 51, T20 110, ODI 25")
	for id in [COLF,LONF,AUS]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,184):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 91599 and campaign.is_unlocked(COLF) and not campaign.is_unlocked(LONF) and not campaign.is_unlocked(AUS), "Level 183 opens only the Colombo final")
	select_level(SEMI)
	ck(map._current == SEMI and not map._action.disabled and campaign.is_cleared(SEMI) and not map._reward.visible, "Verified Cape Town semifinal gate remains cleared")

	start_level(COLF)
	ck(map._city.tooltip_text == "Colombo, Sri Lanka" and map._venue.text == "R Premadasa Stadium" and map._matchup.text == "Sri Lanka vs West Indies" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +930 coins", "Colombo final night map and reward")
	ck(press("PLAY"), "Colombo final launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 94 and m.wickets == 7 and m.balls == 96 and m.flow.chase_target == 138 and m.story.active_participants() == {"striker":"Nuwan","partner":"Lasith","bowler":"Sunil"}, "Colombo final exact 44-off-24 checkpoint and night scene")
	ck(m.match_card.names[7] == "Nuwan" and m.match_card.names[8] == "Lasith" and m.match_card.names[9] == "Ajantha" and m.match_card.names[10] == "Akila" and m.match_card.names[4] == "Jeevan" and m.story.level.bowling_xi[8] == "Sunil" and m.story.level.bowling_xi[2] == "Marlon", "Colombo final keeps Nuwan, Lasith, Ajantha, Akila, Jeevan, Sunil and Marlon exact")
	clear_stale_banner()
	await shot("story-184-colombo-final-start-844")
	deliver(2)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[7].out and m.match_card.bat[7].r == 26, "Sunil removes Nuwan in the 17th")
	# Nuwan's catch: they crossed, so Lasith faces ball four with Ajantha the new partner.
	m.swap_strike()
	deliver(0)
	deliver(0)
	deliver(1,"LB")
	m.next_ball()
	ck(m.runs == 97 and m.balls == 102 and m.match_card.extras.LB == 1 and m.match_card.bat[8].r == 2 and m.story.active_participants() == {"striker":"Lasith","partner":"Ajantha","bowler":"Marlon"}, "Sunil's 17th keeps the leg bye team-only and leaves Lasith facing Marlon")
	deliver(0)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 9 and m.match_card.bat[9].out and m.match_card.bat[9].r == 1, "Marlon removes Ajantha in the 18th")
	# Ajantha's catch: they crossed again, so Lasith faces with Akila the new partner.
	m.swap_strike()
	clear_stale_banner()
	await shot("story-184-colombo-final-crossed-catch-844")
	deliver(1)
	m.next_ball()
	ck(m.runs == 101 and m.balls == 108 and m.match_card.bat[8].r == 5 and m.story.active_participants() == {"striker":"Lasith","partner":"Akila","bowler":"Sunil"}, "Marlon's 18th leaves Lasith facing Sunil")
	deliver(0)
	deliver(0)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 10 and m.match_card.bat[8].out and m.match_card.bat[8].r == 5 and m.match_card.bat[10].r == 0 and not m.match_card.bat[10].out, "Sunil ends it all out in the 19th; Akila unbeaten without facing")
	await finish(COLF,"loss",101,10,112,91599,"Sri Lanka were bowled out for 101 in 18.4 overs and lost by 36 runs. Sunil Narine took three for nine as the chase collapsed after Nuwan Kulasekara's 26 off 13, and West Indies defended 137 to win their first World Twenty20 title.")
	clear_stale_banner()
	await shot("story-184-colombo-final-honest-loss-844")
	ck(not campaign.is_unlocked(LONF) and press("RETRY"), "Colombo final historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(6)
	deliver(6)
	await finish(COLF,"win",142,7,104,92529,"Sri Lanka were bowled out for 101 in 18.4 overs and lost by 36 runs. Sunil Narine took three for nine as the chase collapsed after Nuwan Kulasekara's 26 off 13, and West Indies defended 137 to win their first World Twenty20 title.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Colombo final rewrite is explicit and retains West Indies' real 36-run title win")
	ck(campaign.is_unlocked(LONF) and press("MAP") and map._chapter == T20 and map._current == COLF and not map._reward.visible, "Colombo final alternate pays 930 and opens the 2009 Lord's final")

	start_level(LONF)
	ck(map._city.tooltip_text == "London, England" and map._venue.text == "Lord's" and map._matchup.text == "Pakistan vs Sri Lanka" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +935 coins", "Lord's final daylight map and reward")
	ck(press("PLAY"), "Lord's final launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 106 and m.wickets == 2 and m.balls == 96 and m.flow.chase_target == 139 and m.story.active_participants() == {"striker":"Shahid","partner":"Shoaib","bowler":"Ajantha"}, "Lord's final exact 33-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[2] == "Shahid" and m.match_card.names[3] == "Shoaib" and m.match_card.names[10] == "Amir" and m.story.level.bowling_xi[10] == "Ajantha" and m.story.level.bowling_xi[6] == "Isuru" and m.story.level.bowling_xi[8] == "Lasith", "Lord's final keeps Shahid, Shoaib, Amir, Ajantha, Isuru and Lasith exact")
	clear_stale_banner()
	await shot("story-185-london-final-start-844")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(2)
	deliver(1)
	m.next_ball()
	ck(m.runs == 113 and m.balls == 102 and m.match_card.bat[2].r == 37 and m.match_card.bat[3].r == 18 and m.story.active_participants() == {"striker":"Shahid","partner":"Shoaib","bowler":"Isuru"}, "Ajantha's 17th leaves Shahid facing Isuru")
	deliver(2)
	deliver(1)
	deliver(0,"W")
	deliver(1)
	deliver(2)
	deliver(6)
	deliver(4,"NB")
	ck(m.runs == 131 and m.balls == 107 and m.match_card.extras.W == 1 and m.match_card.extras.NB == 1 and m.match_card.bat[2].r == 52 and m.match_card.bat[2].six == 1, "Isuru's no-ball four counts both the boundary and the penalty")
	clear_stale_banner()
	await shot("story-185-london-final-afridi-nb-four-844")
	deliver(1)
	m.next_ball()
	ck(m.runs == 132 and m.balls == 108 and m.match_card.bat[2].r == 53 and m.match_card.bat[3].r == 19 and m.story.active_participants() == {"striker":"Shahid","partner":"Shoaib","bowler":"Lasith"}, "Isuru's 18th goes for 19 and leaves Shahid facing Lasith")
	deliver(1)
	deliver(4)
	deliver(1)
	deliver(1,"LB")
	ck(m.runs == 139 and m.balls == 112 and m.match_card.extras.LB == 1 and m.match_card.bat[2].r == 54 and not m.match_card.bat[2].out and m.match_card.bat[3].r == 24 and not m.match_card.bat[3].out, "The leg bye off Lasith seals the title")
	await finish(LONF,"win",139,2,112,93464,"Pakistan reached 139/2 in 18.4 overs and won by eight wickets to lift their first World Twenty20 title. Shahid Afridi finished 54 not out off 40 balls, the chase sealed with a leg bye off Lasith Malinga after 19 came off Isuru Udana's 18th over.")
	clear_stale_banner()
	await shot("story-185-london-final-win-844")
	ck(campaign.is_unlocked(AUS) and press("MAP") and map._chapter == T20 and map._current == LONF and not map._reward.visible, "Lord's final pays 935 and opens Colombo")

	start_level(AUS)
	ck(map._city.tooltip_text == "Colombo, Sri Lanka" and map._venue.text == "R Premadasa Stadium" and map._matchup.text == "Australia vs South Africa" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +940 coins", "Colombo dusk map and reward")
	ck(press("PLAY"), "Colombo launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 125 and m.wickets == 2 and m.balls == 96 and m.flow.chase_target == 147 and m.story.active_participants() == {"striker":"Mike","partner":"Cameron","bowler":"Robin"}, "Colombo exact 22-off-24 checkpoint and dusk scene")
	ck(m.match_card.names[2] == "Mike" and m.match_card.names[3] == "Cameron" and m.story.level.bowling_xi[6] == "Robin" and m.story.level.bowling_xi[8] == "Johan", "Colombo keeps Mike, Cameron, Robin and Johan exact")
	clear_stale_banner()
	await shot("story-186-colombo-start-844")
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(6)
	ck(m.runs == 133 and m.balls == 100 and m.match_card.bat[2].r == 42 and m.match_card.bat[2].six == 1, "Mike's six answers Robin in the 17th")
	clear_stale_banner()
	await shot("story-186-colombo-mike-six-844")
	deliver(1)
	deliver(4)
	m.next_ball()
	ck(m.runs == 138 and m.balls == 102 and m.match_card.bat[2].r == 43 and m.match_card.bat[3].r == 14 and m.story.active_participants() == {"striker":"Mike","partner":"Cameron","bowler":"Johan"}, "Robin's 17th goes for 13 and leaves Mike facing Johan")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(6)
	ck(m.runs == 147 and m.balls == 106 and m.match_card.bat[2].r == 45 and not m.match_card.bat[2].out and m.match_card.bat[3].r == 21 and not m.match_card.bat[3].out and m.match_card.bat[3].six == 1, "Cameron's six off Johan wins it at exactly 147")
	await finish(AUS,"win",147,2,106,94404,"Australia reached 147/2 in 17.4 overs and won by eight wickets. Michael Hussey finished 45 not out and Cameron White 21 not out, with White's six off Johan Botha ending it after Shane Watson's 70.")
	clear_stale_banner()
	await shot("story-186-colombo-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == AUS and ("T20 110/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Colombo pays 940 and returns to Map; T20 110 cleared")
	print("CHASE PATHS 184-186: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
