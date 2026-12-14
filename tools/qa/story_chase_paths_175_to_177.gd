extends SceneTree
## T20 regulation paths for Levels 175-177. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const DUR := "eng-nz-2007-durban"
const SLK := "aus-sl-2026-kandy"
const PAK := "pak-eng-2026-kandy"
const IND := "ind-usa-2024-new-york"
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
	ck(campaign.route_length() >= 177 and campaign.level_number(DUR) == 175 and campaign.level_number(SLK) == 176 and campaign.level_number(PAK) == 177 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 175-177 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 101 and odi_total >= 25 and (campaign.route_length() != 177 or (t20_total == 101 and odi_total == 25)), "Level 177 totals: TOUR 51, T20 101, ODI 25")
	for id in [DUR,SLK,PAK]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,175):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 83454 and campaign.is_unlocked(DUR) and not campaign.is_unlocked(SLK) and not campaign.is_unlocked(PAK), "Level 174 opens only Durban")
	select_level(IND)
	ck(map._current == IND and not map._action.disabled and campaign.is_cleared(IND) and not map._reward.visible, "Verified New York gate remains cleared")

	start_level(DUR)
	ck(map._city.tooltip_text == "Durban, South Africa" and map._venue.text == "Kingsmead" and map._matchup.text == "England vs New Zealand" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +885 coins", "Durban daylight map and reward")
	ck(press("PLAY"), "Durban launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 126 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 165 and m.story.active_participants() == {"striker":"Luke","partner":"Owais","bowler":"Jacob"}, "Durban exact 39-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[6] == "Luke" and m.match_card.names[4] == "Owais" and m.match_card.names[7] == "Dimitri" and m.match_card.names[8] == "Chris" and m.match_card.names[9] == "Stuart" and m.story.level.bowling_xi[6] == "Jacob" and m.story.level.bowling_xi[8] == "Shane" and m.story.level.bowling_xi[9] == "Mark", "Durban keeps Luke, Owais, Dimitri, Chris, Stuart, Jacob, Shane and Mark exact")
	clear_stale_banner()
	await shot("story-175-durban-start-844")
	deliver(1)
	deliver(6)
	ck(m.runs == 133 and m.balls == 98 and m.match_card.bat[4].r == 15 and m.match_card.bat[4].six == 1, "Owais's six answers Jacob in the 17th")
	clear_stale_banner()
	await shot("story-175-durban-owais-six-844")
	deliver(1)
	deliver(2)
	deliver(1)
	deliver(0)
	m.next_ball()
	ck(m.runs == 137 and m.balls == 102 and m.match_card.bat[6].r == 19 and m.match_card.bat[4].r == 16 and m.story.active_participants() == {"striker":"Luke","partner":"Owais","bowler":"Mark"}, "Jacob's 17th leaves Luke facing Mark")
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(2)
	deliver(1)
	deliver(2)
	m.next_ball()
	ck(m.runs == 145 and m.balls == 108 and m.match_card.bat[6].r == 23 and m.match_card.bat[4].r == 20 and m.story.active_participants() == {"striker":"Owais","partner":"Luke","bowler":"Shane"}, "Mark's 18th leaves Owais facing Shane")
	deliver(1,"",true,"run out")
	ck(m.wickets == 6 and m.match_card.bat[4].out and m.match_card.bat[4].r == 21 and m.story.active_participants() == {"striker":"Dimitri","partner":"Luke","bowler":"Shane"}, "Owais run out after the completed single; Dimitri faces")
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 0, "Dimitri caught second ball")
	m.swap_strike()
	ck(m.story.active_participants() == {"striker":"Luke","partner":"Chris","bowler":"Shane"}, "Batters crossed on Dimitri's catch; Luke faces")
	deliver(1)
	deliver(1)
	ck(m.match_card.bat[6].r == 24 and m.match_card.bat[8].r == 1, "Luke and Chris trade singles off Shane")
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[6].out and m.match_card.bat[6].r == 24, "Luke caught off Shane")
	m.swap_strike()
	ck(m.story.active_participants() == {"striker":"Chris","partner":"Stuart","bowler":"Shane"}, "Batters crossed on Luke's catch; Chris faces")
	deliver(1)
	m.next_ball()
	ck(m.runs == 149 and m.balls == 114 and m.story.active_participants() == {"striker":"Chris","partner":"Stuart","bowler":"Mark"}, "Shane's 19th leaves Chris facing Mark")
	deliver(0,"W")
	deliver(1)
	deliver(1)
	deliver(2)
	deliver(2)
	deliver(1)
	deliver(2)
	ck(m.runs == 159 and m.balls == 120 and m.match_card.extras.W == 1 and m.match_card.bat[8].r == 8 and not m.match_card.bat[8].out and m.match_card.bat[9].r == 3 and not m.match_card.bat[9].out, "Mark's wide stays team-only; Chris 8 and Stuart 3 close 159/8")
	await finish(DUR,"loss",159,8,120,83454,"England closed on 159/8 in 20 overs and lost by five runs. Shane Bond's 19th over turned the match: Owais Shah was run out after a completed single, and Dimitri Mascarenhas and Luke Wright were caught as New Zealand defended 164.")
	clear_stale_banner()
	await shot("story-175-durban-honest-loss-844")
	ck(not campaign.is_unlocked(SLK) and press("RETRY"), "Durban historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(4)
	await finish(DUR,"win",166,5,103,84339,"England closed on 159/8 in 20 overs and lost by five runs. Shane Bond's 19th over turned the match: Owais Shah was run out after a completed single, and Dimitri Mascarenhas and Luke Wright were caught as New Zealand defended 164.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Durban rewrite is explicit and retains New Zealand's real five-run win")
	ck(campaign.is_unlocked(SLK) and press("MAP") and map._chapter == T20 and map._current == DUR and not map._reward.visible, "Durban alternate pays 885 and opens Kandy")

	start_level(SLK)
	ck(map._city.tooltip_text == "Kandy, Sri Lanka" and map._venue.text == "Pallekele International Cricket Stadium" and map._matchup.text == "Sri Lanka vs Australia" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +890 coins", "Kandy night map and reward")
	ck(press("PLAY"), "Kandy launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 151 and m.wickets == 2 and m.balls == 96 and m.flow.chase_target == 182 and m.story.active_participants() == {"striker":"Pathum","partner":"Pavan","bowler":"Nathan"}, "Kandy exact 31-off-24 checkpoint and night scene")
	ck(m.match_card.names[0] == "Pathum" and m.match_card.names[3] == "Pavan" and m.match_card.names[1] == "Perera" and m.match_card.names[2] == "Kusal" and m.story.level.bowling_xi[9] == "Nathan" and m.story.level.bowling_xi[10] == "Adam", "Kandy keeps Pathum, Pavan, Perera, Kusal, Nathan and Adam exact")
	clear_stale_banner()
	await shot("story-176-kandy-start-844")
	deliver(1)
	deliver(1)
	deliver(2)
	deliver(6)
	deliver(0,"W")
	deliver(6)
	ck(m.runs == 168 and m.balls == 101 and m.match_card.bat[0].r == 88 and m.match_card.bat[0].six == 2 and m.match_card.extras.W == 1, "Pathum's second six answers Nathan in the 17th; wide stays team-only")
	clear_stale_banner()
	await shot("story-176-kandy-pathum-six-844")
	deliver(1)
	m.next_ball()
	ck(m.runs == 169 and m.balls == 102 and m.match_card.bat[0].r == 89 and m.match_card.bat[3].r == 24 and m.story.active_participants() == {"striker":"Pathum","partner":"Pavan","bowler":"Adam"}, "Nathan's 17th leaves Pathum facing Adam")
	deliver(4)
	deliver(0)
	deliver(4)
	deliver(2)
	deliver(1)
	ck(m.match_card.bat[0].r == 100 and not m.match_card.bat[0].out, "Pathum's single brings up a 52-ball hundred")
	deliver(4)
	ck(m.runs == 184 and m.balls == 108 and m.match_card.bat[3].r == 28 and not m.match_card.bat[3].out, "Pavan's boundary seals the chase in the 18th")
	await finish(SLK,"win",184,2,108,85229,"Sri Lanka reached 184/2 in 18 overs and won by eight wickets. Pathum Nissanka finished 100 not out off 52 balls, bringing up his hundred with a single before Pavan Rathnayake's boundary sealed the chase.")
	clear_stale_banner()
	await shot("story-176-kandy-win-844")
	ck(campaign.is_unlocked(PAK) and press("MAP") and map._chapter == T20 and map._current == SLK and not map._reward.visible, "Kandy pays 890 and opens the Super Eight")

	start_level(PAK)
	ck(map._city.tooltip_text == "Kandy, Sri Lanka" and map._venue.text == "Pallekele International Cricket Stadium" and map._matchup.text == "England vs Pakistan" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +895 coins", "Kandy Super Eight night map and reward")
	ck(press("PLAY"), "Kandy Super Eight launches")
	ck(m.tod_name == "night" and m.TOTAL_BALLS == 120 and m.runs == 138 and m.wickets == 5 and m.balls == 96 and m.flow.chase_target == 165 and m.story.active_participants() == {"striker":"Will","partner":"Harry","bowler":"Shaheen"}, "Kandy exact 27-off-24 checkpoint and night scene")
	ck(m.match_card.names[6] == "Will" and m.match_card.names[2] == "Harry" and m.match_card.names[7] == "Jamie" and m.match_card.names[8] == "Liam" and m.match_card.names[9] == "Jofra" and m.story.level.bowling_xi[8] == "Shaheen" and m.story.level.bowling_xi[9] == "Salman" and m.story.level.bowling_xi[7] == "Mohammad", "Kandy Super Eight keeps Will, Harry, Jamie, Liam, Jofra, Shaheen, Salman and Mohammad exact")
	clear_stale_banner()
	await shot("story-177-kandy-start-844")
	deliver(2)
	deliver(4)
	deliver(1)
	deliver(6)
	deliver(4)
	ck(m.runs == 155 and m.balls == 101 and m.match_card.bat[2].r == 100 and not m.match_card.bat[2].out, "Harry's four brings up a 51-ball hundred")
	clear_stale_banner()
	await shot("story-177-kandy-harry-hundred-844")
	deliver(0,"",true,"bowled")
	ck(m.wickets == 6 and m.match_card.bat[2].out and m.match_card.bat[2].r == 100, "Shaheen bowls Harry on the last ball of the 17th")
	m.next_ball()
	ck(m.runs == 155 and m.balls == 102 and m.story.active_participants() == {"striker":"Will","partner":"Jamie","bowler":"Salman"}, "Shaheen's 17th leaves Will facing Salman")
	deliver(0,"W")
	deliver(2)
	deliver(0,"W")
	deliver(0)
	deliver(0)
	deliver(0)
	deliver(0)
	deliver(1)
	m.next_ball()
	ck(m.runs == 160 and m.balls == 108 and m.match_card.extras.W == 2 and m.match_card.bat[6].r == 28 and m.story.active_participants() == {"striker":"Will","partner":"Jamie","bowler":"Mohammad"}, "Salman's wides stay team-only; his 18th leaves Will facing Mohammad")
	deliver(0,"",true,"bowled")
	ck(m.wickets == 7 and m.match_card.bat[6].out and m.match_card.bat[6].r == 28 and m.story.active_participants() == {"striker":"Liam","partner":"Jamie","bowler":"Mohammad"}, "Mohammad bowls Will; Liam faces")
	deliver(1)
	deliver(0)
	deliver(0)
	deliver(0,"",true,"stumped")
	ck(m.wickets == 8 and m.match_card.bat[7].out and m.match_card.bat[7].r == 0 and m.story.active_participants() == {"striker":"Jofra","partner":"Liam","bowler":"Mohammad"}, "Jamie stumped; Jofra faces")
	deliver(1)
	m.next_ball()
	ck(m.runs == 162 and m.balls == 114 and m.match_card.bat[8].r == 1 and m.match_card.bat[9].r == 1 and m.story.active_participants() == {"striker":"Jofra","partner":"Liam","bowler":"Salman"}, "Mohammad's 19th leaves Jofra facing Salman")
	deliver(4)
	ck(m.runs == 166 and m.balls == 115 and m.match_card.bat[9].r == 5 and not m.match_card.bat[9].out and m.match_card.bat[8].r == 1 and not m.match_card.bat[8].out, "Jofra's first-ball four wins it in the 20th")
	await finish(PAK,"win",166,8,115,86124,"England reached 166/8 in 19.1 overs and won by two wickets. Harry Brook made 100 off 51 balls before Shaheen Shah Afridi bowled him at the end of the 17th over, and Jofra Archer hit the first ball of the 20th for four after Mohammad Nawaz struck twice in the 19th.")
	clear_stale_banner()
	await shot("story-177-kandy-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == PAK and ("T20 101/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Kandy Super Eight pays 895 and returns to Map; T20 101 cleared")
	print("CHASE PATHS 175-177: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
