extends SceneTree
# Checks both live bowling paths and captures the aim feedback on request.
var m
var failures := 0
var checks := 0
var baseline := false
var out := ""
func _initialize(): call_deferred("go")
func ck(ok: bool, label: String):
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label)
func frame(tag: String, dir: float):
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	m.bowl.t = asin(dir) / 2.1
	m.bowl._process(0.0)
	m.ui.banner.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(tag + ".png"))
func go():
	for arg in OS.get_cmdline_user_args():
		if arg == "--baseline": baseline = true
		if arg.begins_with("--accuracy-proof="): out = arg.trim_prefix("--accuracy-proof=")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.bowl.set_process(false)
	m.cam_rig.set_process(false)
	m.meta.hints_seen = true
	m.ui.goto("")
	m.flow.mode = "match"
	m.fast = true
	m.rng.seed = 27123
	m.next_ball()
	var wides := 0
	var no_balls := 0
	var draws := 1800
	for i in draws:
		m.pending_dd = m.ph.make_delivery("fast", "good", "off")
		m.deliver()
		wides += int(m.cur_wide)
		no_balls += int(m.cur_noball)
	print("BOT RELEASES ", wides, "/", draws," wide, ", no_balls," no ball")
	if not baseline:
		ck(wides >= 10 and wides <= 55 and no_balls >= 50 and no_balls <= 125,"AI wides rare without removing wides or suppressing no-balls")
		m.force_extra = "wide"
		m.deliver()
		ck(m.cur_wide and not m.cur_noball and absf(m.dd.x_t) > m.ph.WIDE_LINE_X,"Forced bot wide still travels off line")
		m.force_extra = "noball"
		m.balls = 0
		m.deliver()
		ck(m.cur_noball and not m.cur_wide,"No-ball remains a separate fault")
	m.force_extra = ""
	m.bowl.start(0, "first")
	await frame("ordinary-aim", 0.9)
	await frame("edge-aim", 0.999)
	var user_wides := 0
	var meter_rng := RandomNumberGenerator.new()
	meter_rng.seed = 1049
	for i in 20000:
		var dir := sin(float(i) * TAU / 20000.0)
		var scatter := meter_rng.randf_range(-1, 1)
		var side: float = 1.6 * dir + scatter * 0.07 if baseline else m.ph.aimed_bowling_line(dir) + scatter * m.ph.USER_BOWL_LINE_JITTER
		user_wides += int(absf(side) > 1.35)
	print("EVEN-TIME AIM METER ", user_wides,"/20000 possible wides")
	m.bowl.sel_type = "fast"
	m.bowl.pow_v = 0.65
	for aim: float in [-1.0, -0.90, 0.0, 0.90, 1.0]:
		m.bowl.locked_dir = aim
		m.bowl.prepare_delivery()
		m.bowl.deliver()
		print("USER RELEASE ", aim, " x=", m.bowl.dd.x_t," call=", m.bowl.outcome)
		if not baseline:
			ck((m.bowl.outcome == "wide") == (absf(aim) == 1.0),"Live delivery classifies aim %.2f correctly" % aim)
			m.ui.set_bowl_dir(aim)
			ck(m.ui.bowl_dir.risky == (absf(aim) == 1.0),"Clear warning for aim %.2f" % aim)
	if not baseline:
		ck(user_wides >= 800 and user_wides <= 1900,"Only a small fraction of the moving meter can cause a wide")
		m.bowl.locked_dir = 1.0
		m.bowl.pow_v = 1.0
		m.bowl.prepare_delivery()
		m.bowl.deliver()
		ck(m.bowl.no_ball and m.bowl.outcome != "wide","One delivery cannot be both a wide and a no-ball")
	print("BOWLING ACCURACY %d/%d" % [checks-failures,checks])
	quit(1 if failures else 0)
