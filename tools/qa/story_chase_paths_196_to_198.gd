extends SceneTree
## T20 regulation paths for Levels 196-198. Append-safe: run on a fresh save at fixed FPS.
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

const COL := "pak-sl-2012-colombo-semi"
const ENG := "eng-nz-2012-pallekele"
const PAK := "pak-ban-2012-pallekele"
const PRIOR := "aus-sl-2021-dubai"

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
	ck(campaign.route_length() >= 198 and campaign.level_number(COL) == 196 and campaign.level_number(ENG) == 197 and campaign.level_number(PAK) == 198 and campaign.level_number(DALLAS_ONE) == 1, "Stable route numbers 196-198 and original Dallas")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 122 and odi_total >= 25 and (campaign.route_length() != 198 or (t20_total == 122 and odi_total == 25)), "Level 198 totals: TOUR 51, T20 122, ODI 25")
	for id in [COL, ENG, PAK]:
		select_level(id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,196):
		var entry: Dictionary = campaign.next_level()
		if entry.get("campaign_level") != n or not campaign.record_result({"scenario_id":entry.id,"outcome":"win"}):
			ck(false, "Could not seed first clear for level %d" % n)
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 103089 and campaign.is_cleared(PRIOR) and campaign.is_unlocked(COL) and not campaign.is_unlocked(ENG) and not campaign.is_unlocked(PAK), "Dubai clear opens only Colombo")

	launch(COL,"Colombo, Sri Lanka","R Premadasa Stadium","Pakistan vs Sri Lanka","Night","night",990,101,6,140)
	ck(pair("Sohail","Umar","Lasith") and m.match_card.names[8] == "Gul", "Colombo opens with Sohail facing, and Umar and Gul distinct")
	clear_stale_banner()
	await shot("story-196-colombo-start-844")
	seq([4,0,0,0,1])
	deliver(0,"W")
	ck(m.runs == 107 and m.balls == 101 and m.match_card.extras.W == 1 and m.match_card.bat[7].r == 8 and m.match_card.bat[5].r == 16, "First wide adds a team run but not a legal ball or batter run")
	over([1])
	ck(m.runs == 108 and m.balls == 102 and pair("Umar","Sohail","Ajantha"), "Lasith's 17th leaves Umar facing Ajantha")
	seq([2,2,1])
	deliver(0,"",true,"stumped")
	ck(m.wickets == 7 and m.runs == 113 and m.balls == 106 and m.match_card.bat[7].out and m.match_card.bat[7].r == 8 and pair("Gul","Umar","Ajantha"), "Ajantha stumps Sohail; Gul takes strike without a manual swap")
	clear_stale_banner()
	await shot("story-196-colombo-stumping-844")
	over([0,0])
	ck(m.runs == 113 and m.balls == 108 and pair("Umar","Gul","Lasith"), "Over boundary returns strike to Umar")
	seq([0,1,0])
	deliver(0,"W")
	ck(m.runs == 115 and m.balls == 111 and m.match_card.extras.W == 2 and m.match_card.bat[8].r == 0, "Second wide also stays team-only")
	over([0,1,1])
	ck(m.runs == 117 and m.balls == 114 and pair("Umar","Gul","Nuwan"), "Nuwan starts the last over against Umar")
	seq([0,0,1,1,4,0])
	ck(m.match_card.bat[5].r == 29 and not m.match_card.bat[5].out and m.match_card.bat[8].r == 2 and not m.match_card.bat[8].out, "Umar 29 and Gul 2 unbeaten")
	var col_history := "Pakistan reached 123 for seven in 20 overs and lost by 16 runs. Sri Lanka defended 139 to reach the final."
	await finish(COL,"loss",123,7,120,103089,col_history)
	ck(m.story.card_title.text == "FELL SHORT" and not campaign.is_unlocked(ENG), "Historical loss is unpaid and does not unlock England")
	clear_stale_banner()
	await shot("story-196-colombo-honest-loss-844")
	ck(press("RETRY") and m.runs == 101 and m.wickets == 6 and m.balls == 96 and pair("Sohail","Umar","Lasith"), "Retry restores Colombo's exact checkpoint")
	over([6,6,6,6,6,6])
	deliver(6)
	await finish(COL,"win",143,6,103,104079,col_history)
	ck(m.story.card_title.text == "TARGET CHASED" and "What really happened" in m.story.card_body.text, "Rewrite keeps Sri Lanka's real semifinal win separate")
	ck(campaign.is_unlocked(ENG) and press("MAP") and map._chapter == T20 and map._current == COL and not map._reward.visible, "Colombo pays 990 and opens England's Pallekele chase")

	launch(ENG,"Pallekele, Sri Lanka","Pallekele International Cricket Stadium","England vs New Zealand","Dusk","dusk",995,126,2,149)
	ck(pair("Luke","Eoin","Kyle") and m.match_card.names[4] == "Jos" and m.match_card.names[5] == "Jonny", "Luke opens the dusk chase with Eoin")
	clear_stale_banner()
	await shot("story-197-pallekele-dusk-start-844")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.runs == 127 and m.balls == 98 and m.wickets == 3 and m.match_card.bat[3].r == 30 and m.match_card.bat[3].out, "Eoin is caught for 30 off Kyle")
	# The batters crossed on Eoin's catch. Luke faces with Jos the new partner.
	m.swap_strike()
	ck(pair("Luke","Jos","Kyle"), "Crossed catch puts Luke on strike")
	clear_stale_banner()
	await shot("story-197-pallekele-crossed-catch-844")
	deliver(0,"W")
	over([1,1,4,4])
	ck(m.runs == 138 and m.balls == 102 and m.match_card.extras.W == 1 and m.match_card.bat[2].r == 76 and pair("Jos","Luke","Daniel"), "Luke's two fours end Kyle's over")
	seq([0,1])
	deliver(1,"LB")
	ck(m.runs == 140 and m.balls == 105 and m.match_card.extras.LB == 1 and m.match_card.bat[2].r == 76 and pair("Jos","Luke","Daniel"), "Team-only leg bye returns strike to Jos")
	over([0,0,1])
	ck(m.runs == 141 and m.balls == 108 and pair("Jos","Luke","Doug"), "Doug starts the 19th against Jos")
	deliver(1)
	deliver(0,"",true,"caught")
	ck(m.wickets == 4 and m.match_card.bat[2].out and m.match_card.bat[2].r == 76 and pair("Jonny","Jos","Doug"), "Luke's catch is uncrossed; Jonny takes strike")
	deliver(4)
	deliver(0,"W")
	ck(m.runs == 147 and m.balls == 111 and m.match_card.extras.W == 2 and m.match_card.bat[5].r == 4, "Second wide leaves two needed and uses no ball")
	seq([1,1])
	ck(m.match_card.bat[4].r == 5 and not m.match_card.bat[4].out and m.match_card.bat[5].r == 5 and not m.match_card.bat[5].out, "Jonny and Jos finish on five apiece; Jos hits the winning single")
	await finish(ENG,"win",149,4,113,105074,"England reached 149 for four in 18.5 overs and won by six wickets.")
	clear_stale_banner()
	await shot("story-197-pallekele-england-win-844")
	ck(campaign.is_unlocked(PAK) and press("MAP") and map._chapter == T20 and map._current == ENG and not map._reward.visible, "England pays 995 and opens Pakistan's Pallekele chase")

	launch(PAK,"Pallekele, Sri Lanka","Pallekele International Cricket Stadium","Pakistan vs Bangladesh","Night","night",1000,150,2,176)
	ck(pair("Nasir","Kamran","Mahmudullah") and m.match_card.names[5] == "Umar" and m.match_card.names[9] == "Gul", "Nasir opens the night chase with Kamran")
	clear_stale_banner()
	await shot("story-198-pallekele-night-start-844")
	seq([1,1,4,6])
	ck(m.runs == 162 and m.balls == 100 and m.match_card.bat[2].r == 26, "Nasir's six takes Pakistan to 162/2")
	clear_stale_banner()
	await shot("story-198-pallekele-nasir-six-844")
	deliver(1,"LB")
	ck(m.runs == 163 and m.balls == 101 and m.match_card.extras.LB == 1 and m.match_card.bat[2].r == 26 and pair("Kamran","Nasir","Mahmudullah"), "Leg bye adds a team run and puts Kamran on strike")
	over([4])
	ck(m.runs == 167 and m.balls == 102 and pair("Nasir","Kamran","Abdur"), "Nasir faces Abdur after Kamran's four")
	over([1,1,1,0,0,1])
	ck(m.runs == 171 and m.balls == 108 and pair("Kamran","Nasir","Shafiul"), "Kamran faces Shafiul with five needed")
	seq([1,1,0])
	deliver(0,"W")
	ck(m.runs == 174 and m.balls == 111 and m.match_card.extras.W == 1 and m.match_card.bat[3].r == 18, "Wide leaves two needed but no legal ball used")
	deliver(4)
	ck(m.match_card.bat[2].r == 29 and not m.match_card.bat[2].out and m.match_card.bat[3].r == 22 and not m.match_card.bat[3].out, "Winning boundary takes Pakistan past the target, Nasir 29 and Kamran 22 unbeaten")
	await finish(PAK,"win",178,2,112,106074,"Pakistan reached 178 for two in 18.4 overs and won by eight wickets.")
	clear_stale_banner()
	await shot("story-198-pallekele-pakistan-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == PAK and ("T20 122/%d" % t20_total) in map._progress.text and not map._reward.visible and not m.story.is_active(), "Pakistan pays 1,000 and returns to Map; T20 122 cleared")
	print("CHASE PATHS 196-198: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
