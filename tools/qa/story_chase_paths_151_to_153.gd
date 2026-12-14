extends SceneTree
## T20 regulation paths for Levels 151-153. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const AUS := "aus-nz-2016-dharamsala"
const NED := "ned-nam-2026-delhi"
const NAM := "nam-sco-2021-abu-dhabi"
const ENG := "eng-sco-2026-kolkata"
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
	ck(campaign.route_length() >= 153 and campaign.level_number(AUS) == 151 and campaign.level_number(NED) == 152 and campaign.level_number(NAM) == 153 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 151-153 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 77 and odi_total >= 25 and (campaign.route_length() != 153 or (t20_total == 77 and odi_total == 25)), "Level 153 totals: TOUR 51, T20 77, ODI 25")
	for id in [AUS,NED,NAM]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,151):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 63714 and campaign.is_unlocked(AUS) and not campaign.is_unlocked(NED) and not campaign.is_unlocked(NAM), "Level 150 opens only Dharamsala")
	select_level(ENG)
	ck(map._current == ENG and not map._action.disabled and campaign.is_cleared(ENG) and not map._reward.visible, "Verified Kolkata gate remains cleared")

	start_level(AUS)
	ck(map._city.tooltip_text == "Dharamsala, India" and map._venue.text == "Himachal Pradesh Cricket Association Stadium" and map._matchup.text == "Australia vs New Zealand" and map._lighting.text == "Rooftop lighting: Golden hour" and map._reward.text == "First clear: +765 coins", "Dharamsala golden-hour map and reward")
	ck(press("PLAY"), "Dharamsala launches")
	ck(m.tod_name == "golden" and m.TOTAL_BALLS == 120 and m.runs == 101 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 143 and m.story.active_participants() == {"striker":"Mitchell","partner":"Ashton","bowler":"Santner"}, "Dharamsala exact 42-off-24 checkpoint and golden-hour scene")
	ck(m.story.level.remaining_bowlers[0].name == "Santner" and m.story.level.remaining_bowlers[0].full_name == "Mitchell Santner" and m.story.level.remaining_bowlers[2].name == "Mitchell" and m.story.level.remaining_bowlers[2].full_name == "Mitchell McClenaghan", "Dharamsala collision keeps Santner and Mitchell exact")
	ck("Mitchell" in m.match_card.names and "Ashton" in m.match_card.names and "Santner" in m.match_card.bowl_names and "Mitchell" in m.match_card.bowl_names, "Dharamsala display names stay source-specific")
	clear_stale_banner()
	await shot("story-151-dharamsala-start-844")
	for r in [1,1,0]: deliver(r)
	deliver(6)
	ck(m.runs == 109 and m.balls == 100 and m.match_card.bat[5].r == 20 and m.match_card.bat[5].six == 1, "Mitchell's six cuts Dharamsala to 34 off 20")
	clear_stale_banner()
	await shot("story-151-dharamsala-mitchell-six-844")
	for r in [1,6]: deliver(r)
	m.next_ball()
	ck(m.runs == 116 and m.balls == 102 and m.match_card.bat[5].r == 21 and m.match_card.bat[6].r == 7 and m.match_card.figures[0].b == 6 and m.match_card.figures[0].r == 15 and m.story.active_participants() == {"striker":"Mitchell","partner":"Ashton","bowler":"Ish"}, "Santner's 17th leaves Mitchell facing Ish")
	over([1,1,0,1,1,1])
	ck(m.runs == 121 and m.balls == 108 and m.match_card.bat[5].r == 24 and m.match_card.bat[6].r == 9 and m.match_card.figures[1].b == 6 and m.match_card.figures[1].r == 5 and m.story.active_participants() == {"striker":"Mitchell","partner":"Ashton","bowler":"Mitchell"}, "Ish's 18th leaves Mitchell facing Mitchell")
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[5].out and m.match_card.bat[5].r == 24 and m.match_card.figures[2].w == 1 and m.story.active_participants().striker == "James", "Mitchell McClenaghan removes Mitchell Marsh")
	m.swap_strike()
	deliver(1,"LB")
	deliver(0)
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[6].out and m.match_card.bat[6].r == 9 and m.match_card.figures[2].w == 2, "Mitchell removes Ashton for his second wicket")
	m.swap_strike()
	deliver(1)
	m.next_ball()
	ck(m.runs == 124 and m.balls == 114 and m.match_card.bat[7].r == 2 and m.match_card.figures[2].b == 6 and m.match_card.figures[2].r == 2 and m.story.active_participants() == {"striker":"James","partner":"Nathan","bowler":"Corey"}, "Mitchell's 19th stays separate from Santner and leaves Corey the 20th")
	deliver(0,"",true,"caught")
	m.swap_strike()
	ck(m.wickets == 8 and m.match_card.bat[7].out and m.match_card.bat[7].r == 2 and m.story.active_participants().striker == "Nathan", "Corey removes James in the 20th")
	deliver(1)
	deliver(6)
	deliver(1)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 9 and m.match_card.bat[8].out and m.match_card.bat[8].r == 1 and m.match_card.bat[9].r == 7 and not m.match_card.bat[9].out, "Peter's six keeps Australia alive before Nathan is bowled")
	deliver(2)
	ck(m.runs == 134 and m.balls == 120 and m.match_card.bat[10].r == 2 and not m.match_card.bat[10].out, "Australia finish 134/9")
	await finish(AUS,"loss",134,9,120,63714,"Australia finished 134/9 in 20 overs. New Zealand won by eight runs after Mitchell removed both set batters in the 19th over.")
	clear_stale_banner()
	await shot("story-151-dharamsala-honest-loss-844")
	ck(not campaign.is_unlocked(NED) and press("RETRY"), "Dharamsala historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(6)
	await finish(AUS,"win",143,5,103,64479,"Australia finished 134/9 in 20 overs. New Zealand won by eight runs after Mitchell removed both set batters in the 19th over.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Dharamsala rewrite is explicit and retains New Zealand's real eight-run win")
	ck(campaign.is_unlocked(NED) and not campaign.is_unlocked(NAM) and press("MAP") and map._chapter == T20 and map._current == AUS and not map._reward.visible, "Dharamsala alternate pays 765 and opens only Delhi")

	start_level(NED)
	ck(map._city.tooltip_text == "Delhi, India" and map._venue.text == "Arun Jaitley Stadium" and map._matchup.text == "Netherlands vs Namibia" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +770 coins", "Delhi daylight map and reward")
	ck(press("PLAY"), "Delhi launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 131 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 157 and m.story.active_participants() == {"striker":"Scott","partner":"Bas","bowler":"Ruben"}, "Delhi exact 26-off-24 checkpoint and daylight scene")
	ck("Scott" in m.match_card.names and "Bas" in m.match_card.names and "Ruben" in m.match_card.bowl_names and "Jan" in m.match_card.bowl_names, "Delhi display names stay first-name only")
	clear_stale_banner()
	await shot("story-152-delhi-start-844")
	over([1,0,0,1,4,1])
	ck(m.runs == 138 and m.balls == 102 and m.match_card.bat[4].r == 7 and m.match_card.bat[2].r == 62 and m.story.active_participants() == {"striker":"Scott","partner":"Bas","bowler":"Jan"}, "Ruben's 17th leaves Scott facing Jan")
	deliver(2)
	deliver(6)
	ck(m.runs == 146 and m.balls == 104 and m.match_card.bat[4].r == 15 and m.match_card.bat[4].six == 1, "Scott's six cuts Delhi to 11 off 14")
	clear_stale_banner()
	await shot("story-152-delhi-scott-six-844")
	deliver(2)
	deliver(1)
	deliver(6)
	deliver(4)
	ck(m.runs == 159 and m.balls == 108 and m.match_card.bat[2].r == 72 and not m.match_card.bat[2].out and m.match_card.bat[4].r == 18 and not m.match_card.bat[4].out, "Bas's winning four finishes him 72 not out")
	await finish(NED,"win",159,3,108,65249,"The Netherlands reached 159/3 in 18 overs and won by seven wickets. Bas hit the winning four to finish 72 not out, with Scott on 18 not out.")
	clear_stale_banner()
	await shot("story-152-delhi-win-844")
	ck(campaign.is_unlocked(NAM) and press("MAP") and map._chapter == T20 and map._current == NED and not map._reward.visible, "Delhi historical win pays 770 and opens Abu Dhabi")

	start_level(NAM)
	ck(map._city.tooltip_text == "Abu Dhabi, United Arab Emirates" and map._venue.text == "Sheikh Zayed Stadium" and map._matchup.text == "Namibia vs Scotland" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +775 coins", "Abu Dhabi night map and reward")
	ck(press("PLAY"), "Abu Dhabi launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 93 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 110 and m.story.active_participants() == {"striker":"David","partner":"JJ","bowler":"Mark"}, "Abu Dhabi exact 17-off-24 checkpoint and night scene")
	ck("David" in m.match_card.names and "JJ" in m.match_card.names and "Mark" in m.match_card.bowl_names and "Michael" in m.match_card.bowl_names, "Abu Dhabi display names stay first-name only")
	clear_stale_banner()
	await shot("story-153-abu-dhabi-start-844")
	over([1,1,1,0,0,0])
	ck(m.runs == 96 and m.balls == 102 and m.match_card.bat[4].r == 10 and m.match_card.bat[5].r == 21 and m.story.active_participants() == {"striker":"David","partner":"JJ","bowler":"Michael"}, "Mark's 17th leaves David facing Michael")
	deliver(0)
	deliver(6)
	ck(m.runs == 102 and m.balls == 104 and m.match_card.bat[4].r == 16 and m.match_card.bat[4].six == 1, "David's six cuts Abu Dhabi to eight off 14")
	clear_stale_banner()
	await shot("story-153-abu-dhabi-david-six-844")
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 5 and m.match_card.bat[4].out and m.match_card.bat[4].r == 16 and m.story.active_participants().striker == "Jan", "Michael removes David in the 18th")
	deliver(0)
	deliver(1)
	m.next_ball()
	ck(m.runs == 103 and m.balls == 108 and m.match_card.bat[6].r == 1 and m.story.active_participants() == {"striker":"Jan","partner":"JJ","bowler":"Brad"}, "Michael's 18th leaves Jan facing Brad")
	deliver(1)
	deliver(4)
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[6].out and m.match_card.bat[6].r == 2 and m.story.active_participants().striker == "Pikky", "Brad removes Jan in the 19th")
	for r in [0,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 109 and m.balls == 114 and m.match_card.bat[5].r == 26 and m.story.active_participants() == {"striker":"JJ","partner":"Pikky","bowler":"Safyaan"}, "Brad's 19th leaves JJ facing Safyaan")
	deliver(6)
	ck(m.runs == 115 and m.balls == 115 and m.match_card.bat[5].r == 32 and m.match_card.bat[5].six == 1 and not m.match_card.bat[5].out, "JJ's winning six finishes him 32 not out")
	await finish(NAM,"win",115,6,115,66024,"Namibia reached 115/6 in 19.1 overs and won by four wickets. JJ hit the winning six to finish 32 not out.")
	clear_stale_banner()
	await shot("story-153-abu-dhabi-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == NAM and ("T20 77/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Abu Dhabi pays 775 and returns to Map; T20 77 cleared")
	print("CHASE PATHS 151-153: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
