extends SceneTree
## T20 regulation paths for Levels 154-156. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const USA := "usa-ind-2026-mumbai"
const ZIM := "zim-sco-2022-hobart"
const WI := "wi-sl-2016-bangalore"
const NAM := "nam-sco-2021-abu-dhabi"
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
	ck(campaign.route_length() >= 156 and campaign.level_number(USA) == 154 and campaign.level_number(ZIM) == 155 and campaign.level_number(WI) == 156 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 154-156 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 80 and odi_total >= 25 and (campaign.route_length() != 156 or (t20_total == 80 and odi_total == 25)), "Level 156 totals: TOUR 51, T20 80, ODI 25")
	for id in [USA,ZIM,WI]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,154):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 66024 and campaign.is_unlocked(USA) and not campaign.is_unlocked(ZIM) and not campaign.is_unlocked(WI), "Level 153 opens only Mumbai")
	select_level(NAM)
	ck(map._current == NAM and not map._action.disabled and campaign.is_cleared(NAM) and not map._reward.visible, "Verified Abu Dhabi gate remains cleared")

	start_level(USA)
	ck(map._city.tooltip_text == "Mumbai, India" and map._venue.text == "Wankhede Stadium" and map._matchup.text == "United States of America vs India" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +780 coins", "Mumbai night map and reward")
	ck(press("PLAY"), "Mumbai launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 100 and m.wickets == 6 and m.balls == 96 and m.flow.chase_target == 162 and m.story.active_participants() == {"striker":"Shubham","partner":"Mohammad","bowler":"Hardik"}, "Mumbai exact 62-off-24 checkpoint and night scene")
	ck("Shubham" in m.match_card.names and "Mohammad" in m.match_card.names and "Shadley" in m.match_card.names and "Hardik" in m.match_card.bowl_names and "Mohammed" in m.match_card.bowl_names, "Mumbai display names stay first-name only")
	clear_stale_banner()
	await shot("story-154-mumbai-start-844")
	over([1,0,1,1,0,1])
	ck(m.runs == 104 and m.balls == 102 and m.match_card.bat[5].r == 17 and m.match_card.bat[7].r == 3 and m.story.active_participants() == {"striker":"Mohammad","partner":"Shubham","bowler":"Arshdeep"}, "Hardik's 17th leaves Mohammad facing Arshdeep")
	for r in [1,1,4]: deliver(r)
	ck(m.runs == 110 and m.balls == 105 and m.match_card.bat[7].r == 8 and m.match_card.bat[7].four == 1, "Mohammad's four keeps the Mumbai chase alive")
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 8 and m.story.active_participants().striker == "Shadley", "Arshdeep removes Mohammad; Shadley enters")
	deliver(0)
	deliver(1)
	m.next_ball()
	ck(m.runs == 111 and m.balls == 108 and m.match_card.bat[8].r == 1 and m.story.active_participants() == {"striker":"Shadley","partner":"Shubham","bowler":"Hardik"}, "Arshdeep's 18th leaves Shadley facing Hardik")
	deliver(0)
	deliver(1)
	deliver(6)
	ck(m.runs == 118 and m.balls == 111 and m.match_card.bat[5].r == 24 and m.match_card.bat[5].six == 1, "Shubham's six keeps Mumbai alive in the 19th")
	clear_stale_banner()
	await shot("story-154-mumbai-shubham-six-844")
	deliver(2)
	deliver(1)
	deliver(0)
	m.next_ball()
	ck(m.runs == 121 and m.balls == 114 and m.match_card.bat[5].r == 27 and m.match_card.bat[8].r == 2 and m.story.active_participants() == {"striker":"Shubham","partner":"Shadley","bowler":"Mohammed"}, "Hardik's 19th leaves Shubham facing Mohammed")
	deliver(4)
	deliver(0)
	deliver(0)
	deliver(6)
	deliver(0)
	deliver(0,"W")
	deliver(0,"",true,"lbw")
	ck(m.runs == 132 and m.balls == 120 and m.wickets == 8 and m.match_card.bat[5].out and m.match_card.bat[5].r == 37 and m.match_card.bat[8].r == 2 and not m.match_card.bat[8].out, "Mohammed traps Shubham lbw with the final ball")
	await finish(USA,"loss",132,8,120,66024,"The United States finished 132/8 in 20 overs. India won by 29 runs after Mohammed trapped Shubham lbw with the final ball.")
	clear_stale_banner()
	await shot("story-154-mumbai-honest-loss-844")
	ck(not campaign.is_unlocked(ZIM) and press("RETRY"), "Mumbai historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	for r in [6,6,6,6,6]: deliver(r)
	await finish(USA,"win",166,6,107,66804,"The United States finished 132/8 in 20 overs. India won by 29 runs after Mohammed trapped Shubham lbw with the final ball.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Mumbai rewrite is explicit and retains India's real 29-run win")
	ck(campaign.is_unlocked(ZIM) and not campaign.is_unlocked(WI) and press("MAP") and map._chapter == T20 and map._current == USA and not map._reward.visible, "Mumbai alternate pays 780 and opens only Hobart")

	start_level(ZIM)
	ck(map._city.tooltip_text == "Hobart, Australia" and map._venue.text == "Bellerive Oval" and map._matchup.text == "Zimbabwe vs Scotland" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +785 coins", "Hobart night map and reward")
	ck(press("PLAY"), "Hobart launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 116 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 133 and m.story.active_participants() == {"striker":"Milton","partner":"Craig","bowler":"Mark"}, "Hobart exact 17-off-24 checkpoint and night scene")
	ck(m.story.level.bowling_xi[1] == "Jones" and m.story.level.bowling_xi[5] == "Michael" and "Milton" in m.match_card.names and "Ryan" in m.match_card.names, "Hobart collision keeps Michael and Jones exact")
	ck("Mark" in m.match_card.bowl_names and "Michael" in m.match_card.bowl_names and "Safyaan" in m.match_card.bowl_names, "Hobart display names stay exact")
	clear_stale_banner()
	await shot("story-155-hobart-start-844")
	for r in [0,1,1,0,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.runs == 119 and m.wickets == 5 and m.match_card.bat[1].out and m.match_card.bat[1].r == 58, "Mark removes Craig at the end of the 17th")
	m.next_ball()
	ck(m.balls == 102 and m.story.active_participants() == {"striker":"Milton","partner":"Ryan","bowler":"Michael"}, "The 18th begins with Michael bowling")
	over([1,1,1,2,1,2])
	ck(m.runs == 127 and m.balls == 108 and m.match_card.bat[6].r == 4 and m.story.active_participants() == {"striker":"Ryan","partner":"Milton","bowler":"Safyaan"}, "Michael's 18th leaves six needed off 12")
	deliver(1)
	deliver(1)
	deliver(4)
	ck(m.runs == 133 and m.balls == 111 and m.match_card.bat[6].r == 9 and not m.match_card.bat[6].out, "Safyaan's 19th goes single, single, Ryan four")
	clear_stale_banner()
	await shot("story-155-hobart-ryan-four-844")
	await finish(ZIM,"win",133,5,111,67589,"Zimbabwe reached 133/5 in 18.3 overs and won by five wickets. Ryan hit the winning four over mid-on.")
	clear_stale_banner()
	await shot("story-155-hobart-win-844")
	ck(campaign.is_unlocked(WI) and press("MAP") and map._chapter == T20 and map._current == ZIM and not map._reward.visible, "Hobart historical win pays 785 and opens Bangalore")

	start_level(WI)
	ck(map._city.tooltip_text == "Bangalore, India" and map._venue.text == "M Chinnaswamy Stadium" and map._matchup.text == "West Indies vs Sri Lanka" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +790 coins", "Bangalore night map and reward")
	ck(press("PLAY"), "Bangalore launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 99 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 123 and m.story.active_participants() == {"striker":"Andre","partner":"Russell","bowler":"Nuwan"}, "Bangalore exact 24-off-24 checkpoint and night scene")
	ck(m.match_card.names[0] == "Andre" and m.match_card.names[4] == "Russell" and "Nuwan" in m.match_card.bowl_names and "Dushmantha" in m.match_card.bowl_names, "Bangalore keeps Andre and Russell exact")
	clear_stale_banner()
	await shot("story-156-bangalore-start-844")
	over([0,1,4,1,4,1])
	ck(m.runs == 110 and m.balls == 102 and m.match_card.bat[0].r == 79 and m.match_card.bat[4].r == 9 and m.story.active_participants() == {"striker":"Andre","partner":"Russell","bowler":"Dushmantha"}, "Nuwan's 17th leaves Andre facing Dushmantha")
	over([0,0,1,1,2,2])
	ck(m.runs == 116 and m.balls == 108 and m.match_card.bat[0].r == 84 and m.match_card.bat[4].r == 10 and m.story.active_participants() == {"striker":"Russell","partner":"Andre","bowler":"Thisara"}, "Dushmantha's 18th leaves Russell facing Thisara")
	deliver(4)
	ck(m.runs == 120 and m.balls == 109 and m.match_card.bat[4].r == 14 and m.match_card.bat[4].four == 2, "Russell's four leaves three to win")
	clear_stale_banner()
	await shot("story-156-bangalore-russell-four-844")
	deliver(0,"W")
	deliver(6)
	ck(m.runs == 127 and m.balls == 110 and m.match_card.bat[4].r == 20 and m.match_card.bat[4].six == 1 and m.match_card.bat[0].r == 84 and not m.match_card.bat[0].out, "Russell's winning six leaves Andre 84 not out")
	await finish(WI,"win",127,3,110,68379,"West Indies reached 127/3 in 18.2 overs and won by seven wickets. Russell hit the winning six, with Andre 84 not out.")
	clear_stale_banner()
	await shot("story-156-bangalore-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == WI and ("T20 80/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Bangalore pays 790 and returns to Map; T20 80 cleared")
	print("CHASE PATHS 154-156: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
