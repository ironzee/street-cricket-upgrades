extends SceneTree
## T20 regulation paths for Levels 142-144. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const COL := "aus-zim-2026-colombo-premadasa"
const NAM := "nam-ned-2021-abu-dhabi"
const NY := "sa-ned-2024-nassau"
const USA := "usa-can-2024-dallas"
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
	ck(campaign.route_length() >= 144 and campaign.level_number(COL) == 142 and campaign.level_number(NAM) == 143 and campaign.level_number(NY) == 144 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 142-144 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 69 and odi_total >= 24 and (campaign.route_length() != 144 or (t20_total == 69 and odi_total == 24)), "Level 144 totals: TOUR 51, T20 69, ODI 24")
	for item in [[COL,T20],[NAM,T20],[NY,T20]]:
		select_level(item[0], item[1])
		ck(map._current == item[0] and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + item[0])
	for n in range(1,142):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 57054 and campaign.is_unlocked(COL) and not campaign.is_unlocked(NAM) and not campaign.is_unlocked(NY), "Level 141 opens only Colombo")
	select_level(USA)
	ck(map._current == USA and not map._action.disabled and campaign.is_cleared(USA) and not map._reward.visible, "Verified Dallas gate remains cleared")

	start_level(COL)
	ck(map._city.tooltip_text == "Colombo, Sri Lanka" and map._venue.text == "R Premadasa Stadium" and map._matchup.text == "Australia vs Zimbabwe" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +720 coins", "Colombo daylight map and reward")
	ck(press("PLAY"), "Colombo launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 122 and m.wickets == 6 and m.balls == 96 and m.flow.chase_target == 170 and m.story.active_participants() == {"striker":"Ben","partner":"Matt","bowler":"Graeme"}, "Colombo exact 48-off-24 checkpoint and daylight scene")
	ck("Ben" in m.match_card.names and "Matt" in m.match_card.names and "Nathan" in m.match_card.names and "Graeme" in m.match_card.bowl_names and "Blessing" in m.match_card.bowl_names, "Colombo display names stay first-name only")
	clear_stale_banner()
	await shot("story-142-colombo-start-844")
	for r in [0,1,1,2,1,2]: deliver(r)
	m.next_ball()
	ck(m.runs == 129 and m.balls == 102 and m.match_card.bat[7].r == 5 and m.match_card.bat[5].r == 58 and m.story.active_participants() == {"striker":"Ben","partner":"Matt","bowler":"Brad"}, "Graeme's 17th closes at 129/6")
	for r in [1,0,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 6 and m.story.active_participants().striker == "Nathan", "Ben is caught in the 18th; Nathan enters")
	for r in [1,4]: deliver(r)
	m.next_ball()
	ck(m.runs == 136 and m.balls == 108 and m.match_card.bat[5].r == 63 and m.story.active_participants() == {"striker":"Nathan","partner":"Matt","bowler":"Blessing"}, "Brad's 18th leaves Nathan facing Blessing")
	for r in [1,0,2]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[5].out and m.match_card.bat[5].r == 65 and m.story.active_participants().striker == "Adam", "Matt is caught for 65 in the 19th")
	deliver(2)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 9 and m.match_card.bat[9].out and m.match_card.bat[9].r == 2 and m.runs == 141 and m.balls == 114, "Blessing's second wicket leaves Australia nine down")
	m.next_ball()
	ck(m.story.active_participants() == {"striker":"Nathan","partner":"Matthew","bowler":"Brad"}, "Blessing's double-wicket over leaves 29 off six")
	clear_stale_banner()
	await shot("story-142-colombo-blessing-double-844")
	deliver(4)
	deliver(1)
	m.last_return = {"end": m.Z_STUMPS}
	deliver(0,"",true,"run out")
	m.last_return = {}
	ck(m.runs == 146 and m.balls == 117 and m.wickets == 10 and m.match_card.bat[10].out and m.match_card.bat[10].r == 0 and m.match_card.bat[10].b == 1 and m.match_card.bat[8].r == 7 and not m.match_card.bat[8].out, "Brad runs out Matthew; Australia finish 146 all out")
	await finish(COL,"loss",146,10,117,57054,"Australia were all out for 146 in 19.3 overs. Zimbabwe won by 23 runs after Brad ran out Matthew. Matt top-scored for Australia with 65.")
	clear_stale_banner()
	await shot("story-142-colombo-honest-loss-844")
	ck(not campaign.is_unlocked(NAM) and press("RETRY"), "Colombo historical loss is unpaid; retry restarts the chase")
	for r in [6,6,6,6,6,6]: deliver(r)
	m.next_ball()
	for r in [6,6]: deliver(r)
	await finish(COL,"win",170,6,104,57774,"Australia were all out for 146 in 19.3 overs. Zimbabwe won by 23 runs after Brad ran out Matthew. Matt top-scored for Australia with 65.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Colombo rewrite is explicit and retains Zimbabwe's real 23-run win")
	ck(campaign.is_unlocked(NAM) and not campaign.is_unlocked(NY) and press("MAP") and map._chapter == T20 and map._current == COL and not map._reward.visible, "Colombo alternate pays 720 and opens only Abu Dhabi")

	start_level(NAM)
	ck(map._city.tooltip_text == "Abu Dhabi, United Arab Emirates" and map._venue.text == "Sheikh Zayed Stadium" and map._matchup.text == "Namibia vs Netherlands" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +725 coins", "Abu Dhabi daylight map and reward")
	ck(press("PLAY"), "Abu Dhabi launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 135 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 165 and m.story.active_participants() == {"striker":"Gerhard","partner":"David","bowler":"Timm"}, "Abu Dhabi exact 30-off-24 checkpoint")
	ck(m.match_card.bat[3].r == 31 and m.match_card.bat[3].b == 19 and m.match_card.bat[4].r == 54 and m.match_card.bat[4].b == 32, "Abu Dhabi starting cards match the raw scorebook")
	ck("Gerhard" in m.match_card.names and "David" in m.match_card.names and "JJ" in m.match_card.names and "Timm" in m.match_card.bowl_names and "Logan" in m.match_card.bowl_names, "Abu Dhabi display names stay first-name only")
	clear_stale_banner()
	await shot("story-143-abu-dhabi-start-844")
	deliver(1)
	deliver(2)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 144 and m.balls == 99 and m.match_card.bat[4].r == 62 and m.match_card.bat[4].six == 1, "David's 17th-over six cuts the ask to 21")
	await shot("story-143-abu-dhabi-david-six-844")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 4 and m.match_card.bat[3].out and m.match_card.bat[3].r == 32 and m.story.active_participants().striker == "JJ", "Gerhard is caught; JJ enters")
	deliver(1)
	m.next_ball()
	ck(m.runs == 146 and m.balls == 102 and m.match_card.bat[4].r == 63 and m.match_card.bat[5].r == 1 and m.story.active_participants() == {"striker":"JJ","partner":"David","bowler":"Fred"}, "Timm's 17th leaves JJ facing Fred")
	deliver(1)
	for r in [0,2,0]: deliver(r)
	deliver(1,"LB")
	ck(m.match_card.bat[4].r == 65 and m.match_card.extras.LB == 1 and m.story.active_participants().striker == "JJ", "Fred's leg bye is team-only and changes strike")
	deliver(0)
	m.next_ball()
	ck(m.runs == 150 and m.balls == 108 and m.story.active_participants() == {"striker":"David","partner":"JJ","bowler":"Logan"}, "Fred's 18th leaves David facing Logan")
	deliver(1)
	var jj_before_wide: int = m.match_card.bat[5].r
	deliver(0,"W")
	deliver(2)
	deliver(0,"W")
	deliver(0)
	deliver(0,"W")
	deliver(2)
	ck(m.runs == 158 and m.balls == 112 and m.match_card.bat[5].r == jj_before_wide + 4 and m.match_card.extras.W == 3 and m.story.active_participants().striker == "JJ", "Logan's three wides are team-only and keep JJ on strike")
	deliver(4)
	clear_stale_banner()
	deliver(4)
	ck(m.runs == 166 and m.balls == 114 and m.match_card.bat[5].r == 14 and m.match_card.bat[5].b == 8 and m.match_card.bat[5].four == 2 and m.match_card.bat[4].r == 66 and m.match_card.bat[4].b == 40 and not m.match_card.bat[4].out, "JJ's consecutive fours finish it; David is 66 not out")
	await finish(NAM,"win",166,4,114,58499,"Namibia reached 166/4 in 19 overs and won by six wickets, its first Men’s T20 World Cup win. David finished 66 not out and JJ hit two closing fours to finish 14 not out.")
	clear_stale_banner()
	await shot("story-143-abu-dhabi-win-844")
	ck(campaign.is_unlocked(NY) and press("MAP") and map._chapter == T20 and map._current == NAM and not map._reward.visible, "Abu Dhabi historical win pays 725 and opens New York")

	start_level(NY)
	ck(map._city.tooltip_text == "New York, NY" and map._venue.text == "Nassau County International Cricket Stadium" and map._matchup.text == "South Africa vs Netherlands" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +730 coins", "New York daylight map and reward")
	ck(press("PLAY"), "New York launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 75 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 104 and m.story.active_participants() == {"striker":"Tristan","partner":"David","bowler":"Bas"}, "New York exact 29-off-24 checkpoint")
	ck(m.match_card.bat[1].out and m.match_card.bat[1].r == 0 and m.match_card.bat[1].b == 0 and m.match_card.bat[0].out and m.match_card.bat[0].r == 3 and m.match_card.bat[0].b == 10 and m.match_card.bat[2].out and m.match_card.bat[2].r == 0 and m.match_card.bat[2].b == 3 and m.match_card.bat[4].out and m.match_card.bat[4].r == 4 and m.match_card.bat[4].b == 7, "New York dismissed cards match the raw scorebook, including Quinton 0(0)")
	ck(m.match_card.bat[5].r == 33 and m.match_card.bat[5].b == 41 and m.match_card.bat[3].r == 31 and m.match_card.bat[3].b == 35, "New York starting cards match the raw scorebook")
	ck("Tristan" in m.match_card.names and "David" in m.match_card.names and "Marco" in m.match_card.names and "Bas" in m.match_card.bowl_names and "Logan" in m.match_card.bowl_names, "New York display names stay first-name only")
	clear_stale_banner()
	await shot("story-144-new-york-start-844")
	deliver(2)
	deliver(0,"",true,"caught")
	ck(m.wickets == 5 and m.match_card.bat[3].out and m.match_card.bat[3].r == 33 and m.story.active_participants().striker == "Marco", "Tristan is caught in the 17th; Marco enters")
	for r in [0,1,1,0]: deliver(r)
	m.next_ball()
	ck(m.runs == 79 and m.balls == 102 and m.match_card.bat[5].r == 34 and m.match_card.bat[6].r == 1 and m.story.active_participants() == {"striker":"David","partner":"Marco","bowler":"Logan"}, "Bas's 17th leaves David facing Logan")
	deliver(0)
	deliver(6)
	deliver(1)
	deliver(2)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 6 and m.match_card.bat[6].out and m.match_card.bat[6].r == 3 and m.match_card.bat[5].r == 41 and m.story.active_participants().striker == "Keshav", "Logan bowls Marco after David's 18th-over six")
	deliver(0)
	m.next_ball()
	ck(m.runs == 88 and m.balls == 108 and m.story.active_participants() == {"striker":"David","partner":"Keshav","bowler":"Bas"}, "Logan's 18th leaves David facing Bas")
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 94 and m.balls == 109 and m.match_card.bat[5].r == 47 and m.match_card.bat[5].six == 2, "David's first 19th-over six leaves ten to win")
	await shot("story-144-new-york-david-six-844")
	deliver(2)
	deliver(0)
	deliver(4)
	clear_stale_banner()
	deliver(6)
	ck(m.runs == 106 and m.balls == 113 and m.match_card.bat[5].r == 59 and m.match_card.bat[5].b == 50 and m.match_card.bat[5].six == 3 and not m.match_card.bat[5].out and m.match_card.bat[7].r == 0 and not m.match_card.bat[7].out, "David's winning six finishes him 59 not out")
	await finish(NY,"win",106,6,113,59229,"South Africa reached 106/6 in 18.5 overs and won by four wickets. David hit the winning six and finished on 59 not out.")
	clear_stale_banner()
	await shot("story-144-new-york-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == NY and ("T20 69/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "New York pays 730 and returns to Map; T20 69 cleared")
	print("CHASE PATHS 142-144: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
