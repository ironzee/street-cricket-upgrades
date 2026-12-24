extends SceneTree
## Close inspection views from the chest side and the bowler's end.
const DT := 1.0 / 60.0
var m: Node
var out := ""
var actor: Node3D
var view: Node3D
var failures := 0

func _initialize() -> void: call_deferred("run")

func snap(name: String, axis: Vector3) -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	var grip: Vector3 = view.rig.global_transform * (bat_pose() * Vector3(0.0, .102, 0.0))
	var focus := grip.lerp(actor.position + Vector3.UP * 1.19, .32)
	m.cam.position = focus + axis * 3.3 + Vector3.UP * .20
	m.cam.look_at(focus)
	m.cam.fov = 38.0
	await process_frame
	RenderingServer.force_draw(true)
	var img := root.get_texture().get_image()
	var center: Vector2 = m.cam.unproject_position(focus)
	center *= Vector2(img.get_size()) / root.get_visible_rect().size
	var box := Vector2i(730, 560)
	box = Vector2i(Vector2(box) * (float(img.get_height()) / 720.0))
	var crop := Rect2i(Vector2i(center) - box / 2, box).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	assert(img.get_region(crop).save_png(out.path_join(name + ".png")) == OK)

func check(pass_check: bool, message: String) -> void:
	print("PASS " if pass_check else "FAIL ", message)
	if not pass_check: failures += 1

func bat_pose() -> Transform3D:
	return view.pose("RightHand") * (view.flame_bat as Node3D).transform

func toe_world() -> Vector3:
	return view.rig.global_transform * bat_pose() * Vector3(0, view.BAT_TOE, 0)

func measure(label: String) -> void:
	check(measure_arms(label) < .002 and view.grip_clearance >= -.0005 and view.grip_crossing >= -.0005, label + " separate wrists and zero capsule intersections")
	var bat := bat_pose()
	var pelvis: Basis = view.pose("Hips").basis
	var gaze: Basis = view.pose("Head").basis
	check(pelvis.x.z > .92 and absf(gaze.z.y) < .04, label + " front hip points down the pitch and gaze stays level")
	for side in ["Left", "Right"]:
		var thigh: Vector3 = view.pose(side + "Leg").origin - view.pose(side + "UpLeg").origin
		var shin: Vector3 = view.pose(side + "Foot").origin - view.pose(side + "Leg").origin
		var hand: Transform3D = view.pose(side + "Hand")
		var knee := rad_to_deg(thigh.angle_to(shin))
		var glove: Transform3D = (view.bat_gloves[0 if side == "Left" else 1] as Node3D).transform
		var grip_error := hand.origin.distance_to(bat * glove * Vector3(view.CUFF_CENTER,0,0))
		check(knee > 12.0 and knee < 34.0, "%s %s knee flex %.1f degrees" % [label, side, knee])
		check(grip_error < .012, "%s %s glove stays on its grip" % [label, side])
	check(absf(toe_world().y) < .045 if view.stance_lift < .01 else toe_world().y > 1.3, label + " blade toe is in the specified position")

func measure_arms(label: String) -> float:
	var bat := bat_pose()
	var e := 0.0
	for i in range(2):
		var side := "Left" if i == 0 else "Right"
		var hand: Transform3D = view.pose(side + "Hand")
		var wrist: Vector3 = bat * view.bat_gloves[i].transform * Vector3(view.CUFF_CENTER, 0, 0)
		e = maxf(e, hand.origin.distance_to(wrist))
	if not label.is_empty(): print(label, " max wrist error ", e, " clearance ", view.grip_clearance, " crossover ", view.grip_crossing, " offset ", view.grip_adjustment)
	return e

func sweep_clips(ap: AnimationPlayer) -> void:
	m.set_lefty(false)
	for clip in ap.get_animation_list():
		if not clip.begins_with("bat_") or view.is_address(clip): continue
		m.state = m.BOWL_ARM
		m.Chars.play_controlled(actor, "bat_trigger")
		view.sync()
		m.state = m.FLIGHT
		m.Chars.play_controlled(actor, clip)
		var worst := 0.0
		var t := 0.0
		var clearance := 0.0
		var cross := 0.0
		var offset := 0.0
		while t < ap.get_animation(clip).length:
			ap.seek(t, true)
			view.sync(DT)
			var e := measure_arms("")
			clearance = minf(clearance, view.grip_clearance)
			cross = minf(cross, view.grip_crossing)
			offset = maxf(offset, view.grip_adjustment)
			if e > worst:
				worst = e
			t += 1.0 / 120.0
		check(worst < .002 and clearance >= -.0005 and cross >= -.0005, "%s 120Hz cuff/clearance/crossover: %.4f / %.4f / %.4f; max visual adjustment %.3f" % [clip,worst,clearance,cross,offset])

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): out = arg.trim_prefix("--proof=")
	if not out.is_empty(): DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	for node in [m, m.flow, m.story, m.cam_rig, m.head_look, m.bowl, m.ui]: node.set_process(false)
	for tw in get_processed_tweens(): tw.kill()
	m.flow.mode = "match"
	m.ui.goto("")
	m.ui_root.hide()
	m.set_team_kits("sun", "monsoon")
	m.set_time_of_day("day")
	m.auto_play = false
	actor = m.batter
	actor.position = m.striker_home()
	actor.rotation.y = PI
	m.set_lefty(false)
	view = actor.get_meta("mixamo")
	view.set_process(false)
	var chest_side := Vector3(1.0, 0.0, -.13).normalized()
	var bowler_side := Vector3(.45, 0.0, -1.0).normalized()
	m.state = m.BOWL_RUNUP
	m.bstyle = {"dur": 1.8}
	m.runup_t = .45 * 1.8
	m.Chars.play_controlled(actor, "bat_tap")
	(actor.get_meta("anim") as AnimationPlayer).seek(.45, true)
	view.sync()
	measure("WAITING")
	await snap("waiting-front", chest_side)
	await snap("waiting-side", bowler_side)

	var ap: AnimationPlayer = actor.get_meta("anim")
	ap.seek(.78, true)
	view.sync(DT)
	check(view.stance_lift > 0.0 and view.stance_lift < .35, "Run-up lifts the bat gradually, not in one frame")
	m.state = m.BOWL_ARM
	m.Chars.play_controlled(actor, "bat_trigger")
	for i in range(20): view.sync(DT)
	measure("READY")
	await snap("ready-front", chest_side)
	await snap("ready-side", bowler_side)

	var righty_toe := toe_world()
	m.set_lefty(true)
	view.sync()
	measure("LEFTY READY")
	check(toe_world().distance_to(righty_toe * Vector3(-1, 1, 1)) < .008, "Left-handed stance mirrors the right-handed backlift")
	await snap("ready-lefty-front", -chest_side)
	var ready_bat := bat_pose()
	m.state = m.FLIGHT
	m.Chars.play_controlled(actor, "bat_cover_drive")
	ap.seek(0.0, true)
	view.sync(DT)
	check(bat_pose().origin.distance_to(ready_bat.origin) < .02, "Swing starts at the ready bat transform")
	m.set_lefty(false)
	ap.seek(.30, true)
	var prior: Vector3 = m.Chars.bat_transform(actor) * m.Chars.Teen.BLADE_CENTER
	var pt := prior + Vector3(.025,.014,-.13)
	m.Chars.guide_blade(actor, pt, 1.0, false)
	var hit: Dictionary = m.Chars.blade_contact(actor, pt, .16)
	m.ball.global_position = pt
	m.ball.show()
	view.sync(DT)
	check(hit.touch and measure_arms("CONTACT") < .002, "Original contact solver and both visual cuffs agree at impact")
	var hit_center: Vector3 = m.Chars.bat_transform(actor) * m.Chars.Teen.BLADE_CENTER
	var blade_world: Vector3 = view.rig.global_transform * bat_pose() * view.BLADE_CENTER
	check(blade_world.distance_to(hit_center) < .055, "Visible blade remains aligned with the original impact zone")
	check(not view.starts_from_address, "Authored blade retarget owns the original impact frame")
	var torso: Transform3D = view.pose("Spine1")
	var torso_rest: Transform3D = view.rest["Spine1"]
	var front: Vector3 = (view.rig.global_basis * torso.basis * torso_rest.basis.inverse() * Vector3.BACK).normalized()
	front.y = 0
	front = front.normalized()
	var side := Vector3.UP.cross(front).normalized()
	await snap("contact-front", front)
	await snap("contact-side", (side + front * .51).normalized())
	m.ball.hide()
	m.state = m.BETWEEN
	m.Chars.play_controlled(actor, "bat_idle")
	for i in range(20): view.sync(DT)
	measure("DEAD BALL WAITING")
	sweep_clips(ap)
	m.queue_free()
	await process_frame
	quit(1 if failures else 0)
