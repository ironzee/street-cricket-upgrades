extends SceneTree
var m: Node
var out := ""
var bad := 0
var checks := 0
func _initialize(): call_deferred("go")
func ck(ok: bool, desc: String):
	checks += 1
	if not ok: bad += 1
	print("PASS " if ok else "FAIL ",desc)
func snap(name: String, close := false):
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	m.ui.banner.hide()
	m.ui._process(0.0)
	m.cam.position = Vector3(-3.2,7.6,20.6)
	m.cam.look_at(Vector3(0,.7,-3.6))
	m.cam.fov = 65
	if close:
		m.cam.position = Vector3(-5.8,3.25,14.8)
		m.cam.look_at(Vector3(-3.8,.95,7.4))
		m.cam.fov = 61
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func settle():
	for tw in m.field_reset_tweens:
		if tw.is_valid(): tw.custom_step(2.0)
func umpire_alignment(to: Vector3) -> float:
	var offset: Vector3 = to - m.sq_umpire.position
	offset.y = 0.0
	return (m.sq_umpire.global_transform.basis.z as Vector3).normalized().dot(offset.normalized())
func go():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): out = arg.get_slice("=",1)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for n in [m,m.flow,m.bowl,m.ui,m.cam_rig,m.head_look]: n.set_process(false)
	var normal: Array = [Vector3(-8,0,-4),Vector3(8,0,-5),Vector3(-3,0,-14),Vector3(6,0,-13)]
	m.flow.mode = "match"
	m.ex.set_difficulty("NORMAL")
	m.meta.stats.matches = 1
	m.ui.goto("")
	m.set_lefty(false)
	m.begin_innings()
	m.next_ball()
	ck(m.batting_field_base == normal,"Opening powerplay did not overwrite normal positions")
	ck(m.fielders.all(func(f):return absf(f.position.x) >= 2.45),"Opening jog does not line up the fielders on the strip")
	settle()
	var slots: Array = m.fielders.map(func(f):return f.position)
	ck(slots == m.BATTING_POWERPLAY_SPOTS and m.pp_active,"Powerplay uses one slip and three spaced fielders")
	ck(slots.filter(func(p):return (p as Vector3).distance_to(Vector3(0,0,8)) <= 6.0).size()==1,"Only one outfielder is stationed within six units of striker stumps")
	ck(umpire_alignment(m.batter.position) > .999,"Square-leg umpire's visible face points to the batter before release")
	await snap("powerplay")
	m.balls = 5
	m.next_ball()
	settle()
	ck(m.pp_active and m.fielders.all(func(f): return absf(f.position.x) >= 2.45),"Run-up approach stays off the pitch late in the powerplay")
	m.balls=6
	m.next_ball()
	settle()
	ck(not m.pp_active and m.fielders.map(func(f):return f.position)==normal,"Regular field is restored once six legal deliveries are complete")
	m.balls=7
	m.runs=4
	m.wickets=2
	m.next_ball()
	settle()
	m.update_score_hud()
	ck(m.fielders.map(func(f):return f.position)==normal,"Regular field stays spread at the reported 4/2, 1.1 overs")
	await snap("post-powerplay")
	await snap("square-leg-umpire",true)
	var dummy := Vector3(8.0,0,-7.0)
	m.turn_square_leg_toward(dummy,.50)
	m.square_leg_turn.custom_step(.55)
	ck(umpire_alignment(dummy) > .999,"Square-leg umpire faces the live shot")
	m.square_leg_face_batter(.50)
	m.square_leg_turn.custom_step(.55)
	ck(umpire_alignment(m.batter.position) > .999,"Square-leg umpire faces the batter again after the return")
	m.set_lefty(true)
	m.begin_innings()
	m.next_ball()
	settle()
	ck(is_equal_approx(m.fielders[0].position.x,-2.65),"Left-handed powerplay mirrors the close catcher")
	m.bowl.start(0,"first")
	m.bowl.set_field_preset("ATTACK")
	ck(m.bowl.field_home[0] == Vector3(-3,0,-1),"Player-controlled bowling keeps its separate ATTACK preset")
	m.begin_innings()
	ck(m.batting_field_base == normal,"Batting after bowling does not inherit the player bowling positions")
	print("FIELD SHAPES %d/%d" % [checks-bad,checks])
	quit(1 if bad else 0)
