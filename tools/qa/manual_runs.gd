extends SceneTree
# #115: manual running between the wickets. The batters hold their crease until
# the player calls a run; repeat calls add legs while the ball is live, and a
# late call into a thrown-up return is a run out. The automated harness keeps
# the old automatic running.
var m: Node
var fails := 0
var checks := 0
var visual := false
var output := "user://manual-runs/"
func _initialize(): call_deferred("go")
func ck(ok: bool, label: String):
	print("PASS " if ok else "FAIL ", label)
	checks += 1
	if not ok: fails += 1
func frame(name: String, target: Vector3, offset: Vector3):
	if not visual: return
	m.cam.position = target + offset
	m.cam.look_at(target)
	m.cam.fov = 48.0
	m.ui.banner.hide()
	await process_frame
	m.cam.look_at(target)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output + name + ".png")
func reset():
	m.clear_held_ball()
	m.kill_run_tweens()
	if m.bowler_walk_tw and m.bowler_walk_tw.is_valid(): m.bowler_walk_tw.kill()
	if m.deject_tw and m.deject_tw.is_valid(): m.deject_tw.kill()
	m.restore_stumps()
	m.hud_timing.modulate.a = 0.0
	for tw in get_processed_tweens(): tw.kill()
	for n in [m.batter,m.nonstriker,m.keeper,m.bowler]:
		n.rotation = Vector3.ZERO
		m.Chars.play(n,"idle")
	m.batter.position = Vector3(.68,0,7)
	m.nonstriker.position = Vector3(-.85,0,-8)
	m.bowler.position = Vector3(-1.5,0,-7.40)
	m.bowler.scale.x = abs(m.bowler.scale.x)
	m.keeper.scale.x = abs(m.keeper.scale.x)
	m.keeper.position = Vector3(0,0,9.1)
	m.runs_started = false
	m.live_run_count = 0
	m.run_elapsed = 0.0
	m.running_extra = ""
	m.wickets = 0
	m.runs = 0
	m.balls = 0
	m.contacted = true
	m.resolved = true
	m.waiting_for_guard = false
	m.walk_pending = false
	m.state = m.HITBALL
	m.ball_live = true
	m.cur_noball = false
	m.cur_wide = false
	m.free_hit = false
	m.trial_live = false
	m.freeze_t = 0.0
	m.force_extra = ""
	m.pickup.clear()
	m.keeper_exchange.clear()
	m.body_blocks.clear()
	m.catch_rolls.clear()
	m.catch_plan.clear()
	m.last_return.clear()
	m.rope_used = false
	for i in range(m.fielders.size()):
		m.fielders[i].position = Vector3(-12+i*6,0,-2.5)
		m.fielders[i].visible = true
		m.Chars.play(m.fielders[i], "idle")
func run_logic(steps: int):
	for i in range(steps):
		if m.state == m.FLIGHT and not m.keeper_exchange.is_empty():
			if m.runs_started: m.advance_live_runs(.01)
			m.advance_keeper_exchange(.01)
		elif m.state == m.HITBALL and not m.pickup.is_empty():
			if m.runs_started: m.advance_live_runs(.01)
			m.advance_pickup(.01)
		elif m.state == m.BETWEEN:
			break
		else:
			break
func ball_to_fielder(at := Vector3(3.0, 0.0, 14.2)):
	# A played ball resting near a fielder, gathered where it stopped.
	var f: Node3D = m.fielders[0]
	f.position = at
	m.ball_pos = f.position + Vector3(0.05, 0.1, 0.0)
	m.ball_vel = Vector3.ZERO
	m.ball_rolling = true
	m.begin_pickup(f)
func go():
	visual = DisplayServer.get_name() != "headless"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--runs-proof="):
			output = arg.trim_prefix("--runs-proof=").trim_suffix("/") + "/"
	if visual:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	for tw in get_processed_tweens(): tw.kill()
	m.cam_rig.set_process(false)
	m.fast = true
	m.flow.mode = "match"
	m.auto_play = false
	m.cam_rig.reduce_motion = true

	# --- Button availability and labels ---
	reset()
	m.ball_live = false
	ck(not m.run_button_live(), "No Run call before the ball is live")
	m.ball_live = true
	ck(m.run_button_live(), "Run call is offered once the ball is live after contact")
	m.update_run_button()
	ck(m.btn_run.visible and m.btn_run.text == "RUN", "Button shows RUN for the first call")
	m.ball_live = false
	m.update_run_button()
	ck(not m.btn_run.visible, "Button hides when the ball is dead")
	m.auto_play = true
	m.ball_live = true
	m.update_run_button()
	ck(not m.btn_run.visible, "Automated harness never shows the button")
	m.auto_play = false

	# --- Choosing not to run: the batters hold and the ball is a dot ---
	reset()
	ball_to_fielder()
	ck(m.run_button_live(), "Run call is offered while the fielder gathers")
	run_logic(400)
	ck(m.state == m.BETWEEN, "Unrun ball returns and the delivery ends")
	ck(not m.runs_started and m.runs == 0 and int(m.last_return.get("runs", -1)) == 0, "No call means no run: batters stay home and the ball is a dot")
	ck(m.batter.position.distance_to(Vector3(.68,0,7)) < 0.05 and m.nonstriker.position.distance_to(Vector3(-.85,0,-8)) < 0.05, "Batters never left their creases")

	# --- One call, one run ---
	reset()
	m._on_run_pressed()
	ck(m.runs_started and m.live_run_count == 1, "First call starts a single")
	m.update_run_button()
	ck(m.btn_run.text == "RUN 2", "Button offers the second run while the ball stays live")
	m.update_run_button()
	await frame("run-button", Vector3(0,0.8,7.2), Vector3(-3.4,2.0,4.6))
	m.advance_live_runs(1.45)  # the leg is nearly run by the time the fielder gathers
	ball_to_fielder()
	run_logic(600)
	ck(m.runs == 1 and m.wickets == 0, "Single completes and scores")

	# --- Repeat calls keep running until the ball is dead ---
	reset()
	m._on_run_pressed()
	m.advance_live_runs(m.RUN_LEG_TIME)
	ck(m.live_completed_runs() == 1, "First leg is complete before the second call")
	m._on_run_pressed()
	ck(m.live_run_count == 2, "Second call turns the batters for another")
	m.advance_live_runs(0.75)
	m.update_run_button()
	await frame("second-run", Vector3(0,0.6,0), Vector3(9.0,5.0,10.0))
	ball_to_fielder(Vector3(12.0, 0.0, 12.2))  # too far out for a flat shy
	run_logic(900)
	ck(m.runs == 2 and m.wickets == 0, "Two called runs both score")

	# --- A late call into the return is a run out ---
	reset()
	var f0: Node3D = m.fielders[0]
	f0.position = Vector3(1.55,0,5.9)
	m.pickup = {"f":f0,"style":"field_collect","phase":"throw","elapsed":0.0,"runs":0,"end":m.Z_STUMPS,"relay_done":false,"recovery":0,"fumble":false,"start":f0.position}
	m.hold_ball_with(f0)
	m.prepare_return_throw(f0, m.Z_STUMPS)
	m.launch_field_throw(f0)
	m.pickup.direct = false
	m.pickup.throw_error = 0.0
	m.pickup.goal = Vector3(0.0,1.02,m.Z_STUMPS + 0.84)
	run_logic(5)
	m._on_run_pressed()
	ck(m.runs_started, "Late call sends the runner anyway")
	var seen_decision := false
	for i in range(90):
		run_logic(1)
		if m.pickup.get("phase", "") == "decision":
			seen_decision = true
			break
	ck(seen_decision and not m.run_button_live(), "Judged wicket closes the Run call immediately")
	m._on_run_pressed()
	ck(not m.runs_started, "A tap after the judgment does not start a run")
	run_logic(90)
	m.update_run_button()
	ck(not m.btn_run.visible, "Button clears once the ball is dead")
	await frame("run-out", Vector3(0,0.75,8.2), Vector3(-3.6,1.5,-3.4))
	run_logic(260)
	ck(m.last_return.get("out", false), "Throw to the wickets beats the late runner")
	ck(m.wickets == 1 and m.runs == 0, "Run out is recorded with no completed run")

	# --- A bye can be stolen while the keeper chases ---
	reset()
	m.state = m.FLIGHT
	m.contacted = false
	m.resolved = false
	m.pad_checked = false
	m.keeper_exchange = {"phase": "bye_chase", "elapsed": 0.0}
	ck(m.run_button_live(), "Run call is offered during the keeper's bye chase")
	m._on_run_pressed()
	ck(m.runs_started and m.running_extra == "B", "Stealing a bye starts the run and scores it as a bye")

	# --- Automated harness regression: runs still start on their own ---
	reset()
	m.auto_play = true
	ball_to_fielder()
	run_logic(40)  # past the gather, before any shy at the stumps resolves
	ck(m.runs_started and m.live_run_count >= 1, "Auto play still starts the conceded runs without a call")
	m.auto_play = false

	print("MANUAL RUNS %d/%d" % [checks-fails,checks])
	quit(1 if fails else 0)
