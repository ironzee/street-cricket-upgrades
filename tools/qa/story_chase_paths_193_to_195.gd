extends SceneTree
## T20 regulation paths for Levels 193-195. Append-safe: run on a fresh save at fixed FPS.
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

const NOT := "ind-sa-2009-nottingham"
const JOH := "pak-aus-2007-johannesburg"
const DUB := "aus-sl-2021-dubai"
const PRIOR := "ned-nep-2024-dallas"

func pair(striker: String, partner: String, bowler: String) -> bool:
	return m.story.active_participants() == {"striker":striker,"partner":partner,"bowler":bowler}

func seq(runs: Array) -> void:
	for r in runs: deliver(r)

func launch(id: String, city: String, venue: String, matchup: String, lighting: String, tod: String, reward: int, score: int, wickets: int, target: int) -> void:
	start_level(id)
	ck(map._city.tooltip_text == city and map._venue.text == venue and map._matchup.text == matchup and map._lighting.text == "Rooftop lighting: " + lighting and map._reward.text == "First clear: +%d coins" % reward, "Map venue, lighting and reward: " + id)
	ck(press("PLAY"), "Play: " + id)
	ck(m.tod_name == tod and m.runs == score and m.wickets == wickets and m.balls == 96 and m.TOTAL_BALLS == 120 and m.flow.chase_target == target, "Exact chase checkpoint: " + id)

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 195 and campaign.level_number(NOT) == 193 and campaign.level_number(JOH) == 194 and campaign.level_number(DUB) == 195 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 193-195 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 119 and odi_total >= 25 and (campaign.route_length() != 195 or (t20_total == 119 and odi_total == 25)), "Level 195 totals: TOUR 51, T20 119, ODI 25")
	for id in [NOT, JOH, DUB]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,193):
		var entry: Dictionary = campaign.next_level()
		if entry.get("campaign_level") != n or not campaign.record_result({"scenario_id":entry.id,"outcome":"win"}):
			ck(false, "Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 100149 and campaign.is_cleared(PRIOR) and campaign.is_unlocked(NOT) and not campaign.is_unlocked(JOH) and not campaign.is_unlocked(DUB), "Dallas clear opens only Nottingham")

	launch(NOT,"Nottingham, England","Trent Bridge","India vs South Africa","Golden hour","golden",975,90,5,131)
	ck(pair("Yuvraj","Harbhajan","Morne") and m.match_card.names[7] == "Ravindra" and m.match_card.names[8] == "Zaheer" and m.match_card.names[9] == "RP", "Nottingham starts with Yuvraj on strike and the sourced batting order")
	clear_stale_banner()
	await shot("story-193-nottingham-start-844")
	deliver(2)
	deliver(1,"LB")
	ck(m.runs == 93 and m.balls == 98 and m.match_card.extras.LB == 1 and m.match_card.bat[3].r == 20 and pair("Harbhajan","Yuvraj","Morne"), "Leg bye adds one team run and puts Harbhajan on strike")
	over([6,0,0,1])
	ck(m.runs == 100 and m.balls == 102 and m.match_card.bat[6].r == 14 and pair("Harbhajan","Yuvraj","Johan"), "Harbhajan's six and single; Harbhajan faces Johan")
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 6 and m.match_card.bat[6].out and pair("Ravindra","Yuvraj","Johan"), "First catch is uncrossed; Ravindra faces")
	over([1,2,2,1])
	ck(m.runs == 106 and m.balls == 108 and pair("Yuvraj","Ravindra","Dale"), "Johan's 18th leaves Yuvraj facing Dale")
	deliver(0)
	deliver(0,"",true,"caught")
	ck(m.wickets == 7 and m.match_card.bat[3].out and m.match_card.bat[3].r == 25 and pair("Zaheer","Ravindra","Dale"), "Dale's first catch is uncrossed; Zaheer faces")
	seq([2,2])
	deliver(0,"",true,"caught")
	# The batters crossed before Zaheer's catch. Ravindra faces the next delivery.
	m.swap_strike()
	ck(m.runs == 110 and m.balls == 113 and m.wickets == 8 and m.match_card.bat[8].out and m.match_card.bat[8].r == 4 and pair("Ravindra","RP","Dale"), "Dale's second catch is crossed; Ravindra faces with RP")
	clear_stale_banner()
	await shot("story-193-nottingham-crossed-catch-844")
	over([1])
	ck(m.runs == 111 and m.balls == 114 and pair("Ravindra","RP","Wayne"), "Closing over begins with Ravindra facing Wayne")
	seq([1,1,2,1,1,1])
	ck(m.match_card.bat[7].r == 7 and not m.match_card.bat[7].out and m.match_card.bat[9].r == 2 and not m.match_card.bat[9].out, "Ravindra 7 and RP 2 unbeaten")
	var not_history := "India reached 118 for eight in 20 overs and lost by 12 runs."
	await finish(NOT,"loss",118,8,120,100149,not_history)
	ck(m.story.card_title.text == "FELL SHORT" and not campaign.is_unlocked(JOH), "Real loss card and no unlock")
	clear_stale_banner()
	await shot("story-193-nottingham-honest-loss-844")
	ck(press("RETRY") and m.runs == 90 and m.wickets == 5 and m.balls == 96 and pair("Yuvraj","Harbhajan","Morne"), "Retry restores the exact snapshot")
	over([6,6,6,6,6,6])
	deliver(6)
	await finish(NOT,"win",132,5,103,101124,not_history)
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Paid rewrite retains South Africa's actual win")
	ck(campaign.is_unlocked(JOH) and press("MAP") and map._chapter == T20 and map._current == NOT and not map._reward.visible, "Nottingham pays 975 and opens Johannesburg")

	launch(JOH,"Johannesburg, South Africa","Wanderers Stadium","Pakistan vs Australia","Daylight","day",980,138,4,165)
	ck(pair("Shoaib","Misbah","Brett") and m.match_card.names[1] == "Hafeez" and m.match_card.names[8] == "Asif", "Johannesburg uses sourced labels and opening striker")
	clear_stale_banner()
	await shot("story-194-johannesburg-start-844")
	seq([0,1,0,1,0])
	deliver(2,"NB")
	# The raw identifies a no-ball but not its cause. Check its scoring, not free-hit history.
	ck(m.runs == 143 and m.balls == 101 and m.match_card.extras.NB == 1 and m.match_card.bat[4].r == 47 and pair("Shoaib","Misbah","Brett"), "No-ball credits Shoaib two and adds a penalty without using a legal ball")
	over([0])
	ck(m.runs == 143 and m.balls == 102 and pair("Misbah","Shoaib","Mitchell"), "Brett's over goes for five")
	over([2,4,1,2,0,0])
	ck(m.runs == 152 and m.balls == 108 and m.match_card.bat[5].r == 57 and m.match_card.bat[4].r == 49 and pair("Misbah","Shoaib","Nathan"), "Mitchell's over goes for nine")
	seq([1,1,6])
	ck(m.runs == 160 and m.balls == 111 and m.match_card.bat[5].r == 64, "Misbah's six brings the target within five")
	clear_stale_banner()
	await shot("story-194-johannesburg-misbah-six-844")
	over([1,2,0])
	ck(m.runs == 163 and m.balls == 114 and pair("Misbah","Shoaib","Andrew"), "Nathan's over goes for eleven")
	deliver(1)
	ck(m.runs == 164 and m.balls == 115 and pair("Shoaib","Misbah","Andrew"), "Misbah takes the final legal single")
	deliver(0,"W")
	ck(m.runs == 165 and m.balls == 115 and m.match_card.extras.W == 1 and m.match_card.bat[5].r == 66 and m.match_card.bat[4].r == 52 and not m.match_card.bat[5].out and not m.match_card.bat[4].out, "Winning wide adds no ball or batter runs")
	await finish(JOH,"win",165,4,115,102104,"Andrew Symonds bowled the winning wide with five legal balls left.")
	clear_stale_banner()
	await shot("story-194-johannesburg-win-844")
	ck(campaign.is_unlocked(DUB) and press("MAP") and map._chapter == T20 and map._current == JOH and not map._reward.visible, "Johannesburg pays 980 and opens Dubai")

	launch(DUB,"Dubai, United Arab Emirates","Dubai International Cricket Stadium","Australia vs Sri Lanka","Night","night",985,140,3,155)
	ck(pair("Steven","Marcus","Lahiru") and m.match_card.names[5] == "Mitchell" and m.match_card.names[8] == "Starc", "Dubai uses sourced labels and opening striker")
	clear_stale_banner()
	await shot("story-195-dubai-start-844")
	seq([3,0,6])
	ck(m.runs == 149 and m.balls == 99 and m.match_card.bat[4].r == 11 and pair("Marcus","Steven","Lahiru"), "Marcus's six leaves six needed")
	clear_stale_banner()
	await shot("story-195-dubai-marcus-six-844")
	seq([1,1,4])
	ck(m.runs == 155 and m.balls == 102 and m.match_card.bat[3].r == 28 and m.match_card.bat[4].r == 16 and not m.match_card.bat[3].out and not m.match_card.bat[4].out, "Marcus's four seals exactly 155 on the last ball of the 17th")
	await finish(DUB,"win",155,3,102,103089,"Australia reached 155 for three in 17 overs and won by seven wickets.")
	clear_stale_banner()
	await shot("story-195-dubai-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == DUB and ("T20 119/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Dubai pays 985 and returns to Map; T20 119 cleared")
	print("CHASE PATHS 193-195: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
