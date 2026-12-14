extends SceneTree
## T20 regulation paths for Levels 190-192. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const ALA := "png-sco-2021-al-amarat"
const NOT := "sl-aus-2009-nottingham"
const DAL := "ned-nep-2024-dallas"
const DUB := "sa-wi-2021-dubai"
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
	ck(campaign.route_length() >= 192 and campaign.level_number(ALA) == 190 and campaign.level_number(NOT) == 191 and campaign.level_number(DAL) == 192 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 190-192 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 116 and odi_total >= 25 and (campaign.route_length() != 192 or (t20_total == 116 and odi_total == 25)), "Level 192 totals: TOUR 51, T20 116, ODI 25")
	for id in [ALA,NOT,DAL]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,190):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 97254 and campaign.is_unlocked(ALA) and not campaign.is_unlocked(NOT) and not campaign.is_unlocked(DAL), "Level 189 opens only Al Amarat")
	select_level(DUB)
	ck(map._current == DUB and not map._action.disabled and campaign.is_cleared(DUB) and not map._reward.visible, "Verified Dubai gate remains cleared")

	start_level(ALA)
	ck(map._city.tooltip_text == "Al Amarat, Oman" and map._venue.text == "Al Amerat Cricket Ground" and map._matchup.text == "Papua New Guinea vs Scotland" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +960 coins", "Al Amarat daylight map and reward")
	ck(press("PLAY"), "Al Amarat launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 120 and m.wickets == 6 and m.balls == 96 and m.flow.chase_target == 166 and m.story.active_participants() == {"striker":"Kiplin","partner":"Norman","bowler":"Mark"}, "Al Amarat exact 46-off-24 checkpoint and daylight scene; Kiplin faces after Norman's 16.6 dot and the over change")
	ck(m.match_card.names[7] == "Kiplin" and m.match_card.names[6] == "Norman" and m.match_card.names[8] == "Chad" and m.match_card.names[9] == "Nosaina" and m.match_card.names[10] == "Kabua" and m.story.level.bowling_xi[7] == "Mark" and m.story.level.bowling_xi[8] == "Josh" and m.story.level.bowling_xi[10] == "Brad", "Al Amarat keeps Kiplin, Norman, Chad, Nosaina, Kabua, Mark, Josh and Brad exact")
	clear_stale_banner()
	await shot("story-190-al-amarat-start-844")
	deliver(0)
	deliver(0,"",true,"stumped")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 18, "Mark stumps Kiplin in the 17th; not crossed, so Chad faces")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 124 and m.balls == 102 and m.match_card.bat[8].r == 2 and m.match_card.bat[6].r == 45 and m.story.active_participants() == {"striker":"Norman","partner":"Chad","bowler":"Josh"}, "Mark's 17th leaves Norman facing Josh")
	deliver(1)
	deliver(1,"LB")
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[6].out and m.match_card.bat[6].r == 47, "Josh removes Norman for 47 on the last ball of the 18th; not crossed")
	m.next_ball()
	ck(m.runs == 128 and m.balls == 108 and m.match_card.extras.LB == 1 and m.story.active_participants() == {"striker":"Chad","partner":"Nosaina","bowler":"Brad"}, "Josh's leg bye stays team-only and the over-boundary swap seats Chad against Brad")
	deliver(4)
	deliver(1)
	deliver(1)
	# Chad's single is completed, but Nosaina is run out at the non-striker's end: pre-swap
	# seats Nosaina for the dismissal bookkeeping while delivery_striker stays pinned to
	# Chad, then the swap-back leaves Chad facing 19.5 with Kabua the new partner.
	m.swap_strike()
	m.match_card.delivery_striker = m.match_card.partner
	m.last_return = {"end": 1.0}
	m.cur_wide = false
	m.cur_noball = false
	m.running_extra = ""
	m.trial_live = false
	m.contacted = false
	m.runs_started = true
	m.end_ball(1, true, "run out")
	ck(m.wickets == 9 and m.match_card.bat[9].out and m.match_card.bat[9].r == 1 and m.match_card.bat[8].r == 9, "Nosaina run out as the non-striker on the completed single; Chad keeps his run")
	m.swap_strike()
	ck(m.story.active_participants() == {"striker":"Chad","partner":"Kabua","bowler":"Brad"}, "Chad faces with Kabua the new partner")
	clear_stale_banner()
	await shot("story-190-al-amarat-run-out-844")
	deliver(1)
	deliver(6)
	m.next_ball()
	ck(m.runs == 142 and m.balls == 114 and m.match_card.bat[8].r == 10 and m.match_card.bat[10].r == 6 and m.story.active_participants() == {"striker":"Chad","partner":"Kabua","bowler":"Josh"}, "Brad's 19th goes for 13 and leaves Chad facing Josh")
	deliver(0)
	deliver(6)
	deliver(0,"",true,"caught")
	ck(m.wickets == 10 and m.match_card.bat[8].out and m.match_card.bat[8].r == 16 and m.match_card.bat[10].r == 6 and not m.match_card.bat[10].out, "Josh ends it all out in the 20th; Kabua unbeaten on six")
	await finish(ALA,"loss",148,10,117,97254,"Papua New Guinea were bowled out for 148 in 19.3 overs and lost by 17 runs. Norman Vanua's 47 and late hitting from Chad Soper were not enough as Josh Davey took four for 18 and Scotland defended 165.")
	clear_stale_banner()
	await shot("story-190-al-amarat-honest-loss-844")
	ck(not campaign.is_unlocked(NOT) and press("RETRY"), "Al Amarat historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(6)
	deliver(6)
	deliver(4)
	await finish(ALA,"win",172,6,105,98214,"Papua New Guinea were bowled out for 148 in 19.3 overs and lost by 17 runs. Norman Vanua's 47 and late hitting from Chad Soper were not enough as Josh Davey took four for 18 and Scotland defended 165.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Al Amarat rewrite is explicit and retains Scotland's real 17-run win")
	ck(campaign.is_unlocked(NOT) and press("MAP") and map._chapter == T20 and map._current == ALA and not map._reward.visible, "Al Amarat alternate pays 960 and opens Nottingham")

	start_level(NOT)
	ck(map._city.tooltip_text == "Nottingham, England" and map._venue.text == "Trent Bridge" and map._matchup.text == "Sri Lanka vs Australia" and map._lighting.text == "Rooftop lighting: Golden hour" and map._reward.text == "First clear: +965 coins", "Nottingham golden-hour map and reward")
	ck(press("PLAY"), "Nottingham launches")
	ck(m.tod_name == "golden" and m.TOTAL_BALLS == 120 and m.runs == 127 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 160 and m.story.active_participants() == {"striker":"Chamara","partner":"Kumar","bowler":"Brett"}, "Nottingham exact 33-off-24 checkpoint and golden-hour scene; Chamara faces after his 16.6 single and the over change cancel")
	ck(m.match_card.names[4] == "Chamara" and m.match_card.names[2] == "Kumar" and m.match_card.names[5] == "Jehan" and m.story.level.bowling_xi[8] == "Brett" and m.story.level.bowling_xi[10] == "Bracken" and m.story.level.bowling_xi[7] == "Mitchell" and m.story.level.bowling_xi[5] == "Hussey" and m.story.level.bowling_xi[9] == "Hauritz", "Nottingham keeps Chamara, Kumar, Jehan, Brett, Bracken, Mitchell, Hussey and Hauritz exact")
	clear_stale_banner()
	await shot("story-191-nottingham-start-844")
	deliver(0,"",true,"caught")
	ck(m.wickets == 4 and m.match_card.bat[4].out and m.match_card.bat[4].r == 11, "Brett removes Chamara first ball of the 17th; not crossed, so Jehan faces")
	deliver(0)
	deliver(0)
	deliver(0)
	deliver(0,"W")
	deliver(2)
	deliver(6)
	m.next_ball()
	ck(m.runs == 136 and m.balls == 102 and m.match_card.extras.W == 1 and m.match_card.bat[5].r == 8 and m.match_card.bat[2].r == 47 and m.story.active_participants() == {"striker":"Kumar","partner":"Jehan","bowler":"Nathan"}, "Brett's wide stays team-only; his 17th leaves Kumar facing Nathan")
	deliver(1)
	deliver(1)
	deliver(0,"W")
	deliver(1)
	deliver(1)
	deliver(4)
	deliver(1)
	m.next_ball()
	ck(m.runs == 146 and m.balls == 108 and m.match_card.extras.W == 2 and m.match_card.bat[2].r == 54 and m.match_card.bat[5].r == 10 and m.story.active_participants() == {"striker":"Kumar","partner":"Jehan","bowler":"Brett"}, "Nathan's wide stays team-only; his 18th leaves Kumar facing Brett")
	deliver(1)
	deliver(0)
	deliver(6)
	ck(m.runs == 153 and m.balls == 111 and m.match_card.bat[5].r == 16 and m.match_card.bat[5].six == 2, "Jehan's six answers Brett in the 19th")
	clear_stale_banner()
	await shot("story-191-nottingham-jehan-six-844")
	deliver(0,"W")
	deliver(0)
	deliver(4)
	deliver(1)
	m.next_ball()
	ck(m.runs == 159 and m.balls == 114 and m.match_card.extras.W == 3 and m.match_card.bat[2].r == 55 and m.match_card.bat[5].r == 21 and m.story.active_participants() == {"striker":"Jehan","partner":"Kumar","bowler":"Mitchell"}, "Brett's second wide stays team-only; his 19th leaves Jehan facing Mitchell with one needed")
	deliver(0,"W")
	ck(m.runs == 160 and m.balls == 114 and m.match_card.extras.W == 4 and m.match_card.bat[2].r == 55 and not m.match_card.bat[2].out and m.match_card.bat[5].r == 21 and not m.match_card.bat[5].out, "Mitchell's wide is the winning run; zero legal balls in the 20th")
	await finish(NOT,"win",160,4,114,99179,"Sri Lanka reached 160 for four in 19 overs and won by six wickets. Kumar Sangakkara finished 55 not out and Jehan Mubarak 21 not out, the winning run coming off a Mitchell Johnson wide after Tillakaratne Dilshan's 53.")
	clear_stale_banner()
	await shot("story-191-nottingham-win-844")
	ck(campaign.is_unlocked(DAL) and press("MAP") and map._chapter == T20 and map._current == NOT and not map._reward.visible, "Nottingham pays 965 and opens Dallas")

	start_level(DAL)
	ck(map._city.tooltip_text == "Dallas, TX" and map._venue.text == "Grand Prairie Stadium" and map._matchup.text == "Netherlands vs Nepal" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +970 coins", "Dallas daylight map and reward")
	ck(press("PLAY"), "Dallas launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 84 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 107 and m.story.active_participants() == {"striker":"Max","partner":"Bas","bowler":"Sagar"}, "Dallas exact 23-off-24 checkpoint and daylight scene; Max faces after his 16.6 single and the over change cancel")
	ck(m.match_card.names[1] == "Max" and m.match_card.names[5] == "Bas" and m.story.level.bowling_xi[9] == "Sagar" and m.story.level.bowling_xi[6] == "Sompal" and m.story.level.bowling_xi[10] == "Abinash" and m.story.level.bowling_xi[4] == "Malla", "Dallas keeps Max, Bas, Sagar, Sompal, Abinash and Malla exact")
	clear_stale_banner()
	await shot("story-192-dallas-start-844")
	deliver(1)
	deliver(0)
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(1)
	m.next_ball()
	ck(m.runs == 88 and m.balls == 102 and m.match_card.bat[1].r == 40 and m.match_card.bat[5].r == 4 and m.story.active_participants() == {"striker":"Bas","partner":"Max","bowler":"Sompal"}, "Sagar's 17th leaves Bas facing Sompal")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 94 and m.balls == 108 and m.match_card.bat[1].r == 43 and m.match_card.bat[5].r == 7 and m.story.active_participants() == {"striker":"Max","partner":"Bas","bowler":"Abinash"}, "Sompal's 18th leaves Max facing Abinash")
	deliver(4)
	deliver(6)
	ck(m.runs == 104 and m.balls == 110 and m.match_card.bat[1].r == 53 and m.match_card.bat[1].six == 1, "Max's four and six open Abinash's 19th")
	clear_stale_banner()
	await shot("story-192-dallas-max-six-844")
	deliver(1)
	deliver(4)
	ck(m.runs == 109 and m.balls == 112 and m.match_card.bat[1].r == 54 and not m.match_card.bat[1].out and m.match_card.bat[5].r == 11 and not m.match_card.bat[5].out, "Bas's four wins it in the 19th")
	await finish(DAL,"win",109,4,112,100149,"Netherlands reached 109 for four in 18.4 overs and won by six wickets. Max O'Dowd finished 54 not out and Bas de Leede 11 not out, O'Dowd's four and six off Abinash Bohara settling it after Vikramjit Singh's 22.")
	clear_stale_banner()
	await shot("story-192-dallas-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == DAL and ("T20 116/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Dallas pays 970 and returns to Map; T20 116 cleared")
	print("CHASE PATHS 190-192: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
