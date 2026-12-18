extends SceneTree

var m: Node
var failures := 0
var cases := 0
var visual := false
var output := "user://field-play/"

func _initialize():
	call_deferred("run")

func check(ok: bool, name: String):
	cases += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", name)

func shot(name: String, focus: Vector3, offset: Vector3):
	if not visual:
		return
	m.cam.position = focus + offset
	m.cam.look_at(focus)
	m.cam.fov = 46.0
	m.ui.banner.hide()
	await process_frame
	m.cam.look_at(focus)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output + name + ".png")

func park():
	for f: Node3D in m.fielders:
		f.visible = false
		f.position = Vector3(-8, 0, -8)
	m.state = m.HITBALL
	m.ball_live = true
	m.pickup.clear()
	m.catch_rolls.clear()
	m.catch_plan.clear()
	m.catch_caller = null
	m.keeper_exchange.clear()
	m.body_blocks.clear()
	m.bounced = false
	m.ball_rolling = false
	m.cur_wide = false
	m.cur_noball = false
	m.free_hit = false
	m.runs_started = false
	m.resolved = false
	m.pad_checked = false
	m.contacted = false
	m.force_extra = ""
	m.chase_clock = 0.0
	m.balls = 0
	m.freeze_t = 0.0
	m.inbound_clock = 0.0
	m.clear_held_ball()
	for tw in get_processed_tweens(): tw.kill()

func run():
	visual = DisplayServer.get_name() != "headless"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--field-proof="):
			output = arg.trim_prefix("--field-proof=").trim_suffix("/") + "/"
	if visual:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.cam_rig.set_process(false)
	m.flow.mode = "match"
	m.fast = true
	m.auto_play = false
	var f: Node3D = m.fielders[0]
	var g: Node3D = m.fielders[1]
	var ap: AnimationPlayer = f.get_meta("anim")
	park()
	f.visible = true
	g.visible = true
	f.position = Vector3(2,0,2)
	g.position = Vector3(3.05,0,1.25)
	m.catch_plan = {"f": f, "at": Vector2(2.8,2), "time": 0.56}
	m.chase_clock = 2.0
	var prior := g.position
	m.move_fielders(0.11)
	check(m.catch_caller == f and ap.current_animation == "field_mine" and g.position.distance_to(Vector3(2.8,0,2)) > prior.distance_to(Vector3(2.8,0,2)), "Committed catcher calls mine and teammate clears")
	m.Chars.play_controlled(f, "field_mine")
	ap.seek(0.18, true)
	m.show_flying_ball(Vector3(2.9,2.32,2.12))
	await shot("mine", f.position + Vector3(.3,1.18,0), Vector3(3.0,1.35,4.3))
	park()
	f.visible = true
	f.position = Vector3(13,0,-7)
	m.bounced = true
	m.ball_rolling = true
	m.ball_pos = Vector3(18.8,0.16,3)
	m.ball_vel = Vector3(15,0,0)
	m.Chars.play(f,"field_sprint")
	f.set_meta("last_clip", "field_sprint")
	m.move_fielders(0.06)
	check(m.chase_orders.is_empty() and ap.current_animation == "field_brake", "A hard ground shot that wins to the roof edge makes the chaser pull up")
	var backup: Vector2 = m.backup_lane(Vector2(1,1), Vector2.RIGHT, Vector2(-4,3))
	check(backup.x > 2.5 and backup.y > 2.5,"Backup cuts across and ahead of the primary chase rather than following")
	park()
	f.visible = true
	g.visible = true
	f.position = Vector3(-4,0,0)
	g.position = Vector3(0,0,4)
	m.ball_pos = Vector3(-3,0.17,0)
	m.bounced = true
	var lane: Array = [{"p":Vector3(0,0.18,0),"v":Vector3(9,0,0),"t":1.75,"ground":true,"rest":false}]
	var choices: Array = m.interception_orders(lane)
	check(choices.size() == 2 and choices[0].f == g,"Equal-range runner crossing the lane beats the fielder trailing it")
	park()
	f.visible = true
	f.position = Vector3(4,0,4.2)
	m.bounced = true
	m.ball_pos = Vector3(4.1,0.17,4.19)
	m.ball_vel = Vector3(15,0,0)
	m.show_flying_ball(m.ball_pos)
	check(not m.field_ground_contact(Vector3(3.85,0.17,4.19)) and m.body_blocks.has(f.get_instance_id()) and m.ball_vel.length() < 5 and m.pickup.is_empty(), "Swept body contact deflects a hard roller without an instant gather")
	m.ball_pos += m.ball_vel * 0.12
	m.show_flying_ball(m.ball_pos)
	m.Chars.play_controlled(f, "field_brake")
	ap.seek(.16,true)
	await shot("half-stop", f.position+Vector3(0,.90,0), Vector3(-3.7,1.28,2.88))
	check(m.field_ground_contact(Vector3(4.1,0.17,4.19)) and m.pickup.phase == "gather", "Half-stop can be gathered once the ball slows")
	# Follow the exact release keys and check the hand/ball handoff.
	var gathered := false
	var release := false
	for i in range(120):
		m.advance_pickup(.01)
		if m.pickup.get("phase") == "throw":
			gathered = true
		if m.pickup.get("phase") == "return":
			release = m.ball.visible and m.ball_pos.distance_to(m.hand_point(f)) < 0.03
			break
	check(gathered and release,"Gather, set and throw are consecutive; the released ball starts in the hand")
	var short_arc: float = m.pickup.arc
	park()
	f.visible = true
	f.position = Vector3(10,0,-6.4)
	m.pickup = {"f":f,"style":"field_collect","phase":"rise","elapsed":0.19,"runs":0,"fumble":false,"start":f.position,"relay_done":true,"recovery":1,"end":m.Z_STUMPS}
	m.hold_ball_with(f)
	m.prepare_return_throw(f,m.Z_STUMPS)
	m.launch_field_throw(f)
	check(m.pickup.arc > short_arc + .5 and m.pickup.skip, "Deep keeper-end return loops higher and can bounce")
	m.pickup.elapsed = m.pickup.dur * .82
	m.advance_field_throw(.01)
	check(m.ball_pos.y < .24, "The skip reaches the surface before bouncing to the keeper")
	await shot("skim", m.ball_pos+Vector3(0,.7,0), Vector3(4.3,1.8,5.5))
	check(m.throw_scatter(21) > m.throw_scatter(11) * 2.0 and m.throw_scatter(11) > m.throw_scatter(5), "Return scatter increases with distance")
	for i in range(240):
		if m.state == m.FLIGHT: break
		m.advance_pickup(.01)
	check(m.keeper_exchange.get("phase") == "hold" and m.ball_live, "A routine keeper-side return stays in the hand for the bowler lob")
	for i in range(145):
		if m.state == m.BETWEEN: break
		m.advance_keeper_exchange(.01)
	check(m.state == m.BETWEEN and m.held_hb == m.bowler.get_meta("model").get_meta("hand_ball"), "Keeper gives the same ball back to the bowler before it is scored")
	park()
	m.TOTAL_BALLS = 24
	m.keeper_over = -1
	var all_spin := true
	var all_pace := true
	for i in range(6):
		all_pace = all_pace and m.planned_over_delivery(0).type not in m.SPIN_TYPES
		m.set_preball_depth("fast")
	var depth: float = m.keeper.position.z
	for i in range(6):
		all_spin = all_spin and m.planned_over_delivery(1).type in m.SPIN_TYPES
	m.set_preball_depth("offspin")
	check(all_pace and all_spin and depth - m.keeper.position.z > 1.1, "Pace and spin overs keep a consistent stance depth")
	m.Chars.play_controlled(m.keeper, "keeper_up")
	(m.keeper.get_meta("anim") as AnimationPlayer).seek(.38, true)
	await shot("standing-up", m.keeper.position + Vector3(0,.76,-.35),Vector3(3.7,1.1,-3.45))
	m.state = m.FLIGHT
	m.ball_pos = Vector3(3.9,.3,11.55)
	m.ball_vel = Vector3(.24,0,1.2)
	m.show_flying_ball(m.ball_pos)
	var keeper_start: Vector3 = m.keeper.position
	for i in range(160):
		if m.track_keeper_delivery(.01): break
	var collected: bool = m.keeper_exchange.get("phase") == "take" or m.pickup.get("f") == m.keeper
	check(m.keeper.position.distance_to(keeper_start) > 1.5 and collected, "Keeper runs after a missed ball, then picks it up")
	park()
	f.visible = true
	f.position = Vector3(2,0,5.3)
	m.show_flying_ball(Vector3(2.8,.64,5.4))
	m.ball_vel = Vector3(2,-.21,.7)
	m.pad_checked = true
	m.force_extra = "catch"
	m.try_short_chance()
	check(m.try_live_catch() and m.pickup.clip == "field_scoop", "Low bat-pad chance uses a real inner-ring scoop catch")
	m.advance_pickup(.22)
	await shot("scoop", f.position+Vector3(0,.7,.12),Vector3(3.0,1.1,3.1))
	for fld: Node3D in m.fielders: fld.visible = true
	m.reset_fielders(false)
	check(ap.current_animation == "field_set" and m.fielders.all(func(k): return k.get_meta("last_clip", "") == "keeper_ready"), "Every fielder plants and resets to the ready stance")
	var base: Array = m.fielder_home.duplicate()
	m.ex.diff_i = 1
	m.ex.hit_hist.clear()
	for i in range(3): m.ex.record_shot(i, false, Vector3(12.0,0,7.1))
	m.ex.adapt_field()
	check(m.ex.last_field_zone == 2 and m.fielder_home != base, "Recent scoring and dot-ball shot vectors fill the preferred wagon-wheel sector")
	# Measure tiredness on the same legal path for both chases.
	m.TOTAL_BALLS = 48
	m.balls = 0
	f.position = Vector3(8, 0, 12)
	var before := f.position
	m.go_to_ball(f, Vector2(9,0),.1)
	var fresh := f.position.distance_to(before)
	var fresh_clip := ap.current_animation
	f.position = before
	m.balls = 43
	m.go_to_ball(f, Vector2(9,0),.1)
	check(f.position.distance_to(before) < fresh * .81 and fresh_clip == "field_sprint" and ap.current_animation == "run", "Late in a long innings the same chase jogs and covers less distance")
	print("FIELD PLAY %d/%d" % [cases - failures, cases])
	quit(1 if failures else 0)
