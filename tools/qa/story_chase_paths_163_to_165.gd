extends SceneTree
## T20 regulation paths for Levels 163-165. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const CT := "eng-sa-2007-cape-town"
const PAK := "pak-ban-2022-adelaide"
const NAM := "nam-ire-2021-sharjah"
const LON := "wi-ind-2009-london"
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
	ck(campaign.route_length() >= 165 and campaign.level_number(CT) == 163 and campaign.level_number(PAK) == 164 and campaign.level_number(NAM) == 165 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 163-165 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 89 and odi_total >= 25 and (campaign.route_length() != 165 or (t20_total == 89 and odi_total == 25)), "Level 165 totals: TOUR 51, T20 89, ODI 25")
	for id in [CT,PAK,NAM]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,163):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 73224 and campaign.is_unlocked(CT) and not campaign.is_unlocked(PAK) and not campaign.is_unlocked(NAM), "Level 162 opens only Cape Town")
	select_level(LON)
	ck(map._current == LON and not map._action.disabled and campaign.is_cleared(LON) and not map._reward.visible, "Verified London gate remains cleared")

	start_level(CT)
	ck(map._city.tooltip_text == "Cape Town, South Africa" and map._venue.text == "Newlands" and map._matchup.text == "England vs South Africa" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +825 coins", "Cape Town night map and reward")
	ck(press("PLAY"), "Cape Town launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 107 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 155 and m.story.active_participants() == {"striker":"Andrew","partner":"Jeremy","bowler":"Johan"}, "Cape Town exact 48-off-24 checkpoint and night scene")
	ck(m.match_card.names[5] == "Andrew" and m.match_card.names[7] == "Dimitri" and m.story.level.bowling_xi[1] == "JP" and m.story.level.bowling_xi[8] == "Johan", "Cape Town keeps Andrew, Dimitri, JP and Johan exact")
	clear_stale_banner()
	await shot("story-163-cape-town-start-844")
	deliver(1)
	deliver(0)
	deliver(1)
	deliver(2)
	deliver(0)
	deliver(1,"LB")
	m.next_ball()
	ck(m.runs == 112 and m.balls == 102 and m.match_card.extras.LB == 1 and m.match_card.bat[5].r == 16 and m.match_card.bat[6].r == 7 and m.story.active_participants() == {"striker":"Andrew","partner":"Jeremy","bowler":"Morne"}, "Johan's 17th keeps the leg bye team-only")
	deliver(1,"LB")
	deliver(0)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[6].out and m.match_card.bat[6].r == 7, "Morne removes Jeremy in the 18th")
	m.swap_strike()
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 115 and m.balls == 108 and m.match_card.extras.LB == 2 and m.match_card.bat[5].r == 17 and m.match_card.bat[7].r == 1 and m.story.active_participants() == {"striker":"Dimitri","partner":"Andrew","bowler":"Johan"}, "Morne's 18th leaves Dimitri facing Johan")
	deliver(4)
	ck(m.runs == 119 and m.balls == 109 and m.match_card.bat[7].r == 5 and m.match_card.bat[7].four == 1, "Dimitri's four opens Johan's 19th")
	clear_stale_banner()
	await shot("story-163-cape-town-dimitri-four-844")
	deliver(1)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 7 and m.match_card.bat[5].out and m.match_card.bat[5].r == 17, "Johan bowls Andrew in the 19th")
	deliver(4)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 126 and m.balls == 114 and m.match_card.bat[7].r == 7 and m.match_card.bat[8].r == 5 and m.story.active_participants() == {"striker":"Dimitri","partner":"Chris","bowler":"Morne"}, "Johan's 19th leaves Dimitri facing Morne")
	deliver(2)
	deliver(4)
	deliver(0)
	deliver(1)
	deliver(1)
	deliver(1)
	ck(m.runs == 135 and m.balls == 120 and m.match_card.bat[7].r == 15 and not m.match_card.bat[7].out and m.match_card.bat[8].r == 6 and not m.match_card.bat[8].out, "Morne's 20th closes England 135/7")
	await finish(CT,"loss",135,7,120,73224,"England finished 135/7 in 20 overs. South Africa won by 19 runs after Johan bowled Andrew in the 19th over.")
	clear_stale_banner()
	await shot("story-163-cape-town-honest-loss-844")
	ck(not campaign.is_unlocked(PAK) and press("RETRY"), "Cape Town historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(6)
	deliver(6)
	await finish(CT,"win",155,5,104,74049,"England finished 135/7 in 20 overs. South Africa won by 19 runs after Johan bowled Andrew in the 19th over.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Cape Town rewrite is explicit and retains South Africa's real 19-run win")
	ck(campaign.is_unlocked(PAK) and not campaign.is_unlocked(NAM) and press("MAP") and map._chapter == T20 and map._current == CT and not map._reward.visible, "Cape Town alternate pays 825 and opens only Adelaide")

	start_level(PAK)
	ck(map._city.tooltip_text == "Adelaide, Australia" and map._venue.text == "Adelaide Oval" and map._matchup.text == "Pakistan vs Bangladesh" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +830 coins", "Adelaide daylight map and reward")
	ck(press("PLAY"), "Adelaide launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 110 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 128 and m.story.active_participants() == {"striker":"Shan","partner":"Haris","bowler":"Shakib"}, "Adelaide exact 18-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[0] == "Mohammad" and m.match_card.names[2] == "Nawaz" and m.match_card.names[3] == "Haris" and m.match_card.names[9] == "Rauf", "Adelaide keeps Mohammad, Nawaz, Haris and Rauf exact")
	clear_stale_banner()
	await shot("story-164-adelaide-start-844")
	deliver(4)
	deliver(2)
	deliver(4)
	ck(m.runs == 120 and m.balls == 99 and m.match_card.bat[4].r == 17 and m.match_card.bat[4].four == 2, "Shan's second four answers Shakib in the 17th")
	clear_stale_banner()
	await shot("story-164-adelaide-shan-four-844")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 4 and m.match_card.bat[3].out and m.match_card.bat[3].r == 31, "Shakib removes Haris in the 17th")
	deliver(0)
	m.next_ball()
	ck(m.runs == 121 and m.balls == 102 and m.match_card.bat[4].r == 18 and m.match_card.bat[5].r == 0 and m.story.active_participants() == {"striker":"Shan","partner":"Iftikhar","bowler":"Mustafizur"}, "Shakib's 17th leaves Shan facing Mustafizur")
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(2)
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 5 and m.match_card.bat[5].out and m.match_card.bat[5].r == 1, "Mustafizur removes Iftikhar off the last ball of the 18th")
	m.next_ball()
	ck(m.runs == 126 and m.balls == 108 and m.match_card.bat[4].r == 22 and m.story.active_participants() == {"striker":"Shan","partner":"Shadab","bowler":"Ebadot"}, "Mustafizur's 18th leaves Shan facing Ebadot")
	deliver(2)
	ck(m.runs == 128 and m.balls == 109 and m.match_card.bat[4].r == 24 and not m.match_card.bat[4].out and m.match_card.bat[6].r == 0 and not m.match_card.bat[6].out, "Shan's first-ball two wins it in the 19th")
	await finish(PAK,"win",128,5,109,74879,"Pakistan reached 128/5 in 18.1 overs and won by five wickets. Shan hit the winning two to finish 24 not out.")
	clear_stale_banner()
	await shot("story-164-adelaide-win-844")
	ck(campaign.is_unlocked(NAM) and press("MAP") and map._chapter == T20 and map._current == PAK and not map._reward.visible, "Adelaide historical win pays 830 and opens Sharjah")

	start_level(NAM)
	ck(map._city.tooltip_text == "Sharjah, United Arab Emirates" and map._venue.text == "Sharjah Cricket Stadium" and map._matchup.text == "Namibia vs Ireland" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +835 coins", "Sharjah daylight map and reward")
	ck(press("PLAY"), "Sharjah launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 100 and m.wickets == 2 and m.balls == 96 and m.flow.chase_target == 126 and m.story.active_participants() == {"striker":"Gerhard","partner":"David","bowler":"Josh"}, "Sharjah exact 26-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[0] == "Craig" and m.match_card.names[2] == "Gerhard" and m.match_card.names[3] == "David" and m.story.level.bowling_xi[9] == "Young", "Sharjah keeps Craig, Gerhard, David and Young exact")
	clear_stale_banner()
	await shot("story-165-sharjah-start-844")
	deliver(0)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 105 and m.balls == 102 and m.match_card.bat[2].r == 38 and m.match_card.bat[3].r == 23 and m.story.active_participants() == {"striker":"Gerhard","partner":"David","bowler":"Simi"}, "Josh's 17th leaves Gerhard facing Simi")
	deliver(2)
	deliver(6)
	ck(m.runs == 113 and m.balls == 104 and m.match_card.bat[2].r == 46 and m.match_card.bat[2].six == 1, "Gerhard's six answers Simi in the 18th")
	clear_stale_banner()
	await shot("story-165-sharjah-gerhard-six-844")
	deliver(1)
	deliver(0,"W")
	deliver(0)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 117 and m.balls == 108 and m.match_card.extras.W == 1 and m.match_card.bat[2].r == 48 and m.match_card.bat[3].r == 24 and m.story.active_participants() == {"striker":"Gerhard","partner":"David","bowler":"Young"}, "Simi's wide stays team-only; Gerhard faces Young")
	deliver(4)
	deliver(1)
	deliver(4)
	ck(m.runs == 126 and m.balls == 111 and m.match_card.bat[2].r == 53 and not m.match_card.bat[2].out and m.match_card.bat[3].r == 28 and not m.match_card.bat[3].out, "David's winning four finishes Gerhard 53 not out")
	await finish(NAM,"win",126,2,111,75714,"Namibia reached 126/2 in 18.3 overs and won by eight wickets. David hit the winning four and Gerhard finished 53 not out.")
	clear_stale_banner()
	await shot("story-165-sharjah-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == NAM and ("T20 89/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Sharjah pays 835 and returns to Map; T20 89 cleared")
	print("CHASE PATHS 163-165: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
