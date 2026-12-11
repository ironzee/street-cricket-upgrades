extends SceneTree
var m: Node
var b: Node
var checks := 0
var errors := 0
var out := ""
func _initialize(): call_deferred("go")
func ck(ok: bool, label: String):
	checks += 1
	if not ok: errors += 1
	print("PASS " if ok else "FAIL ",label)
func snap(name: String, at: Vector3):
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	m.cam.position = at + Vector3(4.8,2.4,3.8)
	m.cam.look_at(at)
	m.cam.fov = 46
	m.ui._process(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/"+name+".png")
func prepare(x: float,y: float,z: float,v: Vector3):
	b.begin_ball()
	b.phase = "fly"
	b.outcome = "dot"
	b.out_runs = 0
	b.is_miss = true
	b.passed = true
	b.stump_checked = z >= m.Z_STUMPS
	b.bounced = true
	b.dd = m.ph.make_delivery("fast")
	b.launch_data = m.ph.launch(b.dd,Vector3(0,2.12,-10),m.ball_kind)
	b.pos = Vector3(x,y,z)
	b.vel = v
func go():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): out = arg.get_slice("=",1)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	b = m.bowl
	m.set_process(false)
	m.flow.set_process(false)
	m.ui.set_process(false)
	b.set_process(false)
	m.cam_rig.set_process(false)
	m.head_look.set_process(false)
	m.flow.mode = "match"
	m.ui.goto("")
	b.start(0,"first")
	b.set_process(false)
	m.auto_play = false
	m.fast = false
	m.rain_on = false
	m.meta.rules_preset = 0
	m.meta.trial_ball = false
	prepare(.20,1.12,m.keeper.position.z+.07,Vector3.ZERO)
	b.step_fly(.017)
	ck(b.phase == "keeper" and b.keeper_play.beat == "gather","Player delivery clean miss reaches the gloves")
	for i in 76:
		if b.phase != "keeper": break
		b.step_keeper_play(.025)
	ck(b.r_balls == 1 and b.r_runs == 0 and m.held_hb == m.bowler.get_meta("model").get_meta("hand_ball"),"Clean take is a dot; bowler receives the return")
	prepare(.78,.5,6.39,Vector3(0,0,9.0))
	var pad := Vector3.INF
	for zi in range(64,78):
		for xi in range(-9,15):
			var at := Vector3(xi*.10,.45,zi*.10)
			if m.Chars.pad_touch(m.batter,at,.085):
				pad = at
				break
		if pad != Vector3.INF: break
	ck(pad != Vector3.INF,"Found a posed pad at a valid impact height")
	if pad != Vector3.INF:
		b.pos = pad - Vector3(0,0,.01)
		b.step_fly(.007)
		ck(b.pad_deflection and b.phase == "keeper" and b.vel.x != 0.0,"Pad collision sends the physical ball into keeper chase")
		if b.phase == "keeper":
			# Use a seeded long chase, without fabricating the ledger or runner state.
			m.keeper.position = Vector3(6,0,9.9)
			var saw := false
			for i in 560:
				if b.phase != "keeper": break
				b.step_keeper_play(.0125)
				if not saw and b.keeper_play.runner:
					saw = true
					m.ui.banner.hide()
					m.ui.show_bowl_hud(false)
					b.show_selector(false)
					await snap("keeper-chase",Vector3(1.2,.9,8.1))
			ck(saw and b.phase == "gap","Opposition runners start while the keeper is chasing and the play resolves")
			ck(b.out_runs > 0 and b.outcome == "run_out" and b.running_extra == "LB" and b.card.extras.LB == b.out_runs,"Completed leg-bye counts before the keeper runs out the next runner")
			ck(b.r_runs == b.out_runs and b.r_wkts == 1 and b.card.figures[0].r == 0 and b.card.figures[0].w == 0 and b.card.bat[0].r == 0,"Leg-bye and run-out stay off the bowler and striker figures")
			m.field_bark.hide()
			await snap("keeper-run-out",Vector3(0,.75,m.Z_STUMPS))
	print("INTERACTIVE KEEPER %d/%d" % [checks-errors,checks])
	quit(1 if errors else 0)
