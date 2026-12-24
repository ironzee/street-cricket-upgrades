extends SceneTree
## Drives the real batting movement and fielder chase methods, then checks
## the independent visual rig. Optional proof camera frames are inspection only.
var m: Node
var out := ""
var failures := 0
var checks := 0
const DT := 1.0 / 60.0

func _initialize():
	call_deferred("run")

func check(ok: bool, msg: String):
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", msg)

func snap(label: String, focus: Vector3, camera: Vector3, fov: float):
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	m.cam.position = focus + camera
	m.cam.look_at(focus)
	m.cam.fov = fov
	await process_frame
	RenderingServer.force_draw(true)
	assert(root.get_texture().get_image().save_png(out.path_join(label + ".png")) == OK)

func capture_game_guard(actor: Node3D):
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	m.cam.position = m.cam_base
	m.cam.look_at(m.BAT_LOOK)
	m.cam.fov = m.BAT_FOV
	# Let the normal live batting camera settle. Crop only, no reframing.
	m.cam_rig.reduce_motion = false
	m.cam_rig.follow_on = true
	for i in range(110):
		m.cam_rig.update(DT, Vector3.ZERO)
	await process_frame
	RenderingServer.force_draw(true)
	var image := root.get_texture().get_image()
	var center: Vector2 = m.cam.unproject_position(actor.global_position + Vector3.UP * 1.23)
	center = center * Vector2(image.get_size()) / root.get_visible_rect().size
	var size := Vector2i(550, 390)
	var crop := Rect2i(Vector2i(center) - size / 2, size).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	assert(image.get_region(crop).save_png(out.path_join("01b-game-batting-camera.png")) == OK)

func toe(view: Node) -> Vector3:
	return view.rig.global_transform * view.pose("RightHand") * view.flame_bat.transform * Vector3(0.0, -.655, 0.0)

func hand_error(view: Node) -> float:
	var bat: Transform3D = view.pose("RightHand") * view.flame_bat.transform
	var error := 0.0
	for i in range(2):
		var wrist: Vector3 = view.pose("LeftHand" if i == 0 else "RightHand").origin
		var cuff: Vector3 = bat * view.bat_gloves[i].transform * Vector3(view.CUFF_CENTER,0,0)
		error = maxf(error, wrist.distance_to(cuff))
	return error

func touch(position: Vector2, pressed: bool):
	var e := InputEventScreenTouch.new()
	e.index = 27
	e.position = root.get_visible_rect().size * position
	e.pressed = pressed
	if pressed: m._begin_bat_event(e)
	else: m._owned_bat_event(e)

func drag(position: Vector2):
	var e := InputEventScreenDrag.new()
	e.index = 27
	e.position = root.get_visible_rect().size * position
	m._owned_bat_event(e)

func run():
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
	m.state = m.BOWL_RUNUP
	m.auto_play = false
	var batter: Node3D = m.batter
	var view: Node3D = batter.get_meta("mixamo")
	view.set_process(false)
	m.Chars.play_controlled(batter, "bat_tap")
	var ap: AnimationPlayer = batter.get_meta("anim")
	ap.seek(.14, true)
	view.sync()
	var lift := toe(view).y
	ap.seek(.24, true)
	view.sync()
	var floor_toe := toe(view).y
	print("bat toe down=", floor_toe, " lifted=", lift, " hand=", hand_error(view))
	check(lift > floor_toe + .07 and floor_toe > -.04 and floor_toe < .30, "Bat toe taps low on its authored beat")
	check(hand_error(view) < .065, "Both hands hold the bat in the upright guard")
	var chest: Transform3D = view.pose("Spine1")
	var spine_rest: Transform3D = view.rest.Spine1
	var upright := (chest.basis * spine_rest.basis.inverse()).y
	check(upright.y > .90 and upright.y < .98, "Batter leans slightly through the hips for the tap")
	m.Chars.play_controlled(batter, "bat_idle")
	view.sync()
	for side in ["Left", "Right"]:
		var thigh: Vector3 = view.pose(side + "Leg").origin - view.pose(side + "UpLeg").origin
		var shin: Vector3 = view.pose(side + "Foot").origin - view.pose(side + "Leg").origin
		var knee := rad_to_deg(thigh.angle_to(shin))
		check(knee > 8.0 and knee < 35.0, "%s idle knee is only slightly bent: %.1f degrees" % [side, knee])
	await snap("01-batter-stance", batter.position + Vector3(-.10, 1.20, .02), Vector3(-2.25, .77, -4.85), 30.0)
	await capture_game_guard(batter)
	m.Chars.play_controlled(batter, "bat_idle")
	m.move_guard = Vector2(batter.position.x, batter.position.z)
	var start := batter.position
	view.sync(DT)
	touch(Vector2(.24, .71), true)
	check(m.move_pointer == 27, "Actual touch uses the existing move lane")
	var high_step := 0.0
	var still_facing := batter.rotation.y
	var snapped := false
	for i in range(36):
		drag(Vector2(.24 + .012 * i, .71))
		m._bat_drag_update(DT)
		view.sync(DT)
		var l: Vector3 = view.rig.global_transform * view.pose("LeftToeBase").origin
		var r: Vector3 = view.rig.global_transform * view.pose("RightToeBase").origin
		high_step = maxf(high_step, absf(l.y - r.y))
		if not snapped and i >= 13 and absf(l.y - r.y) > .075:
			snapped = true
			await snap("02-batter-sidestep", batter.position + Vector3(-.10, 1.15, .04), Vector3(-2.60, .80, -4.85), 30.0)
	print("drag moved ",batter.position.distance_to(start)," sidestep ",view.gait_side," high ",high_step)
	check(batter.position.distance_to(start) > .35 and view.gait_side > .85 and high_step > .075, "Drag moves the root with real alternating lateral steps")
	check(is_equal_approx(batter.rotation.y, still_facing) and m.locked_shot.is_empty() and hand_error(view) < .085, "Sidestep faces the bowler, leaving hit state and grip alone")
	touch(Vector2(.66, .71), false)
	for i in range(36):
		m._bat_drag_update(DT)
		view.sync(DT)
	check(view.gait_weight < .02, "Side step blends back to guard at rest")
	var fielder: Node3D = m.fielders[0]
	var field: Node3D = fielder.get_meta("mixamo")
	field.set_process(false)
	fielder.position = Vector3(9.2, 0, -8.0)
	fielder.rotation.y = 0.0
	field.sync(DT)
	field.sync(DT)
	var fielder_start := fielder.position
	var airborne := 0.0
	var shown := false
	var test_to := Vector2(11.5, 11.0)
	for i in range(45):
		var to := test_to - Vector2(fielder.position.x, fielder.position.z)
		m.go_to_ball(fielder, to, DT)
		field.sync(DT)
		var l: Vector3 = field.rig.global_transform * field.pose("LeftToeBase").origin
		var r: Vector3 = field.rig.global_transform * field.pose("RightToeBase").origin
		airborne = maxf(airborne, absf(l.y - r.y))
		if not shown and i > 16 and absf(l.y-r.y) > .19:
			shown = true
			await snap("03-fielder-running", fielder.position + Vector3(0.0, 1.22, .0), Vector3(3.55, 1.02, 4.85), 29.0)
	check(fielder.position.distance_to(fielder_start) > 2.0 and airborne > .17 and field.gait_run > .49,
		"Existing field chase drives running steps across the roof")
	m.Chars.play_controlled(fielder, "field_collect")
	field.sync(DT)
	check(field.gait_weight == 0.0, "Collection pose takes over without a locomotion offset")
	print("MOTION CHECKS ",checks-failures,"/",checks)
	m.queue_free()
	await process_frame
	quit(1 if failures else 0)
