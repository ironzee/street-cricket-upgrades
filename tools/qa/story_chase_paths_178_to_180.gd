extends SceneTree
## T20 regulation paths for Levels 178-180. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const LON := "nz-sa-2009-london"
const PRO := "nz-sl-2010-providence"
const GEE := "nam-ned-2022-geelong"
const PAK := "pak-eng-2026-kandy"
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
	ck(campaign.route_length() >= 180 and campaign.level_number(LON) == 178 and campaign.level_number(PRO) == 179 and campaign.level_number(GEE) == 180 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 178-180 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 104 and odi_total >= 25 and (campaign.route_length() != 180 or (t20_total == 104 and odi_total == 25)), "Level 180 totals: TOUR 51, T20 104, ODI 25")
	for id in [LON,PRO,GEE]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,178):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 86124 and campaign.is_unlocked(LON) and not campaign.is_unlocked(PRO) and not campaign.is_unlocked(GEE), "Level 177 opens only London")
	select_level(PAK)
	ck(map._current == PAK and not map._action.disabled and campaign.is_cleared(PAK) and not map._reward.visible, "Verified Kandy Super Eight gate remains cleared")

	start_level(LON)
	ck(map._city.tooltip_text == "London, England" and map._venue.text == "Lord's" and map._matchup.text == "New Zealand vs South Africa" and map._lighting.text == "Rooftop lighting: Golden hour" and map._reward.text == "First clear: +900 coins", "London golden-hour map and reward")
	ck(press("PLAY"), "London launches")
	ck(m.tod_name == "golden" and m.TOTAL_BALLS == 120 and m.runs == 89 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 129 and m.story.active_participants() == {"striker":"Brendon","partner":"Jacob","bowler":"Roelof"}, "London exact 40-off-24 checkpoint and golden-hour scene")
	ck(m.match_card.names[0] == "Brendon" and m.match_card.names[4] == "Jacob" and m.match_card.names[5] == "Scott" and m.match_card.names[6] == "Peter" and m.match_card.names[10] == "Diamanti" and m.story.level.bowling_xi[3] == "Roelof" and m.story.level.bowling_xi[9] == "Dale" and m.story.level.bowling_xi[10] == "Wayne", "London keeps Brendon, Jacob, Scott, Peter, Diamanti, Roelof, Dale and Wayne exact")
	clear_stale_banner()
	await shot("story-178-london-start-844")
	deliver(0)
	deliver(1)
	deliver(1)
	deliver(1)
	deliver(1,"LB")
	deliver(0,"",true,"stumped")
	ck(m.wickets == 4 and m.runs == 93 and m.balls == 102 and m.match_card.bat[0].out and m.match_card.bat[0].r == 57 and m.match_card.extras.LB == 1, "Roelof's leg bye stays team-only; Brendon stumped on the last ball of the 17th")
	clear_stale_banner()
	await shot("story-178-london-brendon-stumped-844")
	m.next_ball()
	ck(m.story.active_participants() == {"striker":"Jacob","partner":"Scott","bowler":"Wayne"}, "Roelof's 17th leaves Jacob facing Wayne")
	deliver(4)
	deliver(1)
	deliver(0)
	deliver(2)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 102 and m.balls == 108 and m.match_card.bat[4].r == 9 and m.match_card.bat[5].r == 3 and m.story.active_participants() == {"striker":"Jacob","partner":"Scott","bowler":"Dale"}, "Wayne's 18th leaves Jacob facing Dale")
	deliver(2)
	deliver(0,"W")
	deliver(4,"B")
	deliver(1)
	deliver(0,"W")
	deliver(0)
	deliver(2)
	deliver(1)
	m.next_ball()
	ck(m.runs == 114 and m.balls == 114 and m.match_card.extras.W == 2 and m.match_card.extras.B == 4 and m.match_card.bat[4].r == 12 and m.match_card.bat[5].r == 6 and m.story.active_participants() == {"striker":"Scott","partner":"Jacob","bowler":"Wayne"}, "Dale's wides and four byes stay team-only; his 19th leaves Scott facing Wayne")
	deliver(1)
	deliver(2)
	deliver(2)
	deliver(2)
	deliver(4)
	deliver(2,"",true,"run out")
	ck(m.wickets == 5 and m.runs == 127 and m.balls == 120 and m.match_card.bat[4].out and m.match_card.bat[4].r == 24 and m.match_card.bat[5].r == 7 and not m.match_card.bat[5].out, "Jacob run out off the last ball for 24; Scott 7 not out")
	await finish(LON,"loss",127,5,120,86124,"New Zealand closed on 127/5 in 20 overs and lost by one run. Roelof van der Merwe had Brendon McCullum stumped for 57 at the end of the 17th over, and Jacob Oram was run out off the last ball as South Africa defended 128.")
	clear_stale_banner()
	await shot("story-178-london-honest-loss-844")
	ck(not campaign.is_unlocked(PRO) and press("RETRY"), "London historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(4)
	await finish(LON,"win",129,3,103,87024,"New Zealand closed on 127/5 in 20 overs and lost by one run. Roelof van der Merwe had Brendon McCullum stumped for 57 at the end of the 17th over, and Jacob Oram was run out off the last ball as South Africa defended 128.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "London rewrite is explicit and retains South Africa's real one-run win")
	ck(campaign.is_unlocked(PRO) and press("MAP") and map._chapter == T20 and map._current == LON and not map._reward.visible, "London alternate pays 900 and opens Providence")

	start_level(PRO)
	ck(map._city.tooltip_text == "Providence, Guyana" and map._venue.text == "Providence Stadium" and map._matchup.text == "New Zealand vs Sri Lanka" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +905 coins", "Providence daylight map and reward")
	ck(press("PLAY"), "Providence launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 95 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 136 and m.story.active_participants() == {"striker":"Daniel","partner":"Scott","bowler":"Ajantha"}, "Providence exact 41-off-24 checkpoint and daylight scene")
	ck(m.match_card.names[5] == "Daniel" and m.match_card.names[4] == "Scott" and m.match_card.names[6] == "Jacob" and m.match_card.names[7] == "Gareth" and m.match_card.names[8] == "Nathan" and m.match_card.names[9] == "Tim" and m.story.level.bowling_xi[9] == "Ajantha" and m.story.level.bowling_xi[7] == "Lasith" and m.story.level.bowling_xi[10] == "Chanaka", "Providence keeps Daniel, Scott, Jacob, Gareth, Nathan, Tim, Ajantha, Lasith and Chanaka exact")
	clear_stale_banner()
	await shot("story-179-providence-start-844")
	deliver(1)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 5 and m.match_card.bat[4].out and m.match_card.bat[4].r == 17 and m.story.active_participants() == {"striker":"Jacob","partner":"Daniel","bowler":"Ajantha"}, "Ajantha bowls Scott; Jacob faces")
	deliver(1)
	deliver(1)
	deliver(6)
	deliver(6)
	ck(m.runs == 110 and m.balls == 102 and m.match_card.bat[6].r == 13 and m.match_card.bat[6].six == 2 and m.match_card.bat[5].r == 8, "Jacob's second six closes Ajantha's 17th")
	clear_stale_banner()
	await shot("story-179-providence-jacob-six-844")
	m.next_ball()
	ck(m.story.active_participants() == {"striker":"Daniel","partner":"Jacob","bowler":"Lasith"}, "Ajantha's 17th leaves Daniel facing Lasith")
	deliver(0)
	deliver(1)
	deliver(1)
	deliver(2)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 116 and m.balls == 108 and m.match_card.bat[5].r == 12 and m.match_card.bat[6].r == 15 and m.story.active_participants() == {"striker":"Jacob","partner":"Daniel","bowler":"Chanaka"}, "Lasith's 18th leaves Jacob facing Chanaka")
	deliver(0,"",true,"bowled")
	ck(m.wickets == 6 and m.match_card.bat[6].out and m.match_card.bat[6].r == 15 and m.story.active_participants() == {"striker":"Gareth","partner":"Daniel","bowler":"Chanaka"}, "Chanaka bowls Jacob; Gareth faces")
	deliver(1,"",true,"run out")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 1 and m.story.active_participants() == {"striker":"Nathan","partner":"Daniel","bowler":"Chanaka"}, "Gareth run out after the completed single; Nathan faces")
	deliver(1)
	deliver(4)
	deliver(1)
	deliver(3)
	m.next_ball()
	ck(m.runs == 126 and m.balls == 114 and m.match_card.bat[8].r == 4 and m.match_card.bat[5].r == 17 and m.story.active_participants() == {"striker":"Nathan","partner":"Daniel","bowler":"Lasith"}, "Chanaka's 19th leaves Nathan facing Lasith")
	deliver(1)
	deliver(1,"B")
	deliver(4)
	ck(m.runs == 132 and m.match_card.extras.B == 1 and m.match_card.bat[8].r == 9, "Lasith's bye stays team-only in the 20th")
	# Nathan 1 + Daniel run out: they crossed on the completed single, so Daniel takes
	# the striker slot as the dismissed batter; Nathan still faced and scored.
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
	ck(m.wickets == 8 and m.match_card.bat[5].out and m.match_card.bat[5].r == 17 and m.match_card.bat[8].r == 10, "Daniel run out on the completed single; Nathan keeps his run")
	m.swap_strike()
	ck(m.story.active_participants() == {"striker":"Nathan","partner":"Tim","bowler":"Lasith"}, "Nathan faces with Tim the new partner")
	deliver(6)
	ck(m.runs == 139 and m.balls == 119 and m.match_card.bat[8].r == 16 and not m.match_card.bat[8].out and m.match_card.bat[9].r == 0 and not m.match_card.bat[9].out, "Nathan's six wins it with three needed off two")
	await finish(PRO,"win",139,8,119,87929,"New Zealand reached 139/8 in 19.5 overs and won by two wickets. Jacob Oram's two sixes in the 17th over broke the chase open, and Nathan McCullum's six off Lasith Malinga with three needed off two balls sealed it after Daniel Vettori was run out.")
	clear_stale_banner()
	await shot("story-179-providence-win-844")
	ck(campaign.is_unlocked(GEE) and press("MAP") and map._chapter == T20 and map._current == PRO and not map._reward.visible, "Providence pays 905 and opens Geelong")

	start_level(GEE)
	ck(map._city.tooltip_text == "Geelong, Australia" and map._venue.text == "GMHBA Stadium" and map._matchup.text == "Netherlands vs Namibia" and map._lighting.text == "Rooftop lighting: Dusk" and map._reward.text == "First clear: +910 coins", "Geelong dusk map and reward")
	ck(press("PLAY"), "Geelong launches")
	ck(m.tod_name == "dusk" and m.TOTAL_BALLS == 120 and m.runs == 102 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 122 and m.story.active_participants() == {"striker":"Scott","partner":"Bas","bowler":"Jan"}, "Geelong exact 20-off-24 checkpoint and dusk scene")
	ck(m.match_card.names[5] == "Scott" and m.match_card.names[2] == "Bas" and m.match_card.names[6] == "Tim" and m.match_card.names[8] == "Timm" and m.story.level.bowling_xi[4] == "Jan" and m.story.level.bowling_xi[6] == "David" and m.story.level.bowling_xi[7] == "JJ", "Geelong keeps Scott, Bas, Tim, Timm, Jan, David and JJ exact")
	clear_stale_banner()
	await shot("story-180-geelong-start-844")
	deliver(0)
	deliver(0)
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 5 and m.match_card.bat[5].out and m.match_card.bat[5].r == 1 and m.story.active_participants() == {"striker":"Tim","partner":"Bas","bowler":"Jan"}, "Jan removes Scott in the 17th; Tim faces")
	deliver(0)
	deliver(0)
	m.next_ball()
	ck(m.runs == 102 and m.balls == 102 and m.story.active_participants() == {"striker":"Bas","partner":"Tim","bowler":"David"}, "Jan's wicket maiden leaves Bas facing David")
	clear_stale_banner()
	await shot("story-180-geelong-wicket-maiden-844")
	deliver(1)
	deliver(0)
	deliver(1)
	deliver(2)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 108 and m.balls == 108 and m.match_card.bat[2].r == 22 and m.match_card.bat[6].r == 2 and m.story.active_participants() == {"striker":"Tim","partner":"Bas","bowler":"JJ"}, "David's 18th leaves Tim facing JJ")
	deliver(1)
	deliver(1)
	deliver(2)
	deliver(1)
	deliver(1)
	deliver(2)
	m.next_ball()
	ck(m.runs == 116 and m.balls == 114 and m.match_card.bat[6].r == 8 and m.match_card.bat[2].r == 24 and m.story.active_participants() == {"striker":"Bas","partner":"Tim","bowler":"David"}, "JJ's 19th leaves Bas facing David")
	deliver(4)
	deliver(0)
	deliver(2)
	ck(m.runs == 122 and m.balls == 117 and m.match_card.bat[2].r == 30 and not m.match_card.bat[2].out and m.match_card.bat[6].r == 8 and not m.match_card.bat[6].out, "Bas's two wins it in the 20th")
	await finish(GEE,"win",122,5,117,88839,"Netherlands reached 122/5 in 19.3 overs and won by five wickets. Jan Frylinck bowled a wicket maiden in the 17th over before Bas de Leede's unbeaten 30 carried the chase home.")
	clear_stale_banner()
	await shot("story-180-geelong-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == GEE and ("T20 104/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Geelong pays 910 and returns to Map; T20 104 cleared")
	print("CHASE PATHS 178-180: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
