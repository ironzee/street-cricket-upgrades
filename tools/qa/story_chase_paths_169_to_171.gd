extends SceneTree
## T20 regulation paths for Levels 169-171. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const ZIM := "zim-aus-2007-cape-town"
const PAK := "pak-nz-2010-barbados"
const SA := "pak-sa-2012-colombo"
const MUM := "wi-eng-2016-mumbai"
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
	ck(campaign.route_length() >= 171 and campaign.level_number(ZIM) == 169 and campaign.level_number(PAK) == 170 and campaign.level_number(SA) == 171 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 169-171 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 95 and odi_total >= 25 and (campaign.route_length() != 171 or (t20_total == 95 and odi_total == 25)), "Level 171 totals: TOUR 51, T20 95, ODI 25")
	for id in [ZIM,PAK,SA]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,169):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 78249 and campaign.is_unlocked(ZIM) and not campaign.is_unlocked(PAK) and not campaign.is_unlocked(SA), "Level 168 opens only Cape Town")
	select_level(MUM)
	ck(map._current == MUM and not map._action.disabled and campaign.is_cleared(MUM) and not map._reward.visible, "Verified Mumbai gate remains cleared")

	start_level(ZIM)
	ck(map._city.tooltip_text == "Cape Town, South Africa" and map._venue.text == "Newlands" and map._matchup.text == "Zimbabwe vs Australia" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +855 coins", "Cape Town night map and reward")
	ck(press("PLAY"), "Cape Town launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 110 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 139 and m.story.active_participants() == {"striker":"Brendan","partner":"Hamilton","bowler":"Brett"}, "Cape Town exact 29-off-24 checkpoint and night scene")
	ck(m.match_card.names[1] == "Brendan" and m.match_card.names[5] == "Hamilton" and m.match_card.names[6] == "Elton" and m.story.level.bowling_xi[7] == "Brett" and m.story.level.bowling_xi[9] == "Nathan", "Cape Town keeps Brendan, Hamilton, Elton, Brett and Nathan exact")
	clear_stale_banner()
	await shot("story-169-cape-town-start-844")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(2)
	deliver(1)
	m.next_ball()
	ck(m.runs == 116 and m.balls == 102 and m.match_card.bat[1].r == 50 and m.match_card.bat[5].r == 22 and m.story.active_participants() == {"striker":"Hamilton","partner":"Brendan","bowler":"Nathan"}, "Brett's 17th lifts Brendan to fifty")
	deliver(1)
	deliver(1)
	deliver(2)
	deliver(0)
	deliver(0)
	deliver(1)
	m.next_ball()
	ck(m.runs == 121 and m.balls == 108 and m.match_card.bat[1].r == 51 and m.match_card.bat[5].r == 26 and m.story.active_participants() == {"striker":"Hamilton","partner":"Brendan","bowler":"Brett"}, "Nathan's 18th leaves Hamilton facing Brett")
	deliver(1)
	deliver(1)
	deliver(0,"",true,"lbw")
	ck(m.wickets == 5 and m.match_card.bat[5].out and m.match_card.bat[5].r == 27, "Brett traps Hamilton in the 19th")
	deliver(1)
	deliver(2)
	deliver(1)
	m.next_ball()
	ck(m.runs == 127 and m.balls == 114 and m.match_card.bat[1].r == 55 and m.match_card.bat[6].r == 1 and m.story.active_participants() == {"striker":"Brendan","partner":"Elton","bowler":"Nathan"}, "Brett's 19th leaves Brendan facing Nathan")
	deliver(4)
	ck(m.runs == 131 and m.balls == 115 and m.match_card.bat[1].r == 59 and m.match_card.bat[1].four == 1, "Brendan's four opens the 20th")
	clear_stale_banner()
	await shot("story-169-cape-town-brendan-four-844")
	deliver(1)
	deliver(2)
	deliver(1)
	deliver(4,"LB")
	ck(m.runs == 139 and m.balls == 119 and m.match_card.extras.LB == 4 and m.match_card.bat[1].r == 60 and not m.match_card.bat[1].out and m.match_card.bat[6].r == 4 and not m.match_card.bat[6].out, "Four leg byes stay team-only and win it with Brendan 60 not out")
	await finish(ZIM,"win",139,5,119,79104,"Zimbabwe reached 139/5 in 19.5 overs and won by five wickets. Brendan Taylor finished 60 not out and the winning runs came from four leg byes in the final over.")
	clear_stale_banner()
	await shot("story-169-cape-town-win-844")
	ck(campaign.is_unlocked(PAK) and press("MAP") and map._chapter == T20 and map._current == ZIM and not map._reward.visible, "Cape Town historical win pays 855 and opens Bridgetown")

	start_level(PAK)
	ck(map._city.tooltip_text == "Bridgetown, Barbados" and map._venue.text == "Kensington Oval" and map._matchup.text == "Pakistan vs New Zealand" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +860 coins", "Bridgetown daylight map and reward")
	ck(press("PLAY"), "Bridgetown launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 101 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 134 and m.story.active_participants() == {"striker":"Salman","partner":"Abdul","bowler":"Shane"}, "Bridgetown exact 33-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[1] == "Salman" and m.match_card.names[6] == "Abdul" and m.match_card.names[7] == "Abdur" and m.story.level.bowling_xi[10] == "Shane" and m.story.level.bowling_xi[8] == "Ian", "Bridgetown keeps Salman, Abdul, Abdur, Shane and Ian exact")
	clear_stale_banner()
	await shot("story-170-barbados-start-844")
	deliver(1)
	deliver(0)
	deliver(0)
	deliver(0)
	deliver(0)
	deliver(6)
	ck(m.runs == 108 and m.balls == 102 and m.match_card.bat[6].r == 28 and m.match_card.bat[6].six == 1, "Abdul's six closes Shane's 17th")
	clear_stale_banner()
	await shot("story-170-barbados-abdul-six-844")
	m.next_ball()
	ck(m.story.active_participants() == {"striker":"Salman","partner":"Abdul","bowler":"Nathan"}, "Shane's 17th leaves Salman facing Nathan")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[6].out and m.match_card.bat[6].r == 29, "Nathan removes Abdul in the 18th")
	m.swap_strike()
	deliver(1)
	m.next_ball()
	ck(m.runs == 112 and m.balls == 108 and m.match_card.bat[1].r == 50 and m.match_card.bat[7].r == 0 and m.story.active_participants() == {"striker":"Salman","partner":"Abdur","bowler":"Kyle"}, "Nathan's 18th leaves Salman facing Kyle")
	deliver(6)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 123 and m.balls == 114 and m.match_card.bat[1].r == 59 and m.match_card.bat[1].six == 1 and m.match_card.bat[7].r == 2 and m.story.active_participants() == {"striker":"Salman","partner":"Abdur","bowler":"Ian"}, "Kyle's 19th leaves Salman facing Ian")
	deliver(0)
	deliver(4)
	deliver(0)
	deliver(4)
	deliver(1,"B")
	ck(m.runs == 132 and m.balls == 119 and m.match_card.extras.B == 1 and m.match_card.bat[1].r == 67, "Ian's bye stays team-only with Salman on 67")
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 2 and m.match_card.bat[1].r == 67 and not m.match_card.bat[1].out, "Abdur caught off the final ball; Salman 67 not out")
	await finish(PAK,"loss",132,7,120,79104,"Pakistan finished 132/7 in 20 overs. New Zealand won by one run as Abdur Rehman was caught off the final ball with Salman Butt 67 not out at the other end.")
	clear_stale_banner()
	await shot("story-170-barbados-honest-loss-844")
	ck(not campaign.is_unlocked(SA) and press("RETRY"), "Bridgetown historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	await finish(PAK,"win",137,5,102,79964,"Pakistan finished 132/7 in 20 overs. New Zealand won by one run as Abdur Rehman was caught off the final ball with Salman Butt 67 not out at the other end.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Bridgetown rewrite is explicit and retains New Zealand's real one-run win")
	ck(campaign.is_unlocked(SA) and press("MAP") and map._chapter == T20 and map._current == PAK and not map._reward.visible, "Bridgetown alternate pays 860 and opens Colombo")

	start_level(SA)
	ck(map._city.tooltip_text == "Colombo, Sri Lanka" and map._venue.text == "R Premadasa Stadium" and map._matchup.text == "Pakistan vs South Africa" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +865 coins", "Colombo dusk map and reward")
	ck(press("PLAY"), "Colombo launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 92 and m.wickets == 7 and m.balls == 96 and m.flow.chase_target == 134 and m.story.active_participants() == {"striker":"Umar","partner":"Gul","bowler":"Albie"}, "Colombo exact 42-off-24 checkpoint and dusk scene")
	ck(m.match_card.names[5] == "Umar" and m.match_card.names[8] == "Gul" and m.match_card.names[9] == "Saeed" and m.story.level.bowling_xi[6] == "Albie" and m.story.level.bowling_xi[9] == "Dale", "Colombo keeps Umar, Gul, Saeed, Albie and Dale exact")
	clear_stale_banner()
	await shot("story-171-colombo-start-844")
	deliver(4)
	deliver(1)
	deliver(1,"NB")
	deliver(1)
	deliver(6)
	ck(m.runs == 106 and m.balls == 100 and m.match_card.extras.NB == 1 and m.match_card.bat[8].r == 20 and m.match_card.bat[8].six == 1, "Gul's six and the no-ball single answer Albie in the 17th")
	clear_stale_banner()
	await shot("story-171-colombo-gul-six-844")
	deliver(4)
	deliver(2)
	m.next_ball()
	ck(m.runs == 112 and m.balls == 102 and m.match_card.bat[5].r == 30 and m.match_card.bat[8].r == 26 and m.story.active_participants() == {"striker":"Umar","partner":"Gul","bowler":"Morne"}, "Albie's 17th leaves Umar facing Morne")
	deliver(1)
	deliver(4)
	deliver(0)
	deliver(0)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 119 and m.balls == 108 and m.match_card.bat[5].r == 32 and m.match_card.bat[8].r == 31 and m.story.active_participants() == {"striker":"Umar","partner":"Gul","bowler":"Dale"}, "Morne's 18th leaves Umar facing Dale")
	deliver(2)
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(0,"W")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[8].out and m.match_card.bat[8].r == 32 and m.match_card.extras.W == 1, "Dale's wide stays team-only; Gul caught on the last ball of the 19th")
	m.next_ball()
	ck(m.runs == 125 and m.balls == 114 and m.match_card.bat[5].r == 36 and m.story.active_participants() == {"striker":"Umar","partner":"Saeed","bowler":"Morne"}, "Dale's 19th leaves Umar facing Morne")
	deliver(0)
	deliver(6)
	deliver(1)
	deliver(4)
	ck(m.runs == 136 and m.balls == 118 and m.match_card.bat[5].r == 43 and not m.match_card.bat[5].out and m.match_card.bat[9].r == 4 and not m.match_card.bat[9].out, "Saeed's first-ball four wins it in the 20th")
	await finish(SA,"win",136,8,118,80829,"Pakistan reached 136/8 in 19.4 overs and won by two wickets. Umar Gul's 32 and Umar Akmal's 43 not out turned the chase after Pakistan slipped to 76 for seven, and Saeed Ajmal hit the winning four.")
	clear_stale_banner()
	await shot("story-171-colombo-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == SA and ("T20 95/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Colombo pays 865 and returns to Map; T20 95 cleared")
	print("CHASE PATHS 169-171: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
