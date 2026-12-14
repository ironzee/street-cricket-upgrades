extends SceneTree
## T20 regulation paths for Levels 181-183. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const LON := "eng-ind-2009-london"
const DUR := "sa-nz-2007-durban"
const SEMI := "nz-pak-2007-cape-town-semi"
const GEE := "nam-ned-2022-geelong"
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
	ck(campaign.route_length() >= 183 and campaign.level_number(LON) == 181 and campaign.level_number(DUR) == 182 and campaign.level_number(SEMI) == 183 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 181-183 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 107 and odi_total >= 25 and (campaign.route_length() != 183 or (t20_total == 107 and odi_total == 25)), "Level 183 totals: TOUR 51, T20 107, ODI 25")
	for id in [LON,DUR,SEMI]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,181):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 88839 and campaign.is_unlocked(LON) and not campaign.is_unlocked(DUR) and not campaign.is_unlocked(SEMI), "Level 180 opens only London")
	select_level(GEE)
	ck(map._current == GEE and not map._action.disabled and campaign.is_cleared(GEE) and not map._reward.visible, "Verified Geelong gate remains cleared")

	start_level(LON)
	ck(map._city.tooltip_text == "London, England" and map._venue.text == "Lord's" and map._matchup.text == "India vs England" and map._lighting.text == "Rooftop lighting: Golden hour" and map._reward.text == "First clear: +915 coins", "London golden-hour map and reward")
	ck(press("PLAY"), "London launches")
	ck(m.tod_name == "golden" and m.TOTAL_BALLS == 120 and m.runs == 104 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 154 and m.story.active_participants() == {"striker":"Yusuf","partner":"MS","bowler":"Luke"}, "London exact 50-off-24 checkpoint and golden-hour scene")
	ck(m.match_card.names[6] == "Yusuf" and m.match_card.names[5] == "MS" and m.story.level.bowling_xi[1] == "Luke" and m.story.level.bowling_xi[8] == "Stuart" and m.story.level.bowling_xi[9] == "Ryan" and m.story.level.bowling_xi[10] == "James" and m.story.level.bowling_xi[6] == "Foster", "London keeps Yusuf, MS, Luke, Stuart, Ryan, James and Foster exact")
	clear_stale_banner()
	await shot("story-181-london-start-844")
	deliver(1)
	deliver(4)
	deliver(2)
	deliver(1)
	deliver(1)
	deliver(2)
	m.next_ball()
	ck(m.runs == 115 and m.balls == 102 and m.match_card.bat[6].r == 11 and m.match_card.bat[5].r == 17 and m.story.active_participants() == {"striker":"Yusuf","partner":"MS","bowler":"James"}, "Luke's 17th leaves Yusuf facing James")
	deliver(2)
	deliver(4)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(2)
	m.next_ball()
	ck(m.runs == 126 and m.balls == 108 and m.match_card.bat[6].r == 19 and m.match_card.bat[5].r == 20 and m.story.active_participants() == {"striker":"Yusuf","partner":"MS","bowler":"Stuart"}, "James's 18th leaves Yusuf facing Stuart")
	deliver(1)
	deliver(2)
	deliver(1)
	deliver(2)
	deliver(2)
	deliver(1)
	m.next_ball()
	ck(m.runs == 135 and m.balls == 114 and m.match_card.bat[6].r == 25 and m.match_card.bat[5].r == 23 and m.story.active_participants() == {"striker":"Yusuf","partner":"MS","bowler":"Ryan"}, "Stuart's 19th leaves Yusuf facing Ryan")
	deliver(1)
	deliver(2)
	deliver(1)
	deliver(6)
	ck(m.runs == 145 and m.balls == 118 and m.match_card.bat[6].r == 32 and m.match_card.bat[6].six == 1, "Yusuf's six off Ryan keeps the 20th alive")
	clear_stale_banner()
	await shot("story-181-london-yusuf-six-844")
	deliver(1)
	deliver(4)
	ck(m.runs == 150 and m.balls == 120 and m.match_card.bat[6].r == 33 and not m.match_card.bat[6].out and m.match_card.bat[5].r == 30 and not m.match_card.bat[5].out, "India close 150/5; Yusuf 33 and MS 30 unbeaten")
	await finish(LON,"loss",150,5,120,88839,"India closed on 150/5 in 20 overs and lost by three runs. MS Dhoni's unbeaten 30 and Yusuf Pathan's unbeaten 33 came up short after Ryan Sidebottom's new-ball double strike as England defended 153.")
	clear_stale_banner()
	await shot("story-181-london-honest-loss-844")
	ck(not campaign.is_unlocked(DUR) and press("RETRY"), "London historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(6)
	deliver(6)
	deliver(4)
	await finish(LON,"win",156,5,105,89754,"India closed on 150/5 in 20 overs and lost by three runs. MS Dhoni's unbeaten 30 and Yusuf Pathan's unbeaten 33 came up short after Ryan Sidebottom's new-ball double strike as England defended 153.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "London rewrite is explicit and retains England's real three-run win")
	ck(campaign.is_unlocked(DUR) and press("MAP") and map._chapter == T20 and map._current == LON and not map._reward.visible, "London alternate pays 915 and opens Durban")

	start_level(DUR)
	ck(map._city.tooltip_text == "Durban, South Africa" and map._venue.text == "Kingsmead" and map._matchup.text == "South Africa vs New Zealand" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +920 coins", "Durban daylight map and reward")
	ck(press("PLAY"), "Durban launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 113 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 154 and m.story.active_participants() == {"striker":"Shaun","partner":"Justin","bowler":"Jacob"}, "Durban exact 41-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[5] == "Shaun" and m.match_card.names[3] == "Justin" and m.story.level.bowling_xi[5] == "Jacob" and m.story.level.bowling_xi[7] == "Daniel" and m.story.level.bowling_xi[8] == "Shane" and m.story.level.bowling_xi[9] == "Mark", "Durban keeps Shaun, Justin, Jacob, Daniel, Shane and Mark exact")
	clear_stale_banner()
	await shot("story-182-durban-start-844")
	deliver(1)
	deliver(4)
	deliver(1)
	deliver(6)
	deliver(1)
	deliver(6)
	m.next_ball()
	ck(m.runs == 132 and m.balls == 102 and m.match_card.bat[5].r == 11 and m.match_card.bat[3].r == 70 and m.story.active_participants() == {"striker":"Shaun","partner":"Justin","bowler":"Daniel"}, "Jacob's 17th goes for 19 and leaves Shaun facing Daniel")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(6)
	ck(m.runs == 141 and m.balls == 107 and m.match_card.bat[3].r == 77 and m.match_card.bat[3].six == 2, "Justin's second six answers Daniel in the 18th")
	clear_stale_banner()
	await shot("story-182-durban-justin-six-844")
	deliver(1,"LB")
	m.next_ball()
	ck(m.runs == 142 and m.balls == 108 and m.match_card.extras.LB == 1 and m.match_card.bat[5].r == 13 and m.story.active_participants() == {"striker":"Justin","partner":"Shaun","bowler":"Shane"}, "Daniel's leg bye stays team-only and the over swap leaves Justin facing Shane")
	deliver(0)
	deliver(4)
	deliver(0,"W")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(2)
	m.next_ball()
	ck(m.runs == 152 and m.balls == 114 and m.match_card.extras.W == 1 and m.match_card.bat[3].r == 83 and m.match_card.bat[5].r == 16 and m.story.active_participants() == {"striker":"Justin","partner":"Shaun","bowler":"Mark"}, "Shane's wide stays team-only; his 19th leaves Justin facing Mark")
	deliver(6)
	ck(m.runs == 158 and m.balls == 115 and m.match_card.bat[3].r == 89 and not m.match_card.bat[3].out and m.match_card.bat[5].r == 16 and not m.match_card.bat[5].out, "Justin's six off Mark wins it first ball of the 20th")
	await finish(DUR,"win",158,4,115,90674,"South Africa reached 158/4 in 19.1 overs and won by six wickets. Justin Kemp finished 89 not out off 56 balls and sealed the chase with a six off Mark Gillespie after his side took 19 off Jacob Oram's 17th over.")
	clear_stale_banner()
	await shot("story-182-durban-win-844")
	ck(campaign.is_unlocked(SEMI) and press("MAP") and map._chapter == T20 and map._current == DUR and not map._reward.visible, "Durban pays 920 and opens the Cape Town semifinal")

	start_level(SEMI)
	ck(map._city.tooltip_text == "Cape Town, South Africa" and map._venue.text == "Newlands" and map._matchup.text == "Pakistan vs New Zealand" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +925 coins", "Cape Town semifinal daylight map and reward")
	ck(press("PLAY"), "Cape Town semifinal launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 119 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 144 and m.story.active_participants() == {"striker":"Shoaib","partner":"Misbah","bowler":"Jeetan"}, "Cape Town exact 25-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[3] == "Shoaib" and m.match_card.names[5] == "Misbah" and m.match_card.names[0] == "Hafeez" and m.match_card.names[10] == "Asif" and m.story.level.bowling_xi[9] == "Jeetan" and m.story.level.bowling_xi[7] == "Daniel", "Cape Town keeps Shoaib, Misbah, Hafeez, Asif, Jeetan and Daniel exact")
	clear_stale_banner()
	await shot("story-183-cape-town-start-844")
	deliver(1)
	deliver(1)
	deliver(4)
	deliver(1)
	deliver(0)
	deliver(1)
	m.next_ball()
	ck(m.runs == 127 and m.balls == 102 and m.match_card.bat[3].r == 17 and m.match_card.bat[5].r == 5 and m.story.active_participants() == {"striker":"Misbah","partner":"Shoaib","bowler":"Daniel"}, "Jeetan's 17th leaves Misbah facing Daniel")
	deliver(0)
	deliver(2)
	deliver(0)
	deliver(1)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 132 and m.balls == 108 and m.match_card.bat[5].r == 9 and m.match_card.bat[3].r == 18 and m.story.active_participants() == {"striker":"Misbah","partner":"Shoaib","bowler":"Jeetan"}, "Daniel's 18th leaves Misbah facing Jeetan")
	deliver(0)
	deliver(6)
	ck(m.runs == 138 and m.balls == 110 and m.match_card.bat[5].r == 15 and m.match_card.bat[5].six == 1, "Misbah's six opens Jeetan's 19th")
	clear_stale_banner()
	await shot("story-183-cape-town-misbah-six-844")
	deliver(1)
	deliver(2)
	deliver(6)
	ck(m.runs == 147 and m.balls == 113 and m.match_card.bat[3].r == 26 and not m.match_card.bat[3].out and m.match_card.bat[5].r == 16 and not m.match_card.bat[5].out, "Shoaib's six wins the semifinal in the 19th")
	await finish(SEMI,"win",147,4,113,91599,"Pakistan reached 147/4 in 18.5 overs and won by six wickets to reach the final. Shoaib Malik finished 26 not out and Misbah-ul-Haq 16 not out, with Malik's six off Jeetan Patel ending the semifinal.")
	clear_stale_banner()
	await shot("story-183-cape-town-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == SEMI and ("T20 107/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Cape Town semifinal pays 925 and returns to Map; T20 107 cleared")
	print("CHASE PATHS 181-183: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
