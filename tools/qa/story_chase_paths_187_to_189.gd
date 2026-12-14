extends SceneTree
## T20 regulation paths for Levels 187-189. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const GRO := "ban-pak-2010-gros-islet"
const BRI := "eng-pak-2010-bridgetown"
const DUB := "sa-wi-2021-dubai"
const AUS := "aus-sa-2012-colombo"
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
	ck(campaign.route_length() >= 189 and campaign.level_number(GRO) == 187 and campaign.level_number(BRI) == 188 and campaign.level_number(DUB) == 189 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 187-189 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 113 and odi_total >= 25 and (campaign.route_length() != 189 or (t20_total == 113 and odi_total == 25)), "Level 189 totals: TOUR 51, T20 113, ODI 25")
	for id in [GRO,BRI,DUB]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,187):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			ck(false,"Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 94404 and campaign.is_unlocked(GRO) and not campaign.is_unlocked(BRI) and not campaign.is_unlocked(DUB), "Level 186 opens only Gros Islet")
	select_level(AUS)
	ck(map._current == AUS and not map._action.disabled and campaign.is_cleared(AUS) and not map._reward.visible, "Verified Colombo gate remains cleared")

	start_level(GRO)
	ck(map._city.tooltip_text == "Gros Islet, Saint Lucia" and map._venue.text == "Beausejour Stadium" and map._matchup.text == "Bangladesh vs Pakistan" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +945 coins", "Gros Islet daylight map and reward")
	ck(press("PLAY"), "Gros Islet launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 123 and m.wickets == 4 and m.balls == 96 and m.flow.chase_target == 173 and m.story.active_participants() == {"striker":"Ashraful","partner":"Naeem","bowler":"Shahid"}, "Gros Islet exact 50-off-24 checkpoint and daylight scene; Ashraful faces after Mahmudullah's uncrossed last-ball catch")
	ck(m.match_card.names[2] == "Ashraful" and m.match_card.names[5] == "Naeem" and m.match_card.names[6] == "Mushfiqur" and m.match_card.names[7] == "Mashrafe" and m.match_card.names[8] == "Suhrawadi" and m.story.level.bowling_xi[2] == "Shahid" and m.story.level.bowling_xi[8] == "Amir" and m.story.level.bowling_xi[9] == "Sami" and m.story.level.bowling_xi[10] == "Saeed", "Gros Islet keeps Ashraful, Naeem, Mushfiqur, Mashrafe, Suhrawadi, Shahid, Amir, Sami and Saeed exact")
	clear_stale_banner()
	await shot("story-187-gros-islet-start-844")
	deliver(6)
	deliver(2)
	deliver(2)
	deliver(0)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 135 and m.balls == 102 and m.match_card.bat[2].r == 65 and m.match_card.bat[2].six == 1 and m.match_card.bat[5].r == 1 and m.story.active_participants() == {"striker":"Naeem","partner":"Ashraful","bowler":"Amir"}, "Shahid's 17th goes for 12 and leaves Naeem facing Amir")
	deliver(4)
	deliver(0)
	deliver(0)
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 5 and m.match_card.bat[2].out and m.match_card.bat[2].r == 65, "Amir removes Ashraful for 65 in the 18th; not crossed, so Mushfiqur faces")
	deliver(1)
	m.next_ball()
	ck(m.runs == 141 and m.balls == 108 and m.match_card.bat[6].r == 1 and m.match_card.bat[5].r == 6 and m.story.active_participants() == {"striker":"Mushfiqur","partner":"Naeem","bowler":"Sami"}, "Amir's 18th leaves Mushfiqur facing Sami")
	deliver(3)
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[6].out and m.match_card.bat[6].r == 4, "Sami removes Mushfiqur in the 19th")
	# Mushfiqur's catch: they crossed, so Naeem faces ball four with Mashrafe the new partner.
	m.swap_strike()
	clear_stale_banner()
	await shot("story-187-gros-islet-crossed-catch-844")
	deliver(1)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 148 and m.balls == 114 and m.match_card.bat[5].r == 9 and m.match_card.bat[7].r == 1 and m.story.active_participants() == {"striker":"Naeem","partner":"Mashrafe","bowler":"Saeed"}, "Sami's 19th leaves Naeem facing Saeed")
	deliver(0,"W")
	deliver(1)
	deliver(0)
	deliver(0,"",true,"stumped")
	ck(m.wickets == 7 and m.match_card.bat[7].out and m.match_card.bat[7].r == 1, "Kamran stumps Mashrafe in the 20th; not crossed, so Suhrawadi faces without a swap")
	deliver(0)
	deliver(0)
	deliver(1)
	ck(m.runs == 151 and m.balls == 120 and m.match_card.extras.W == 1 and m.match_card.bat[5].r == 10 and not m.match_card.bat[5].out and m.match_card.bat[8].r == 1 and not m.match_card.bat[8].out, "Bangladesh close 151/7; Saeed's wide stays team-only")
	await finish(GRO,"loss",151,7,120,94404,"Bangladesh reached 151 for seven in 20 overs and lost by 21 runs. Mohammad Ashraful's 65 and Shakib Al Hasan's 47 kept the chase alive, but Mohammad Sami took three for 29 as Pakistan defended 172.")
	clear_stale_banner()
	await shot("story-187-gros-islet-honest-loss-844")
	ck(not campaign.is_unlocked(BRI) and press("RETRY"), "Gros Islet historical loss is unpaid; retry restarts the chase")
	over([6,6,6,6,6,6])
	deliver(6)
	deliver(6)
	deliver(4)
	await finish(GRO,"win",175,4,105,95349,"Bangladesh reached 151 for seven in 20 overs and lost by 21 runs. Mohammad Ashraful's 65 and Shakib Al Hasan's 47 kept the chase alive, but Mohammad Sami took three for 29 as Pakistan defended 172.")
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Gros Islet rewrite is explicit and retains Pakistan's real 21-run win")
	ck(campaign.is_unlocked(BRI) and press("MAP") and map._chapter == T20 and map._current == GRO and not map._reward.visible, "Gros Islet alternate pays 945 and opens Bridgetown")

	start_level(BRI)
	ck(map._city.tooltip_text == "Bridgetown, Barbados" and map._venue.text == "Kensington Oval" and map._matchup.text == "England vs Pakistan" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +950 coins", "Bridgetown daylight map and reward")
	ck(press("PLAY"), "Bridgetown launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 125 and m.wickets == 3 and m.balls == 96 and m.flow.chase_target == 148 and m.story.active_participants() == {"striker":"Eoin","partner":"KP","bowler":"Asif"}, "Bridgetown exact 23-off-24 checkpoint and daylight scene; Eoin faces after Collingwood's crossed last-ball catch")
	ck(m.match_card.names[4] == "Eoin" and m.match_card.names[2] == "KP" and m.match_card.names[5] == "Luke" and m.match_card.names[0] == "Lumb" and m.story.level.bowling_xi[10] == "Asif" and m.story.level.bowling_xi[9] == "Saeed" and m.story.level.bowling_xi[8] == "Amir", "Bridgetown keeps Eoin, KP, Luke, Lumb, Asif, Saeed and Amir exact")
	clear_stale_banner()
	await shot("story-188-bridgetown-start-844")
	deliver(1)
	deliver(2)
	deliver(4)
	deliver(0)
	deliver(4)
	deliver(0)
	m.next_ball()
	ck(m.runs == 136 and m.balls == 102 and m.match_card.bat[2].r == 64 and m.match_card.bat[4].r == 1 and m.story.active_participants() == {"striker":"Eoin","partner":"KP","bowler":"Saeed"}, "Asif's 17th goes for 11 and leaves Eoin facing Saeed")
	deliver(0)
	deliver(0)
	deliver(0)
	deliver(4)
	deliver(0)
	deliver(0,"",true,"bowled")
	ck(m.wickets == 4 and m.match_card.bat[4].out and m.match_card.bat[4].r == 5, "Saeed bowls Eoin on the last ball of the 18th")
	m.next_ball()
	ck(m.runs == 140 and m.balls == 108 and m.story.active_participants() == {"striker":"KP","partner":"Luke","bowler":"Amir"}, "The over-boundary swap seats KP against Amir; no manual swap on the last-ball wicket")
	clear_stale_banner()
	await shot("story-188-bridgetown-last-ball-wicket-844")
	deliver(1)
	deliver(1)
	deliver(4)
	deliver(0)
	deliver(0)
	deliver(0)
	m.next_ball()
	ck(m.runs == 146 and m.balls == 114 and m.match_card.bat[2].r == 69 and m.match_card.bat[5].r == 1 and m.story.active_participants() == {"striker":"Luke","partner":"KP","bowler":"Saeed"}, "Amir's 19th leaves Luke facing Saeed")
	deliver(0)
	deliver(1,"LB")
	deliver(4)
	ck(m.runs == 151 and m.balls == 117 and m.match_card.extras.LB == 1 and m.match_card.bat[2].r == 73 and not m.match_card.bat[2].out and m.match_card.bat[5].r == 1 and not m.match_card.bat[5].out, "Saeed's leg bye stays team-only and KP's four wins it")
	await finish(BRI,"win",151,4,117,96299,"England reached 151 for four in 19.3 overs and won by six wickets. Kevin Pietersen finished 73 not out and hit the winning four off Saeed Ajmal with three balls to spare after Paul Collingwood fell on the last ball of the 16th over.")
	clear_stale_banner()
	await shot("story-188-bridgetown-win-844")
	ck(campaign.is_unlocked(DUB) and press("MAP") and map._chapter == T20 and map._current == BRI and not map._reward.visible, "Bridgetown pays 950 and opens Dubai")

	start_level(DUB)
	ck(map._city.tooltip_text == "Dubai, United Arab Emirates" and map._venue.text == "Dubai International Cricket Stadium" and map._matchup.text == "South Africa vs West Indies" and map._lighting.text == "Rooftop lighting: Daylight" and map._reward.text == "First clear: +955 coins", "Dubai daylight map and reward")
	ck(press("PLAY"), "Dubai launches")
	ck(m.tod_name == "day" and m.TOTAL_BALLS == 120 and m.runs == 121 and m.wickets == 2 and m.balls == 96 and m.flow.chase_target == 144 and m.story.active_participants() == {"striker":"Aiden","partner":"Rassie","bowler":"Andre"}, "Dubai exact 23-off-24 checkpoint and daylight scene; Aiden faces after his 16.6 single and the over change cancel")
	ck(m.match_card.names[3] == "Aiden" and m.match_card.names[2] == "Rassie" and m.story.level.bowling_xi[5] == "Andre" and m.story.level.bowling_xi[7] == "Dwayne", "Dubai keeps Aiden, Rassie, Andre and Dwayne exact")
	clear_stale_banner()
	await shot("story-189-dubai-start-844")
	deliver(1)
	deliver(1)
	deliver(4)
	deliver(1)
	deliver(1)
	deliver(4)
	m.next_ball()
	ck(m.runs == 133 and m.balls == 102 and m.match_card.bat[3].r == 42 and m.match_card.bat[2].r == 41 and m.story.active_participants() == {"striker":"Rassie","partner":"Aiden","bowler":"Dwayne"}, "Andre's 17th goes for 12 and leaves Rassie facing Dwayne")
	deliver(0)
	deliver(1)
	deliver(1)
	deliver(0)
	deliver(1)
	deliver(1)
	m.next_ball()
	ck(m.runs == 137 and m.balls == 108 and m.match_card.bat[2].r == 43 and m.match_card.bat[3].r == 44 and m.story.active_participants() == {"striker":"Aiden","partner":"Rassie","bowler":"Andre"}, "Dwayne's 18th leaves Aiden facing Andre")
	deliver(6)
	ck(m.runs == 143 and m.balls == 109 and m.match_card.bat[3].r == 50 and m.match_card.bat[3].six == 1, "Aiden's six opens Andre's 19th")
	clear_stale_banner()
	await shot("story-189-dubai-aiden-six-844")
	deliver(1)
	ck(m.runs == 144 and m.balls == 110 and m.match_card.bat[3].r == 51 and not m.match_card.bat[3].out and m.match_card.bat[2].r == 43 and not m.match_card.bat[2].out, "Aiden's single wins it at exactly 144")
	await finish(DUB,"win",144,2,110,97254,"South Africa reached 144 for two in 18.2 overs and won by eight wickets. Aiden Markram finished 51 not out and Rassie van der Dussen 43 not out, Markram's six and single off Andre Russell closing it out after Reeza Hendricks' 39.")
	clear_stale_banner()
	await shot("story-189-dubai-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == DUB and ("T20 113/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Dubai pays 955 and returns to Map; T20 113 cleared")
	print("CHASE PATHS 187-189: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
