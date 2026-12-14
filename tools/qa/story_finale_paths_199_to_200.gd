extends SceneTree
## T20 and ODI title paths for Levels 199-200. Append-safe: run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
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

const BRIDGE := "eng-aus-2010-bridgetown-final"
const FINAL := "ind-sl-2011-mumbai-final"
const PRIOR := "pak-ban-2012-pallekele"

func pair(striker: String, partner: String, bowler: String) -> bool:
	return m.story.active_participants() == {"striker":striker,"partner":partner,"bowler":bowler}

func seq(runs: Array) -> void:
	for r in runs: deliver(r)

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() == 200 and campaign.level_number(BRIDGE) == 199 and campaign.level_number(FINAL) == 200 and campaign.level_number(DALLAS_ONE) == 1, "200 contiguous levels, Dallas remains first")
	ck(campaign.chapter_progress(TOUR).total == 51 and campaign.chapter_progress(T20).total == 123 and campaign.chapter_progress(ODI).total == 26, "TOUR 51, T20 123, ODI 26")
	for id in [BRIDGE, FINAL]:
		select_level(id, ODI if id == FINAL else T20)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,199):
		var entry: Dictionary = campaign.next_level()
		if entry.get("campaign_level") != n or not campaign.record_result({"scenario_id":entry.id,"outcome":"win"}):
			ck(false, "Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 106074 and campaign.is_cleared(PRIOR) and campaign.is_unlocked(BRIDGE) and not campaign.is_unlocked(FINAL), "198 opens only Bridgetown")
	start_level(BRIDGE)
	ck(map._city.tooltip_text == "Bridgetown, Barbados" and map._venue.text == "Kensington Oval" and map._reward.text == "First clear: +1005 coins" and map._lighting.text == "Rooftop lighting: Daylight", "Bridgetown venue, daylight and first-clear payout")
	var fake_t20: Dictionary = m.story.level.duplicate(true)
	fake_t20["gameplay_only_bowlers"] = [{"over": 20, "name": "Simulated"}]
	ck(not m.story.valid_fixture(m.story.entry, fake_t20), "Unrelated fixtures cannot add simulated overs")
	ck(press("PLAY") and m.tod_name == "day" and m.balls == 96 and m.TOTAL_BALLS == 120 and m.wickets == 3 and m.runs == 134 and m.flow.chase_target == 148 and pair("Eoin","Paul","Shane"), "Bridgetown exact checkpoint")
	clear_stale_banner()
	await shot("story-199-bridgetown-start-844")
	seq([2,1,6,0,4,1])
	ck(m.match_card.bat[3].r == 12 and m.match_card.bat[3].b == 5 and not m.match_card.bat[3].out and m.match_card.bat[4].r == 15 and m.match_card.bat[4].b == 13 and not m.match_card.bat[4].out, "Paul 12*(5) and Eoin 15*(13)")
	await finish(BRIDGE,"win",148,3,102,107079,"England reached 148")
	clear_stale_banner()
	await shot("story-199-bridgetown-title-win-844")
	ck(campaign.is_unlocked(FINAL) and campaign.next_level().id == FINAL and press("MAP"), "Bridgetown opens the ODI finale")

	start_level(FINAL,ODI)
	ck(map._city.tooltip_text == "Mumbai, India" and map._venue.text == "Wankhede Stadium" and map._matchup.text == "India vs Sri Lanka" and map._lighting.text == "Rooftop lighting: Night" and map._reward.text == "First clear: +1015 coins", "Mumbai venue, night and final-tier payout")
	ck("50th over is simulated" in m.story.card_body.text and "not bowled in the real match" in m.story.card_body.text, "Intro discloses alternate-only 50th")
	await shot("story-200-mumbai-intro-844")
	var exact: Dictionary = m.story.level.duplicate(true)
	var bad: Dictionary = exact.duplicate(true)
	bad.erase("gameplay_only_bowlers")
	ck(not m.story.valid_fixture(m.story.entry, bad), "Finale cannot silently reuse last bowler in the 50th")
	bad = exact.duplicate(true)
	bad.gameplay_only_bowlers[0]["data_name"] = "KMDN Kulasekara"
	ck(not m.story.valid_fixture(m.story.entry, bad), "Simulated slot cannot carry a historical identity")
	bad = exact.duplicate(true)
	bad.gameplay_only_bowlers[0].over = 49
	ck(not m.story.valid_fixture(m.story.entry, bad), "Simulated slot cannot overwrite a sourced over")
	bad = exact.duplicate(true)
	bad.remaining_bowlers.reverse()
	ck(not m.story.valid_fixture(m.story.entry, bad), "Recorded bowler sequence cannot be rearranged")
	bad = exact.duplicate(true)
	bad.sources.data = "cricsheet:other"
	ck(not m.story.valid_fixture(m.story.entry, bad), "Simulation allowed only under source-specific exception")
	ck(press("PLAY") and m.tod_name == "night" and m.TOTAL_BALLS == 300 and m.balls == 276 and m.runs == 248 and m.wickets == 4 and m.flow.chase_target == 275 and pair("Yuvraj","MS","Nuwan"), "Mumbai 248/4 after 46 of 50 overs")
	ck(m.match_card.bowl_names == ["Nuwan", "Lasith", "Nuwan", "Simulated"], "Separate Simulated row follows recorded roles")
	clear_stale_banner()
	await shot("story-200-mumbai-start-844")
	over([0,0,0,0,0,0])
	ck(pair("MS","Yuvraj","Lasith"), "47th follows the first recorded assignment")
	over([0,0,0,0,0,0])
	ck(pair("Yuvraj","MS","Nuwan"), "48th follows the second recorded assignment")
	over([0,0,0,0,0,0])
	ck(m.balls == 294 and m.runs == 248 and m.state != m.RESULT and pair("MS","Yuvraj","Simulated"), "Chase still live at 49.0; 50th uses the separate role")
	m.ui.sync_scoreboard(true)
	ck("50TH OVER: SIMULATED" in m.ui.need_lbl.text, "HUD identifies the simulated over in play")
	var figures_before: Array = m.match_card.figures.slice(0,3).duplicate(true)
	ck(figures_before[0].b == 6 and figures_before[1].b == 6 and figures_before[2].b == 6, "All recorded slots complete before the simulated over")
	clear_stale_banner()
	await shot("story-200-mumbai-simulated-over-844")
	for i in range(6):
		deliver(1)
		ck(m.match_card.figures[3] == {"b":i+1,"r":i+1,"w":0} and m.match_card.figures.slice(0,3) == figures_before, "Simulated legal ball %d counted only in its own row" % (i+1))
	var history := "India reached 277 for four in 48.2 overs and won the World Cup by six wickets."
	await finish(FINAL,"loss",254,4,300,107079,history)
	ck("50th over: simulated for gameplay." in m.story.card_body.text and not "Campaign complete" in m.story.card_body.text and campaign.next_level().id == FINAL, "Alternate loss is labeled, unpaid and leaves finale incomplete")
	clear_stale_banner()
	await shot("story-200-mumbai-simulated-loss-844")
	ck(press("RETRY") and m.balls == 276 and m.runs == 248 and pair("Yuvraj","MS","Nuwan") and m.match_card.figures[3].b == 0, "Retry restores exact checkpoint and clears simulated figures")
	over([1,4,1,4,0,1])
	ck(m.runs == 259 and m.balls == 282 and pair("Yuvraj","MS","Lasith"), "Nuwan 47th: eleven runs")
	over([1,4,4,0,1,1])
	ck(m.runs == 270 and m.balls == 288 and pair("Yuvraj","MS","Nuwan"), "Lasith 48th: eleven runs")
	deliver(1)
	ck(m.runs == 271 and m.balls == 289 and pair("MS","Yuvraj","Nuwan"), "MS faces the historical winning ball")
	deliver(6)
	ck(m.match_card.bat[4].r == 91 and m.match_card.bat[4].b == 79 and not m.match_card.bat[4].out and m.match_card.bat[5].r == 21 and m.match_card.bat[5].b == 24 and not m.match_card.bat[5].out, "MS hits six and finishes 91*(79), Yuvraj 21*(24)")
	ck(m.match_card.figures[3] == {"b":0,"r":0,"w":0} and not "Simulated" in m.match_card.bowling_text(), "Historical replay uses no simulated deliveries or figures")
	await finish(FINAL,"win",277,4,290,108094,history)
	ck("Campaign complete. All 200 levels cleared." in m.story.card_body.text and not "50th over: simulated for gameplay." in m.story.card_body.text, "Historical finish explicitly completes the campaign without alternate labels")
	clear_stale_banner()
	await shot("story-200-mumbai-historical-title-win-844")
	ck(campaign.next_level().is_empty() and press("RETRY"), "No next level; finale is replayable")
	over([6,6,6,6,0,0])
	deliver(4)
	await finish(FINAL,"win",276,4,283,108094,history)
	ck(press("MAP") and map._current == FINAL and map._status.text == "Campaign complete: 200/200" and not map._reward.visible and not m.story.is_active(), "Map displays campaign completion and no repeat payout")
	var saved := Campaign.open_default()
	ck(saved.next_level().is_empty() and saved.coin_balance() == 108094 and saved.chapter_progress(TOUR).cleared == 51 and saved.chapter_progress(T20).cleared == 123 and saved.chapter_progress(ODI).cleared == 26, "Reload retains all 200 clears and exactly one reward per level")
	await shot("story-200-mumbai-campaign-map-844")
	print("FINALE PATHS 199-200: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
