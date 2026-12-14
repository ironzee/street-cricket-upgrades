extends SceneTree
## T20 regulation paths for Levels 172-174. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const SCO := "sco-zim-2016-nagpur"
const IRE := "ire-ban-2009-nottingham"
const IND := "ind-usa-2024-new-york"
const SA := "pak-sa-2012-colombo"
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
	ck(campaign.route_length() >= 174 and campaign.level_number(SCO) == 172 and campaign.level_number(IRE) == 173 and campaign.level_number(IND) == 174 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 172-174 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 98 and odi_total >= 25 and (campaign.route_length() != 174 or (t20_total == 98 and odi_total == 25)), "Level 174 totals: TOUR 51, T20 98, ODI 25")
	for id in [SCO,IRE,IND]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,172):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 80829 and campaign.is_unlocked(SCO) and not campaign.is_unlocked(IRE) and not campaign.is_unlocked(IND), "Level 171 opens only Nagpur")
	select_level(SA)
	ck(map._current == SA and not map._action.disabled and campaign.is_cleared(SA) and not map._reward.visible, "Verified Colombo gate remains cleared")

	start_level(SCO)
	ck(map._city.tooltip_text == "Nagpur, India" and map._venue.text == "Vidarbha Cricket Association Stadium" and map._matchup.text == "Scotland vs Zimbabwe" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +870 coins", "Nagpur dusk map and reward")
	ck(press("PLAY"), "Nagpur launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 100 and m.wickets == 7 and m.balls == 96 and m.flow.chase_target == 148 and m.story.active_participants() == {"striker":"Richie","partner":"Josh","bowler":"Tendai"}, "Nagpur exact 48-off-24 checkpoint and dusk scene")
	ck(m.match_card.names[4] == "Richie" and m.match_card.names[8] == "Josh" and m.match_card.names[9] == "Mark" and m.match_card.names[10] == "Alasdair" and m.story.level.bowling_xi[10] == "Tendai" and m.story.level.bowling_xi[8] == "Donald" and m.story.level.bowling_xi[9] == "Tinashe", "Nagpur keeps Richie, Josh, Mark, Alasdair, Tendai, Donald and Tinashe exact")
	clear_stale_banner()
	await shot("story-172-nagpur-start-844")
	deliver(1)
	deliver(6)
	deliver(0)
	deliver(4)
	deliver(6)
	ck(m.runs == 117 and m.balls == 101 and m.match_card.bat[8].r == 18 and m.match_card.bat[8].six == 2, "Josh's second six answers Tendai in the 17th")
	clear_stale_banner()
	await shot("story-172-nagpur-josh-six-844")
	deliver(1)
	m.next_ball()
	ck(m.runs == 118 and m.balls == 102 and m.match_card.bat[4].r == 35 and m.match_card.bat[8].r == 19 and m.story.active_participants() == {"striker":"Josh","partner":"Richie","bowler":"Donald"}, "Tendai's 17th leaves Josh facing Donald")
	deliver(1)
	deliver(0,"W")
	deliver(0)
	deliver(1)
	deliver(1)
	deliver(2,"LB")
	ck(m.runs == 124 and m.match_card.extras.W == 1 and m.match_card.extras.LB == 2 and m.match_card.bat[4].r == 36 and m.match_card.bat[8].r == 21, "Donald's wide and leg byes stay team-only in the 18th")
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.match_card.bat[4].out and m.match_card.bat[4].r == 36, "Donald removes Richie on the last ball of the 18th")
	m.next_ball()
	ck(m.balls == 108 and m.story.active_participants() == {"striker":"Josh","partner":"Mark","bowler":"Tinashe"}, "Donald's 18th leaves Josh facing Tinashe")
	deliver(2)
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 9 and m.match_card.bat[8].out and m.match_card.bat[8].r == 24, "Tinashe removes Josh in the 19th")
	m.swap_strike()
	deliver(1)
	m.next_ball()
	ck(m.runs == 129 and m.balls == 114 and m.match_card.bat[9].r == 2 and m.story.active_participants() == {"striker":"Mark","partner":"Alasdair","bowler":"Donald"}, "Tinashe's 19th leaves Mark facing Donald")
	deliver(4)
	ck(m.runs == 133 and m.match_card.bat[9].r == 6, "Mark's four opens the 20th")
	deliver(2)
	deliver(1)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 10 and m.match_card.bat[10].out and m.match_card.bat[9].r == 9 and not m.match_card.bat[9].out, "Donald bowls Alasdair to end it all out")
	await finish(SCO,"loss",136,10,118,80829,"Scotland were bowled out for 136 in 19.4 overs. Zimbabwe won by 11 runs as Wellington Masakadza's four wickets strangled the chase and Donald Tiripano bowled Alasdair Evans to end it.")
	clear_stale_banner()
	await shot("story-172-nagpur-honest-loss-844")
	ck(not campaign.is_unlocked(IRE) and press("RETRY"), "Nagpur historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(6)
	deliver(6)
	await finish(SCO,"win",148,7,104,81699,"Scotland were bowled out for 136 in 19.4 overs. Zimbabwe won by 11 runs as Wellington Masakadza's four wickets strangled the chase and Donald Tiripano bowled Alasdair Evans to end it.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Nagpur rewrite is explicit and retains Zimbabwe's real 11-run win")
	ck(campaign.is_unlocked(IRE) and press("MAP") and map._chapter == T20 and map._current == SCO and not map._reward.visible, "Nagpur alternate pays 870 and opens Nottingham")

	start_level(IRE)
	ck(map._city.tooltip_text == "Nottingham, England" and map._venue.text == "Trent Bridge" and map._matchup.text == "Ireland vs Bangladesh" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +875 coins", "Nottingham daylight map and reward")
	ck(press("PLAY"), "Nottingham launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 105 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 138 and m.story.active_participants() == {"striker":"Kevin","partner":"John","bowler":"Rubel"}, "Nottingham exact 33-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[5] == "Kevin" and m.match_card.names[4] == "John" and m.match_card.names[2] == "Niall" and m.story.level.bowling_xi[10] == "Rubel" and m.story.level.bowling_xi[3] == "Shakib", "Nottingham keeps Kevin, John, Niall, Rubel and Shakib exact")
	clear_stale_banner()
	await shot("story-173-nottingham-start-844")
	deliver(2)
	deliver(4)
	deliver(0,"W")
	deliver(0)
	deliver(4)
	deliver(1)
	deliver(1,"LB")
	m.next_ball()
	ck(m.runs == 118 and m.balls == 102 and m.match_card.bat[5].r == 25 and m.match_card.extras.W == 1 and m.match_card.extras.LB == 1 and m.story.active_participants() == {"striker":"John","partner":"Kevin","bowler":"Shakib"}, "Rubel's 17th leaves John facing Shakib; wide and leg bye stay team-only")
	deliver(4)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(6)
	ck(m.runs == 131 and m.balls == 107 and m.match_card.bat[5].r == 32 and m.match_card.bat[5].six == 1, "Kevin's six answers Shakib in the 18th")
	clear_stale_banner()
	await shot("story-173-nottingham-kevin-six-844")
	deliver(1)
	m.next_ball()
	ck(m.runs == 132 and m.balls == 108 and m.match_card.bat[4].r == 17 and m.match_card.bat[5].r == 33 and m.story.active_participants() == {"striker":"Kevin","partner":"John","bowler":"Rubel"}, "Shakib's 18th leaves Kevin facing Rubel")
	deliver(2)
	deliver(4)
	ck(m.runs == 138 and m.balls == 110 and m.match_card.bat[5].r == 39 and not m.match_card.bat[5].out and m.match_card.bat[4].r == 17 and not m.match_card.bat[4].out, "Kevin's winning four lands in the 19th")
	await finish(IRE,"win",138,4,110,82574,"Ireland reached 138/4 in 18.2 overs and won by six wickets. Kevin O'Brien finished 39 not out and hit the winning four in the 19th over.")
	clear_stale_banner()
	await shot("story-173-nottingham-win-844")
	ck(campaign.is_unlocked(IND) and press("MAP") and map._chapter == T20 and map._current == IRE and not map._reward.visible, "Nottingham pays 875 and opens New York")

	start_level(IND)
	ck(map._city.tooltip_text == "New York, United States" and map._venue.text == "Nassau County International Cricket Stadium" and map._matchup.text == "India vs United States of America" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +880 coins", "New York daylight map and reward")
	ck(press("PLAY"), "New York launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 87 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 111 and m.story.active_participants() == {"striker":"Suryakumar","partner":"Shivam","bowler":"Shadley"}, "New York exact 24-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[3] == "Suryakumar" and m.match_card.names[4] == "Shivam" and m.story.level.bowling_xi[7] == "Shadley" and m.story.level.bowling_xi[9] == "Saurabh" and m.story.level.bowling_xi[10] == "Ali", "New York keeps Suryakumar, Shivam, Shadley, Saurabh and Ali exact")
	clear_stale_banner()
	await shot("story-174-new-york-start-844")
	deliver(1)
	deliver(1)
	deliver(6)
	ck(m.runs == 95 and m.balls == 99 and m.match_card.bat[3].r == 38 and m.match_card.bat[3].six == 1, "Suryakumar's six answers Shadley in the 17th")
	clear_stale_banner()
	await shot("story-174-new-york-suryakumar-six-844")
	deliver(4)
	deliver(2)
	deliver(1)
	m.next_ball()
	ck(m.runs == 102 and m.balls == 102 and m.match_card.bat[3].r == 45 and m.match_card.bat[4].r == 28 and m.story.active_participants() == {"striker":"Suryakumar","partner":"Shivam","bowler":"Saurabh"}, "Shadley's 17th leaves Suryakumar facing Saurabh")
	deliver(2)
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(0)
	deliver(1)
	m.next_ball()
	ck(m.runs == 107 and m.balls == 108 and m.match_card.bat[3].r == 49 and m.match_card.bat[4].r == 29 and m.story.active_participants() == {"striker":"Suryakumar","partner":"Shivam","bowler":"Ali"}, "Saurabh's 18th leaves Suryakumar facing Ali")
	deliver(1)
	ck(m.match_card.bat[3].r == 50, "Suryakumar reaches fifty in the 19th")
	deliver(0,"W")
	deliver(2)
	ck(m.runs == 111 and m.balls == 110 and m.match_card.extras.W == 1 and not m.match_card.bat[3].out and m.match_card.bat[4].r == 31 and not m.match_card.bat[4].out, "Ali's wide stays team-only and Shivam's two wins it in the 19th")
	await finish(IND,"win",111,3,110,83454,"India reached 111/3 in 18.2 overs and won by seven wickets. Suryakumar Yadav finished 50 not out and Shivam Dube scored the winning runs after Saurabh Netravalkar had removed both openers.")
	clear_stale_banner()
	await shot("story-174-new-york-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == IND and ("T20 98/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "New York pays 880 and returns to Map; T20 98 cleared")
	print("CHASE PATHS 172-174: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
