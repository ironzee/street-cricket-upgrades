extends SceneTree
## Fixed-step actual bowling simulation. Optional native proofs use the live camera without repositioning.
var m: Node
var failures := 0
var out := ""
var sequence: Array[String] = []
var seed: int = 125
var trace_only := false
func _initialize(): call_deferred("run")
func check(ok: bool, message: String):
	print("PASS " if ok else "FAIL ", message)
	if not ok: failures += 1
func save(label: String):
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	await process_frame
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(out.path_join(label + ".png")) == OK, "Screenshot " + label)
func keeper_bounds(cam: Camera3D) -> bool:
	var k: Node3D = m.keeper.get_meta("mixamo", m.keeper)
	var viewport := root.get_visible_rect().grow(-10)
	for x: float in [-.55, .55]:
		for y: float in [0.0, 1.95]:
			var pt := k.global_position + Vector3(x, y, 0.0)
			if cam.is_position_behind(pt) or not viewport.has_point(cam.unproject_position(pt)): return false
	return true
func wings() -> int:
	var visible_count := 0
	for row: Dictionary in m.skyfx.birds + m.skyfx.flock + m.skyfx.circlers + m.mynas:
		if row.n.is_visible_in_tree(): visible_count += 1
	return visible_count
func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--camera-proof="): out = arg.trim_prefix("--camera-proof=")
		if arg.begins_with("--seed="): seed = int(arg.trim_prefix("--seed="))
		if arg == "--trace-only": trace_only = true
	if not out.is_empty(): DirAccess.make_dir_recursive_absolute(out)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_process(false)
	m.bowl.set_process(false)
	m.cam_rig.set_process(false)
	m.flow.set_process(false)
	m.head_look.set_process(false)
	RenderingServer.render_loop_enabled = false
	m.meta.trial_ball = false
	m.meta.hints_seen = true
	m.flow.force_defaults(false)
	m.flow.launch_match()
	m.set_time_of_day("day")
	m.fast = false
	m.rng.seed = seed
	m.bowl.sel_type = "spin"
	m.bowl.begin_ball()
	if not out.is_empty():
		# Let the regular HUD intro and imported idle clips advance before release.
		for frame in range(135): await process_frame
	m.bowl.touch_test = true # permits the two RELEASE presses in fixed-step QA
	m.bowl.dir_v = .05
	m.bowl.bowl_release()
	m.bowl.pow_v = .68
	m.bowl.bowl_release()
	m.bowl.touch_test = false
	var rig = m.cam_rig
	var shot_run := false
	var shot_in := false
	var shot_hit := false
	for frame in range(700):
		if not out.is_empty():
			await process_frame
			m._process(1.0 / 120.0)
		m.bowl._process(1.0 / 120.0)
		if not trace_only: rig._process(1.0 / 120.0)
		var phase: String = m.bowl.phase
		if phase in ["fly", "hit", "keeper", "gap"]:
			var bp: Vector3 = m.bowl.pos
			sequence.append("%s %s %d/%d/%d %d %d" % [phase, bp, m.bowl.r_runs, m.bowl.r_wkts, m.bowl.r_balls, m.bowl.out_runs, int(m.bowl.no_ball)])
		if trace_only:
			if phase == "gap": break
			continue
		if phase == "run" and m.bowl.t > .35 and not shot_run:
			check(is_equal_approx(m.cam.fov, rig.BOWL_WIDE_FOV), "Run-up is wide")
			check(keeper_bounds(m.cam), "Wide view contains the full keeper")
			check(m.keeper.position.z > m.Z_STUMPS and is_zero_approx(m.keeper.position.y), "Keeper is logically grounded behind stumps")
			m._process(0.0)
			check(wings() == 0, "No rooftop or airborne birds during user delivery")
			await save("01-bowling-wide-run-up")
			shot_run = true
		if phase == "fly" and m.bowl.pos.z > 4.1 and not shot_in:
			check(m.cam.fov < rig.BOWL_WIDE_FOV - 17.0, "Camera zooms in as live ball approaches")
			var bp: Vector3 = m.bowl.pos
			check(not m.cam.is_position_behind(bp) and root.get_visible_rect().has_point(m.cam.unproject_position(bp)), "Approaching ball stays inside the tight frame")
			await save("02-bowling-zoom-as-ball-nears")
			shot_in = true
		if phase == "hit" and m.bowl.hit_t > .74 and not shot_hit:
			check(m.cam.fov > rig.BOWL_CLOSE_FOV + 12.0, "Real hit widens the camera again")
			var bp: Vector3 = m.bowl.pos
			check(m.cam.unproject_position(bp).distance_to(root.get_visible_rect().get_center()) < 65.0, "After hit, the widening camera is still aimed at the ball")
			await save("03-bowling-wide-ball-follow")
			shot_hit = true
		if phase == "gap": break
	print("TRACE ", JSON.stringify(sequence))
	if trace_only:
		quit()
		return
	check(shot_run and shot_in and shot_hit, "Seed played all three phases without setting ball or camera transforms in QA")
	m.bowl.phase = "gap"
	m._process(0.0)
	check(wings() > 0, "Ambient birds return after play")
	m._on_pause()
	var paused: Transform3D = m.cam.global_transform
	rig._process(.10)
	check(m.cam.global_transform == paused, "Pausing freezes the camera")
	m._on_pause()
	rig.reduce_motion = true
	m.bowl.phase = "fly"
	rig._process(.10)
	check(is_equal_approx(m.cam.fov, rig.BOWL_WIDE_FOV), "Reduced motion keeps the still wide camera")
	rig.reduce_motion = false
	m.bowl.active = false
	m.state = m.BOWL_RUNUP
	m.bstyle = m.Chars.Teen.bowl_style("fast")
	for lefty: bool in [false, true]:
		m.lefty = lefty
		for spin: bool in [false, true]:
			m.set_keeper_depth(spin)
			for offset: float in [-1.30, .0, 1.30]:
				m.batter.position.x = offset
				for wide: bool in [false, true]:
					rig.pos = rig.WIDE_POS if wide else rig._on_batting_side(rig.CREASE_POS)
					rig.look = rig.WIDE_LOOK if wide else rig._on_batting_side(rig.CREASE_LOOK)
					rig.fov = rig.WIDE_FOV if wide else rig.CREASE_FOV
					rig._apply_broadcast_view()
					rig._update_sightline(true)
					check(not rig._keeper_blocks_batter(m.cam.position) and (not wide or keeper_bounds(m.cam)), "Clear batting sightline and wide keeper frame: left=%s spin=%s x=%s wide=%s" % [lefty, spin, offset, wide])
	m._process(0.0)
	check(wings() == 0, "No birds while opponent bowls")
	m.set_time_of_day("dusk")
	check(wings() == 0, "Changing to dusk cannot bring live-delivery birds back")
	RenderingServer.render_loop_enabled = true
	m.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
