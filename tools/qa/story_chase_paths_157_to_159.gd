extends SceneTree
## T20 regulation paths for Levels 157-159. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const PAK := "pak-ind-2024-new-york"
const NED := "ned-eng-2009-london"
const SA := "sa-wi-2007-johannesburg"
const WI := "wi-sl-2016-bangalore"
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
	ck(campaign.route_length() >= 159 and campaign.level_number(PAK) == 157 and campaign.level_number(NED) == 158 and campaign.level_number(SA) == 159 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 157-159 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 83 and odi_total >= 25 and (campaign.route_length() != 159 or (t20_total == 83 and odi_total == 25)), "Level 159 totals: TOUR 51, T20 83, ODI 25")
	for id in [PAK,NED,SA]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,157):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 68379 and campaign.is_unlocked(PAK) and not campaign.is_unlocked(NED) and not campaign.is_unlocked(SA), "Level 156 opens only New York")
	select_level(WI)
	ck(map._current == WI and not map._action.disabled and campaign.is_cleared(WI) and not map._reward.visible, "Verified Bangalore gate remains cleared")

	start_level(PAK)
	ck(map._city.tooltip_text == "New York, United States" and map._venue.text == "Nassau County International Cricket Stadium" and map._matchup.text == "Pakistan vs India" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +795 coins", "New York daylight map and reward")
	ck(press("PLAY"), "New York launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 85 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 120 and m.story.active_participants() == {"striker":"Imad","partner":"Shadab","bowler":"Hardik"}, "New York exact 35-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[0] == "Mohammad" and m.match_card.names[9] == "Amir" and "Imad" in m.match_card.names and "Hardik" in m.match_card.bowl_names, "New York keeps Mohammad and Amir exact")
	clear_stale_banner()
	await shot("story-157-new-york-start-844")
	for r in [1,2]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.wickets == 5 and m.match_card.bat[5].out and m.match_card.bat[5].r == 4 and m.story.active_participants().striker == "Iftikhar", "Hardik removes Shadab in the 17th")
	for r in [1,0,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 90 and m.balls == 102 and m.match_card.bat[4].r == 10 and m.match_card.bat[6].r == 1 and m.story.active_participants() == {"striker":"Imad","partner":"Iftikhar","bowler":"Mohammed"}, "Hardik's 17th leaves Imad facing Mohammed")
	deliver(1)
	deliver(0,"NB")
	deliver(2)
	deliver(1)
	deliver(1)
	deliver(0,"W")
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 99 and m.balls == 108 and m.match_card.extras.NB == 1 and m.match_card.extras.W == 1 and m.match_card.bat[4].r == 13 and m.match_card.bat[6].r == 5 and m.story.active_participants() == {"striker":"Imad","partner":"Iftikhar","bowler":"Jasprit"}, "Siraj's no-ball and wide stay team-only in the 18th")
	deliver(1)
	deliver(0)
	deliver(0)
	deliver(1,"LB")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[6].out and m.match_card.bat[6].r == 5 and m.match_card.extras.LB == 1, "Jasprit removes Iftikhar off the last ball of the 19th")
	m.next_ball()
	ck(m.runs == 102 and m.balls == 114 and m.story.active_participants() == {"striker":"Imad","partner":"Shaheen","bowler":"Arshdeep"}, "Jasprit's 19th leaves Imad facing Arshdeep")
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[4].out and m.match_card.bat[4].r == 15 and m.story.active_participants().striker == "Naseem", "Arshdeep removes Imad with the first ball of the 20th")
	deliver(1)
	deliver(1,"LB")
	deliver(4)
	ck(m.runs == 108 and m.balls == 118 and m.match_card.bat[8].r == 5 and m.match_card.bat[8].four == 1, "Naseem's first four keeps Pakistan swinging")
	clear_stale_banner()
	await shot("story-157-new-york-naseem-four-844")
	deliver(4)
	deliver(1)
	ck(m.runs == 113 and m.balls == 120 and m.match_card.bat[8].r == 10 and not m.match_card.bat[8].out and m.match_card.bat[7].r == 0 and not m.match_card.bat[7].out, "Naseem's two late fours leave Pakistan 113/7")
	await finish(PAK,"loss",113,7,120,68379,"Pakistan finished 113/7 in 20 overs. India won by six runs after Arshdeep removed Imad in the last over, despite two late fours from Naseem.")
	clear_stale_banner()
	await shot("story-157-new-york-honest-loss-844")
	ck(not campaign.is_unlocked(NED) and press("RETRY"), "New York historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	await finish(PAK,"win",121,4,102,69174,"Pakistan finished 113/7 in 20 overs. India won by six runs after Arshdeep removed Imad in the last over, despite two late fours from Naseem.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "New York rewrite is explicit and retains India's real six-run win")
	ck(campaign.is_unlocked(NED) and not campaign.is_unlocked(SA) and press("MAP") and map._chapter == T20 and map._current == PAK and not map._reward.visible, "New York alternate pays 795 and opens only London")

	start_level(NED)
	ck(map._city.tooltip_text == "London, England" and map._venue.text == "Lord's" and map._matchup.text == "Netherlands vs England" and map._lighting.text == "Rooftop lighting: Golden hour" and map._reward.text == "First clear: +800 coins", "London golden-hour map and reward")
	ck(press("PLAY"), "London launches")
	ck(m.tod_name == "golden" and m.TOTAL_BALLS == 120 and m.runs == 133 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 163 and m.story.active_participants() == {"striker":"Daan","partner":"Ryan","bowler":"Adil"}, "London exact 30-off-24 checkpoint and golden-hour scene")
	ck(m.story.level.bowling_xi[9] == "James" and m.story.level.bowling_xi[10] == "Sidebottom" and m.story.level.bowling_xi[6] == "Foster" and m.match_card.names[5] == "Ryan", "London keeps James, Foster, Ryan and Sidebottom exact")
	clear_stale_banner()
	await shot("story-158-london-start-844")
	over([0,1,3,4,1,0])
	ck(m.runs == 142 and m.balls == 102 and m.match_card.bat[6].r == 6 and m.match_card.bat[5].r == 12 and m.story.active_participants() == {"striker":"Daan","partner":"Ryan","bowler":"James"}, "Adil's 17th leaves Daan facing James")
	for r in [1,1,1,1,0]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.runs == 146 and m.wickets == 6 and m.match_card.bat[6].out and m.match_card.bat[6].r == 8, "James removes Daan off the last ball of the 18th")
	m.swap_strike()
	m.next_ball()
	ck(m.balls == 108 and m.story.active_participants() == {"striker":"Edgar","partner":"Ryan","bowler":"Sidebottom"}, "The 19th begins with Sidebottom bowling")
	deliver(0)
	deliver(1,"LB")
	deliver(4)
	ck(m.runs == 151 and m.balls == 111 and m.match_card.bat[5].r == 18 and m.match_card.bat[5].four == 1, "Ryan's four answers Sidebottom in the 19th")
	clear_stale_banner()
	await shot("story-158-london-ryan-four-844")
	deliver(1)
	deliver(2,"LB")
	deliver(2)
	m.next_ball()
	ck(m.runs == 156 and m.balls == 114 and m.match_card.extras.LB == 3 and m.match_card.bat[5].r == 19 and m.match_card.bat[7].r == 2 and m.story.active_participants() == {"striker":"Ryan","partner":"Edgar","bowler":"Stuart"}, "Sidebottom's 19th leaves Ryan facing Stuart")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1,"B")
	deliver(1)
	deliver(2)
	ck(m.runs == 163 and m.balls == 120 and m.match_card.bat[5].r == 22 and not m.match_card.bat[5].out and m.match_card.bat[7].r == 5 and not m.match_card.bat[7].out and m.match_card.extras.B == 1, "Edgar's winning two beats England off the final ball")
	await finish(NED,"win",163,6,120,69974,"The Netherlands reached 163/6 in 20 overs and won by four wickets. Edgar hit the winning two off the final ball.")
	clear_stale_banner()
	await shot("story-158-london-win-844")
	ck(campaign.is_unlocked(SA) and press("MAP") and map._chapter == T20 and map._current == NED and not map._reward.visible, "London historical win pays 800 and opens Johannesburg")

	start_level(SA)
	ck(map._city.tooltip_text == "Johannesburg, South Africa" and map._venue.text == "Wanderers Stadium" and map._matchup.text == "South Africa vs West Indies" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +805 coins", "Johannesburg night map and reward")
	ck(press("PLAY"), "Johannesburg launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 180 and m.wickets == 2 and m.balls == 96 and m.flow.chase_target == 206 and m.story.active_participants() == {"striker":"Herschelle","partner":"Justin","bowler":"Fidel"}, "Johannesburg exact 26-off-24 checkpoint and night scene")
	ck(m.match_card.names[1] == "Herschelle" and m.match_card.names[3] == "Justin" and m.story.level.bowling_xi[4] == "Smith" and m.story.level.bowling_xi[7] == "Dwayne", "Johannesburg keeps Herschelle, Justin, Smith and Dwayne exact")
	clear_stale_banner()
	await shot("story-159-johannesburg-start-844")
	deliver(1)
	deliver(4)
	deliver(0,"W")
	deliver(2)
	deliver(2)
	deliver(1)
	deliver(0,"W")
	deliver(1)
	m.next_ball()
	ck(m.runs == 193 and m.balls == 102 and m.match_card.extras.W == 2 and m.match_card.bat[1].r == 76 and m.match_card.bat[3].r == 46 and m.story.active_participants() == {"striker":"Herschelle","partner":"Justin","bowler":"Dwayne"}, "Fidel's 17th leaves Herschelle facing Dwayne")
	deliver(6)
	ck(m.runs == 199 and m.balls == 103 and m.match_card.bat[1].r == 82 and m.match_card.bat[1].six == 1, "Herschelle's six cuts Johannesburg to seven")
	clear_stale_banner()
	await shot("story-159-johannesburg-herschelle-six-844")
	deliver(4)
	deliver(0)
	deliver(0,"W")
	deliver(4)
	ck(m.runs == 208 and m.balls == 106 and m.match_card.bat[1].r == 90 and not m.match_card.bat[1].out and m.match_card.bat[3].r == 46 and not m.match_card.bat[3].out, "Herschelle's winning four finishes him 90 not out")
	await finish(SA,"win",208,2,106,70779,"South Africa reached 208/2 in 17.4 overs and won by eight wickets. Herschelle finished 90 not out, with Justin on 46 not out.")
	clear_stale_banner()
	await shot("story-159-johannesburg-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == SA and ("T20 83/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Johannesburg pays 805 and returns to Map; T20 83 cleared")
	print("CHASE PATHS 157-159: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
