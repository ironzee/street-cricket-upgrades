extends SceneTree
## T20 regulation paths for Levels 160-162. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const COL := "sa-ind-2012-colombo"
const ENG := "eng-nz-2010-gros-islet"
const WI := "wi-ind-2009-london"
const JHB := "sa-wi-2007-johannesburg"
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
	ck(campaign.route_length() >= 162 and campaign.level_number(COL) == 160 and campaign.level_number(ENG) == 161 and campaign.level_number(WI) == 162 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 160-162 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 86 and odi_total >= 25 and (campaign.route_length() != 162 or (t20_total == 86 and odi_total == 25)), "Level 162 totals: TOUR 51, T20 86, ODI 25")
	for id in [COL,ENG,WI]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,160):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 70779 and campaign.is_unlocked(COL) and not campaign.is_unlocked(ENG) and not campaign.is_unlocked(WI), "Level 159 opens only Colombo")
	select_level(JHB)
	ck(map._current == JHB and not map._action.disabled and campaign.is_cleared(JHB) and not map._reward.visible, "Verified Johannesburg gate remains cleared")

	start_level(COL)
	ck(map._city.tooltip_text == "Colombo, Sri Lanka" and map._venue.text == "R Premadasa Stadium" and map._matchup.text == "South Africa vs India" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +810 coins", "Colombo night map and reward")
	ck(press("PLAY"), "Colombo launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 113 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 153 and m.story.active_participants() == {"striker":"Robin","partner":"Farhaan","bowler":"Lakshmipathy"}, "Colombo exact 40-off-24 checkpoint and night scene")
	ck(m.match_card.names[4] == "JP" and m.match_card.names[6] == "Robin" and m.story.level.bowling_xi[8] == "Ravichandran" and m.story.level.bowling_xi[9] == "Lakshmipathy", "Colombo keeps JP, Robin, Ravichandran and Lakshmipathy exact")
	clear_stale_banner()
	await shot("story-160-colombo-start-844")
	deliver(4)
	deliver(1,"LB")
	deliver(2)
	deliver(1,"LB")
	deliver(1)
	deliver(4)
	m.next_ball()
	ck(m.runs == 126 and m.balls == 102 and m.match_card.extras.LB == 2 and m.match_card.bat[6].r == 9 and m.match_card.bat[5].r == 13 and m.story.active_participants() == {"striker":"Robin","partner":"Farhaan","bowler":"Zaheer"}, "Lakshmipathy's 17th keeps both leg byes team-only")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[5].out and m.match_card.bat[5].r == 13, "Zaheer removes Farhaan in the 18th")
	m.swap_strike()
	deliver(0,"",true,"bowled")
	ck(m.wickets == 7 and m.match_card.bat[6].out and m.match_card.bat[6].r == 10, "Zaheer bowls Robin two balls later")
	deliver(0)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 129 and m.balls == 108 and m.match_card.bat[8].r == 1 and m.match_card.bat[7].r == 1 and m.story.active_participants() == {"striker":"Albie","partner":"Johan","bowler":"Ravichandran"}, "Zaheer's 18th leaves Albie facing Ravichandran")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(6)
	ck(m.runs == 138 and m.balls == 112 and m.match_card.bat[8].r == 8 and m.match_card.bat[8].six == 1, "Johan's six answers Ravichandran in the 19th")
	clear_stale_banner()
	await shot("story-160-colombo-johan-six-844")
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[8].out and m.match_card.bat[8].r == 8, "Ravichandran removes Johan straight after the six")
	m.swap_strike()
	deliver(1)
	m.next_ball()
	ck(m.runs == 139 and m.balls == 114 and m.match_card.bat[7].r == 4 and m.story.active_participants() == {"striker":"Albie","partner":"Dale","bowler":"Lakshmipathy"}, "Ravichandran's 19th leaves Albie facing Lakshmipathy")
	deliver(6)
	ck(m.runs == 145 and m.balls == 115 and m.match_card.bat[7].r == 10 and m.match_card.bat[7].six == 1, "Albie's six opens the 20th")
	deliver(0,"",true,"bowled")
	ck(m.wickets == 9 and m.match_card.bat[7].out and m.match_card.bat[7].r == 10, "Lakshmipathy bowls Albie")
	deliver(0)
	deliver(6)
	deliver(0,"",true,"bowled")
	ck(m.runs == 151 and m.balls == 119 and m.wickets == 10 and m.match_card.bat[10].out and m.match_card.bat[10].r == 6 and m.match_card.bat[9].r == 0 and not m.match_card.bat[9].out, "Morne's six then bowled ends South Africa 151 all out")
	await finish(COL,"loss",151,10,119,70779,"South Africa were bowled out for 151 in 19.5 overs. India won by one run after Lakshmipathy bowled Albie and Morne in the last over.")
	clear_stale_banner()
	await shot("story-160-colombo-honest-loss-844")
	ck(not campaign.is_unlocked(ENG) and press("RETRY"), "Colombo historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(6)
	await finish(COL,"win",155,5,103,71589,"South Africa were bowled out for 151 in 19.5 overs. India won by one run after Lakshmipathy bowled Albie and Morne in the last over.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Colombo rewrite is explicit and retains India's real one-run win")
	ck(campaign.is_unlocked(ENG) and not campaign.is_unlocked(WI) and press("MAP") and map._chapter == T20 and map._current == COL and not map._reward.visible, "Colombo alternate pays 810 and opens only Gros Islet")

	start_level(ENG)
	ck(map._city.tooltip_text == "Gros Islet, Saint Lucia" and map._venue.text == "Beausejour Stadium" and map._matchup.text == "England vs New Zealand" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +815 coins", "Gros Islet daylight map and reward")
	ck(press("PLAY"), "Gros Islet launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 123 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 150 and m.story.active_participants() == {"striker":"Eoin","partner":"Tim","bowler":"Kyle"}, "Gros Islet exact 27-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[1] == "Lumb" and m.match_card.names[7] == "Michael" and m.match_card.names[10] == "Ryan" and "Shane" in m.match_card.bowl_names, "Gros Islet keeps Lumb, Michael, Ryan and Shane exact")
	clear_stale_banner()
	await shot("story-161-gros-islet-start-844")
	deliver(4)
	deliver(1)
	deliver(2)
	deliver(4)
	deliver(2)
	deliver(1)
	m.next_ball()
	ck(m.runs == 137 and m.balls == 102 and m.match_card.bat[4].r == 38 and m.match_card.bat[6].r == 10 and m.story.active_participants() == {"striker":"Tim","partner":"Eoin","bowler":"Shane"}, "Kyle's 17th leaves Tim facing Shane")
	deliver(2)
	deliver(1)
	deliver(2)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[4].out and m.match_card.bat[4].r == 40, "Shane removes Eoin in the 18th")
	m.swap_strike()
	deliver(4)
	ck(m.runs == 146 and m.balls == 108 and m.match_card.bat[6].r == 17 and m.match_card.bat[6].four == 2, "Tim's crossed-strike four closes Shane's 18th")
	clear_stale_banner()
	await shot("story-161-gros-islet-tim-four-844")
	m.next_ball()
	ck(m.story.active_participants() == {"striker":"Michael","partner":"Tim","bowler":"Nathan"}, "Shane's 18th leaves Michael facing Nathan")
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 0, "Nathan removes Michael in the 19th")
	m.swap_strike()
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(0)
	m.next_ball()
	ck(m.runs == 149 and m.balls == 114 and m.match_card.bat[6].r == 19 and m.match_card.bat[8].r == 1 and m.story.active_participants() == {"striker":"Tim","partner":"Graeme","bowler":"Kyle"}, "Nathan's 19th leaves Tim facing Kyle")
	deliver(4)
	ck(m.runs == 153 and m.balls == 115 and m.match_card.bat[6].r == 23 and not m.match_card.bat[6].out and m.match_card.bat[8].r == 1 and not m.match_card.bat[8].out, "Tim's first-ball four wins it in the 20th")
	await finish(ENG,"win",153,7,115,72404,"England reached 153/7 in 19.1 overs and won by three wickets. Tim hit the winning four off the first ball of the last over.")
	clear_stale_banner()
	await shot("story-161-gros-islet-win-844")
	ck(campaign.is_unlocked(WI) and press("MAP") and map._chapter == T20 and map._current == ENG and not map._reward.visible, "Gros Islet historical win pays 815 and opens London")

	start_level(WI)
	ck(map._city.tooltip_text == "London, England" and map._venue.text == "Lord's" and map._matchup.text == "West Indies vs India" and map._lighting.text == "Rooftop lighting: Golden hour" and map._reward.text == "First clear: +820 coins", "London golden-hour map and reward")
	ck(press("PLAY"), "London launches")
	ck(m.tod_name == "golden" and m.TOTAL_BALLS == 120 and m.runs == 115 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 154 and m.story.active_participants() == {"striker":"Shivnarine","partner":"Dwayne","bowler":"Ishant"}, "London exact 39-off-24 checkpoint and golden-hour scene")
	ck(m.match_card.names[3] == "Dwayne" and m.match_card.names[4] == "Shivnarine" and m.story.level.bowling_xi[7] == "Harbhajan" and m.story.level.bowling_xi[9] == "Ishant", "London keeps Dwayne, Shivnarine, Harbhajan and Ishant exact")
	clear_stale_banner()
	await shot("story-162-london-start-844")
	deliver(1)
	deliver(2)
	deliver(6)
	ck(m.runs == 124 and m.balls == 99 and m.match_card.bat[3].r == 49 and m.match_card.bat[3].six == 1, "Dwayne's six answers Ishant in the 17th")
	clear_stale_banner()
	await shot("story-162-london-dwayne-six-844")
	deliver(2)
	deliver(1)
	deliver(4)
	m.next_ball()
	ck(m.runs == 131 and m.balls == 102 and m.match_card.bat[3].r == 52 and m.match_card.bat[4].r == 7 and m.story.active_participants() == {"striker":"Dwayne","partner":"Shivnarine","bowler":"Harbhajan"}, "Ishant's 17th lifts Dwayne to fifty and leaves him facing Harbhajan")
	deliver(0)
	deliver(4)
	deliver(2)
	deliver(1)
	deliver(4)
	deliver(4)
	m.next_ball()
	ck(m.runs == 146 and m.balls == 108 and m.match_card.bat[3].r == 59 and m.match_card.bat[4].r == 15 and m.story.active_participants() == {"striker":"Dwayne","partner":"Shivnarine","bowler":"Zaheer"}, "Harbhajan's 18th leaves Dwayne facing Zaheer")
	deliver(1)
	deliver(2)
	deliver(1)
	deliver(6)
	ck(m.runs == 156 and m.balls == 112 and m.match_card.bat[3].r == 66 and not m.match_card.bat[3].out and m.match_card.bat[3].six == 2 and m.match_card.bat[4].r == 18 and not m.match_card.bat[4].out, "Dwayne's winning six finishes him 66 not out")
	await finish(WI,"win",156,3,112,73224,"West Indies reached 156/3 in 18.4 overs and won by seven wickets. Dwayne hit the winning six to finish 66 not out, with Shivnarine on 18 not out.")
	clear_stale_banner()
	await shot("story-162-london-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == WI and ("T20 86/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "London pays 820 and returns to Map; T20 86 cleared")
	print("CHASE PATHS 160-162: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
