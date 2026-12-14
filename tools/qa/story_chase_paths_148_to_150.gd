extends SceneTree
## ODI and T20 regulation paths for Levels 148-150. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const CAN := "can-eng-2007-gros-islet"
const SL := "sl-ban-2021-sharjah"
const ENG := "eng-sco-2026-kolkata"
const PAK := "pak-ind-2021-dubai"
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

func select_level(id: String, chapter: String) -> void:
	map._tabs[chapter].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(chapter, {})
	ck(rows.has(id), "Chapter row exists: " + id)
	if rows.has(id): rows[id].pressed.emit()

func start_level(id: String, chapter: String) -> void:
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
	ck(campaign.route_length() >= 150 and campaign.level_number(CAN) == 148 and campaign.level_number(SL) == 149 and campaign.level_number(ENG) == 150 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 148-150 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 74 and odi_total >= 25 and (campaign.route_length() != 150 or (t20_total == 74 and odi_total == 25)), "Level 150 totals: TOUR 51, T20 74, ODI 25")
	for item in [[CAN,ODI],[SL,T20],[ENG,T20]]:
		select_level(item[0], item[1])
		ck(map._current == item[0] and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + item[0])
	for n in range(1,148):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 61449 and campaign.is_unlocked(CAN) and not campaign.is_unlocked(SL) and not campaign.is_unlocked(ENG), "Level 147 opens only Gros Islet")
	select_level(PAK, T20)
	ck(map._current == PAK and not map._action.disabled and campaign.is_cleared(PAK) and not map._reward.visible, "Verified Dubai gate remains cleared")

	start_level(CAN, ODI)
	ck(map._city.tooltip_text == "Gros Islet, Saint Lucia" and map._venue.text == "Beausejour Stadium" and map._matchup.text == "Canada vs England" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +750 coins", "Gros Islet daylight map and reward")
	ck(press("PLAY"), "Gros Islet launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 300 and m.runs == 207 and m.wickets == 6 and m.balls == 276 and m.flow.chase_target == 280 and m.story.active_participants() == {"striker":"Desmond","partner":"Sunil","bowler":"Liam"}, "Gros Islet exact 73-off-24 ODI checkpoint and daylight scene")
	ck("Desmond" in m.match_card.names and "Sunil" in m.match_card.names and "George" in m.match_card.names and "Liam" in m.match_card.bowl_names and "Paul" in m.match_card.bowl_names, "Gros Islet display names stay first-name only")
	clear_stale_banner()
	await shot("story-148-gros-islet-start-844")
	over([0,1,1,1,1,1])
	ck(m.runs == 212 and m.balls == 282 and m.match_card.bat[6].r == 23 and m.match_card.bat[7].r == 26 and m.story.active_participants() == {"striker":"Desmond","partner":"Sunil","bowler":"Paul"}, "Liam's 47th leaves Desmond facing Paul")
	deliver(1)
	deliver(4)
	m.last_return = {"end": m.Z_STUMPS}
	deliver(0,"",true,"run out")
	m.last_return = {}
	ck(m.runs == 217 and m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 30, "Sunil is run out for 30 in the 48th")
	clear_stale_banner()
	await shot("story-148-gros-islet-sunil-runout-844")
	m.swap_strike()
	ck(m.story.active_participants() == {"striker":"Desmond","partner":"George","bowler":"Paul"}, "Sunil's run out crosses Desmond and brings George to the other end")
	deliver(0)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 219 and m.balls == 288 and m.match_card.bat[6].r == 25 and m.match_card.bat[8].r == 1 and m.story.active_participants() == {"striker":"George","partner":"Desmond","bowler":"Liam"}, "Paul's 48th leaves George facing Liam")
	deliver(1)
	deliver(1)
	deliver(1,"LB")
	for r in [0,0,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 222 and m.balls == 294 and m.match_card.extras.LB == 1 and m.story.active_participants() == {"striker":"George","partner":"Desmond","bowler":"Paul"}, "Liam's 49th leaves George facing Paul")
	for r in [0,0,0,4,1,1]: deliver(r)
	ck(m.runs == 228 and m.balls == 300 and m.match_card.bat[6].r == 27 and not m.match_card.bat[6].out and m.match_card.bat[8].r == 7 and not m.match_card.bat[8].out, "George's final-over four leaves Desmond 27 not out")
	await finish(CAN,"loss",228,7,300,61449,"Canada finished 228/7 in 50 overs. England won by 51 runs after Sunil was run out for 30. Desmond finished 27 not out.")
	clear_stale_banner()
	await shot("story-148-gros-islet-honest-loss-844")
	ck(not campaign.is_unlocked(SL) and press("RETRY"), "Gros Islet historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	over([6,6,6,6,6,6])
	deliver(6)
	await finish(CAN,"win",285,6,289,62199,"Canada finished 228/7 in 50 overs. England won by 51 runs after Sunil was run out for 30. Desmond finished 27 not out.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Gros Islet rewrite is explicit and retains England's real 51-run win")
	ck(campaign.is_unlocked(SL) and not campaign.is_unlocked(ENG) and press("MAP") and map._chapter == ODI and map._current == CAN and not map._reward.visible, "Gros Islet alternate pays 750 and opens only Sharjah")

	start_level(SL, T20)
	ck(map._city.tooltip_text == "Sharjah, United Arab Emirates" and map._venue.text == "Sharjah Cricket Stadium" and map._matchup.text == "Sri Lanka vs Bangladesh" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +755 coins", "Sharjah daylight map and reward")
	ck(press("PLAY"), "Sharjah launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 148 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 172 and m.story.active_participants() == {"striker":"Charith","partner":"Bhanuka","bowler":"Shakib"}, "Sharjah exact 24-off-24 checkpoint and daylight scene")
	ck("Charith" in m.match_card.names and "Bhanuka" in m.match_card.names and "Dasun" in m.match_card.names and "Shakib" in m.match_card.bowl_names and "Mustafizur" in m.match_card.bowl_names, "Sharjah display names stay first-name only")
	clear_stale_banner()
	await shot("story-149-sharjah-start-844")
	for r in [1,2,1,0]: deliver(r)
	deliver(6)
	ck(m.runs == 158 and m.balls == 101 and m.match_card.bat[2].r == 72 and m.match_card.bat[2].six == 1, "Charith's six cuts Sharjah to 14 off 19")
	clear_stale_banner()
	await shot("story-149-sharjah-charith-six-844")
	deliver(1)
	m.next_ball()
	ck(m.runs == 159 and m.balls == 102 and m.match_card.bat[2].r == 73 and m.match_card.bat[5].r == 48 and m.story.active_participants() == {"striker":"Charith","partner":"Bhanuka","bowler":"Mustafizur"}, "Shakib's 17th leaves Charith facing Mustafizur")
	for r in [0,1,0,2,1,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 163 and m.balls == 108 and m.match_card.bat[2].r == 74 and m.match_card.bat[5].r == 51 and m.story.active_participants() == {"striker":"Bhanuka","partner":"Charith","bowler":"Nasum"}, "Mustafizur's 18th leaves Bhanuka facing Nasum")
	deliver(2)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 5 and m.match_card.bat[5].out and m.match_card.bat[5].r == 53 and m.story.active_participants().striker == "Dasun", "Bhanuka is bowled for 53; Dasun enters")
	deliver(1)
	deliver(2)
	deliver(4)
	ck(m.runs == 172 and m.balls == 113 and m.match_card.bat[2].r == 80 and not m.match_card.bat[2].out and m.match_card.bat[6].r == 1 and not m.match_card.bat[6].out, "Charith's winning four finishes him 80 not out")
	await finish(SL,"win",172,5,113,62954,"Sri Lanka reached 172/5 in 18.5 overs and won by five wickets. Bhanuka made 53 and Charith hit the winning four to finish 80 not out.")
	clear_stale_banner()
	await shot("story-149-sharjah-win-844")
	ck(campaign.is_unlocked(ENG) and press("MAP") and map._chapter == T20 and map._current == SL and not map._reward.visible, "Sharjah historical win pays 755 and opens Kolkata")

	start_level(ENG, T20)
	ck(map._city.tooltip_text == "Kolkata, India" and map._venue.text == "Eden Gardens" and map._matchup.text == "England vs Scotland" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +760 coins", "Kolkata dusk map and reward")
	ck(press("PLAY"), "Kolkata launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 132 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 153 and m.story.active_participants() == {"striker":"Sam","partner":"Tom","bowler":"Brad"}, "Kolkata exact 21-off-24 checkpoint and dusk scene")
	ck(m.story.level.bowling_xi[1] == "Michael" and m.story.level.bowling_xi[5] == "Leask" and m.match_card.names[3] == "Tom" and m.match_card.names[5] == "Sam", "Kolkata collision keeps Michael and Leask exact")
	ck("Will" in m.match_card.names and "Brad" in m.match_card.bowl_names and "Mark" in m.match_card.bowl_names and "Matthew" in m.story.level.bowling_xi, "Kolkata display names stay exact")
	clear_stale_banner()
	await shot("story-150-kolkata-start-844")
	var raw_150: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/data/raw/1512741.json"))
	var sam_wicket: Dictionary = raw_150.innings[1].overs[16].deliveries[0].wickets[0]
	ck(raw_150.innings[1].overs[16].deliveries[0].bowler == "BTJ Wheal" and sam_wicket.kind == "caught" and sam_wicket.player_out == "SM Curran" and sam_wicket.fielders[0].name == "MH Cross", "Raw records Sam caught off Brad; Matthew takes the catch")
	deliver(0,"",true,"caught")
	ck(m.wickets == 5 and m.match_card.bat[5].out and m.match_card.bat[5].r == 28 and m.match_card.figures[0].w == 1 and m.story.active_participants().striker == "Will", "Sam is caught off Brad, never caught and bowled")
	for r in [0,0]: deliver(r)
	deliver(0,"W")
	deliver(2)
	deliver(0)
	deliver(2)
	m.next_ball()
	ck(m.runs == 137 and m.balls == 102 and m.match_card.extras.W == 1 and m.match_card.bat[6].r == 4 and m.story.active_participants() == {"striker":"Tom","partner":"Will","bowler":"Mark"}, "Brad's 17th leaves Tom facing Mark")
	for r in [1,1,4,1,0,1]: deliver(r)
	m.next_ball()
	ck(m.runs == 145 and m.balls == 108 and m.match_card.bat[3].r == 63 and m.match_card.bat[6].r == 6 and m.story.active_participants() == {"striker":"Will","partner":"Tom","bowler":"Brad"}, "Mark's 18th leaves Will facing Brad")
	deliver(6)
	ck(m.runs == 151 and m.balls == 109 and m.match_card.bat[6].r == 12 and m.match_card.bat[6].six == 1, "Will's six leaves two to win")
	clear_stale_banner()
	await shot("story-150-kolkata-will-six-844")
	deliver(4)
	ck(m.runs == 155 and m.balls == 110 and m.match_card.bat[3].r == 63 and not m.match_card.bat[3].out and m.match_card.bat[6].r == 16 and not m.match_card.bat[6].out, "Will's winning four finishes him 16 not out")
	await finish(ENG,"win",155,5,110,63714,"England reached 155/5 in 18.2 overs and won by five wickets. Tom finished 63 not out, and Will hit a six and the winning four to finish 16 not out.")
	clear_stale_banner()
	await shot("story-150-kolkata-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == ENG and ("T20 74/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Kolkata pays 760 and returns to Map; T20 74 cleared")
	map._tabs[ODI].pressed.emit()
	ck(("ODI 25/%d" % odi_total) in map._progress.text, "Gros Islet leaves ODI 25 cleared")
	print("CHASE PATHS 148-150: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
