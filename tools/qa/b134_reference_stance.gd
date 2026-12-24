extends SceneTree
## Captures the live striker skin, using the normal batting camera as well as
## close inspection views from the chest side and the bowler's end.
const DT := 1.0 / 60.0
var m: Node
var out := ""
var actor: Node3D
var view: Node3D
var failures := 0

func _initialize() -> void: call_deferred("run")

func snap(name: String, axis: Vector3, real := false) -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	var focus := actor.position + Vector3.UP * 1.15
	if not real:
		m.cam.position = focus + axis * 4.65 + Vector3.UP * .21
		m.cam.look_at(focus)
		m.cam.fov = 38.0
	else:
		m.cam.position = m.cam_base
		m.cam.look_at(m.BAT_LOOK)
		m.cam.fov = m.BAT_FOV
		m.cam_rig.follow_on = true
		m.cam_rig.reduce_motion = false
		for i in range(45): m.cam_rig.update(DT, Vector3.ZERO)
	await process_frame
	RenderingServer.force_draw(true)
	var img := root.get_texture().get_image()
	var center: Vector2 = m.cam.unproject_position(focus)
	center *= Vector2(img.get_size()) / root.get_visible_rect().size
	var box := Vector2i(625, 445) if real else Vector2i(730, 680)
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
	var sk: Skeleton3D = view.rig
	var bat := bat_pose()
	var pelvis: Basis = view.pose("Hips").basis
	var gaze: Basis = view.pose("Head").basis
	check(pelvis.x.z > .92 and absf(gaze.z.y) < .04, label + " front hip points down the pitch and gaze stays level")
	print(label, " weight=", view.stance_lift, " actor=", actor.position, " rot=", actor.rotation, " toe=", sk.global_transform * bat * Vector3(0, view.BAT_TOE, 0))
	for side in ["Left", "Right"]:
		var thigh: Vector3 = view.pose(side + "Leg").origin - view.pose(side + "UpLeg").origin
		var shin: Vector3 = view.pose(side + "Foot").origin - view.pose(side + "Leg").origin
		var hand: Transform3D = view.pose(side + "Hand")
		var glove: Transform3D = view.bat_gloves[0 if side == "Left" else 1].transform
		var knee := rad_to_deg(thigh.angle_to(shin))
		var grip_error := hand.origin.distance_to(bat * glove * Vector3(view.CUFF_CENTER,0,0))
		check(knee > 12.0 and knee < 34.0, "%s %s knee flex %.1f degrees" % [label, side, knee])
		check(grip_error < .02, "%s %s glove stays on its grip" % [label, side])
	check(absf(toe_world().y) < .045 if view.stance_lift < .01 else toe_world().y > 1.3, label + " blade toe is in the specified position")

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
	await snap("waiting-game", Vector3.ZERO, true)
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
	await snap("ready-game", Vector3.ZERO, true)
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
	ap.seek(.30, true)
	view.sync(DT)
	check(not view.starts_from_address, "Authored blade retarget owns the original impact frame")
	m.state = m.BETWEEN
	m.Chars.play_controlled(actor, "bat_idle")
	for i in range(20): view.sync(DT)
	measure("DEAD BALL WAITING")
	m.queue_free()
	await process_frame
	quit(1 if failures else 0)
