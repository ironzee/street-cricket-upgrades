extends SceneTree
## Native render proof using the game actors, actual animation frames, and
## deliberately tight inspection angles. Release/game camera is not changed.
var m: Node
var out := ""
var errors := 0
var checks := 0
var angles := true
var touchups := false
func _initialize() -> void: call_deferred("run")
func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok: errors += 1
	print("PASS " if ok else "FAIL ", detail)
func snap(label: String, focus: Vector3, offset: Vector3, fov := 34.0):
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	if angles:
		m.cam.position = focus + offset
		m.cam.look_at(focus)
		m.cam.fov = fov
	await process_frame
	RenderingServer.force_draw(true)
	assert(root.get_texture().get_image().save_png(out.path_join(label + ".png")) == OK)
func snap_guard(actor: Node3D):
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	# Intentionally use the normal in-game lens, then crop the output only.
	m.cam.position = m.cam_base
	m.cam.look_at(m.BAT_LOOK)
	m.cam.fov = m.BAT_FOV
	await process_frame
	RenderingServer.force_draw(true)
	var image := root.get_texture().get_image()
	var center: Vector2 = m.cam.unproject_position(actor.global_position + Vector3(0, .90, 0))
	center = center * Vector2(image.get_size()) / root.get_visible_rect().size
	print("Guard reference center=",center," image=",image.get_size()," viewport=", root.get_visible_rect().size)
	var size := Vector2i(400, 295)
	var box := Rect2i(Vector2i(center) - size / 2, size).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var detail := image.get_region(box)
	detail.resize(box.size.x * 2, box.size.y * 2, Image.INTERPOLATE_LANCZOS)
	assert(detail.save_png(out.path_join("03-batting-camera-guard.png")) == OK)
func grip_error(view: Node) -> float:
	var sk: Skeleton3D = view.rig
	var bat: Node3D = view.flame_bat
	var connector: Transform3D = sk.get_bone_global_pose(sk.find_bone("mixamorigRightHand")) * bat.transform
	var handle := connector * Vector3(0.0, .10, 0.0)
	return (sk.global_basis * (view.pose("LeftHand").origin - handle)).length()
func blade_error(view: Node, actor: Node3D) -> float:
	var sk: Skeleton3D = view.rig
	var xform := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorigRightHand")) * (view.flame_bat as Node3D).transform
	var physical: Vector3 = m.Chars.bat_transform(actor) * m.Chars.Teen.BLADE_CENTER
	return (xform * view.BLADE_CENTER).distance_to(physical)
func run():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--proof="): out = a.trim_prefix("--proof=")
		if a == "--game-camera": angles = false
		if a == "--touchups": touchups = true
	if not out.is_empty(): DirAccess.make_dir_recursive_absolute(out)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	m.set_process(false)
	m.flow.set_process(false)
	m.story.set_process(false)
	m.bowl.set_process(false)
	m.cam_rig.set_process(false)
	m.head_look.set_process(false)
	m.ui.goto("")
	m.flow.mode = "match"
	m.ui.set_process(false)
	m.ui_root.hide()
	RenderingServer.render_loop_enabled = false
	m.set_team_kits("sun", "monsoon")
	m.set_time_of_day("day")
	m.meta.trial_ball = false
	m.practice_test = false
	for tw in get_processed_tweens(): tw.kill()
	var pat: Node3D = m.batter.get_meta("mixamo")
	var bow: Node3D = m.bowler.get_meta("mixamo")
	var keep: Node3D = m.keeper.get_meta("mixamo")
	var field: Node3D = m.fielders[0].get_meta("mixamo")
	check(pat != null and bow != null and keep != null and field != null, "New models present on active players")
	var wm: MeshInstance3D = bow.skin_scene.find_children("*", "MeshInstance3D", true, false).front()
	var fm: MeshInstance3D = field.skin_scene.find_children("*", "MeshInstance3D", true, false).front()
	check(wm.mesh == fm.mesh and bow.rig != field.rig, "Fielder clone shares geometry but not the skeleton instance")
	m.Chars.play_controlled(m.batter, "bat_cover_drive")
	pat.sync()
	var socket: BoneAttachment3D = pat.flame_bat.get_parent()
	var grip_xf: Transform3D = pat.flame_bat.transform
	check(socket.bone_name == "mixamorigRightHand" and grip_xf.origin.is_equal_approx(pat.BAT_POS) and grip_xf.basis.get_scale().is_equal_approx(Vector3.ONE*.58) and absf(grip_xf.basis.orthonormalized().get_rotation_quaternion().dot(pat.BAT_ROT.normalized())) > .999999, "Swing keeps the supplied right-hand bat socket transform")
	var batter: Node3D = m.batter
	m.set_keeper_depth(true)
	m.Chars.play_controlled(batter,"bat_idle")
	(batter.get_meta("anim") as AnimationPlayer).seek(.22, true)
	m.Chars.play_controlled(m.keeper,"keeper_up")
	(m.keeper.get_meta("anim") as AnimationPlayer).seek(.20, true)
	pat.sync()
	keep.sync()
	check(keep.global_position.z > m.keeper.position.z + .80 and m.keeper.position.z > m.Z_STUMPS, "Keeper shell stands further back without moving the gameplay keeper")
	print("IDLE blade error=",blade_error(pat,batter)," left grip=",grip_error(pat)," old wrist ",pat.old("wrR").origin, " animation ",(batter.get_meta("anim") as AnimationPlayer).current_animation)
	var bat_toe: Vector3 = pat.rig.global_transform * pat.pose("RightHand") * (pat.flame_bat as Node3D).transform * Vector3(0, -.655, 0)
	print("Idle bat toe above roof: ", bat_toe.y)
	var waiting_bat: Transform3D = pat.pose("RightHand") * (pat.flame_bat as Node3D).transform
	var waiting_glove: Vector3 = pat.pose("LeftHand") * (Vector3.UP * .047)
	check(bat_toe.y >= -.01 and bat_toe.y < .08 and waiting_glove.distance_to(waiting_bat * (Vector3.UP * pat.TOP_GRIP)) < .027, "Waiting guard keeps the blade on the crease and both hands on the handle")
	if touchups:
		await snap("01-arms-and-keeper-kit", batter.global_position + Vector3(-.22,1.60,1.00), Vector3(-4.8,.65,-3.10), 25.)
		await snap_guard(batter)
	else:
		await snap("01-idle", batter.global_position + Vector3(-.1,1.13,-.2), Vector3(-2.6,1.05,-5.8), 32.)
	var style: Dictionary = m.Chars.Teen.bowl_style("fast")
	m.bowler.position = Vector3(0,0,-8.8)
	m.begin_bowler_arm(style)
	m.animate_bowler_arm(style,style.release)
	m.hold_ball_with(m.bowler)
	bow.sync()
	var released: Vector3 = m.bowler_release_point()
	var hand: Vector3 = bow.rig.global_transform * bow.pose("LeftHand").origin
	print("BOWLER wrist to release=", hand.distance_to(released), " wrist ",hand," release ",released)
	check(hand.distance_to(released) < .14, "Bowler wrist is aligned with the real release position")
	if not touchups: await snap("02-bowling-release", m.bowler.global_position + Vector3(.10,1.40,.1), Vector3(5.2,1.40,2.2), 37.)
	m.clear_held_ball()
	m.ball.hide()
	m.Chars.play_controlled(batter,"bat_cover_drive")
	(batter.get_meta("anim") as AnimationPlayer).seek(.30,true)
	var prior: Vector3 = m.Chars.bat_transform(batter) * m.Chars.Teen.BLADE_CENTER
	var contact_pt := prior + Vector3(.025,.014,-.13)
	m.Chars.guide_blade(batter,contact_pt,1.0,false)
	var hit: Dictionary = m.Chars.blade_contact(batter,contact_pt,.16)
	check(hit.touch, "Existing bat contact solver accepts the photographed impact")
	m.ball.global_position = contact_pt
	m.ball.show()
	pat.sync()
	print("CONTACT blade error=",blade_error(pat,batter)," left grip=",grip_error(pat)," game ball ",contact_pt)
	check(blade_error(pat,batter) < .055 and grip_error(pat) < .05, "Ball and visible blade share the physical contact zone with left hand on handle")
	if not touchups: await snap("03-bat-contact", batter.global_position + Vector3(-.24,1.18,-.3), Vector3(4.90,1.44,-4.50), 31.)
	m.ball.hide()
	m.set_keeper_depth(false)
	m.ball_pos = m.keeper.position + Vector3(.08,1.0,-.2)
	m.start_keeper_exchange()
	m.advance_keeper_exchange(.10)
	m.advance_keeper_exchange(.03)
	keep.sync()
	check(m.keeper_exchange.phase == "hold" and m.held_hb == keep.logical_ball and keep.hand_visual_ball.visible, "Real keeper take crosses into held-ball state on the original timing")
	var kw: Vector3 = keep.rig.global_transform * keep.pose("LeftHand").origin
	print("KEEPER wrist to hold=",kw.distance_to(keep.hand_visual_ball.global_position)," wrist ",kw," ball ",keep.hand_visual_ball.global_position)
	var palms: Vector3 = keep.rig.global_transform * ((keep.pose("LeftHand") * Vector3(0,.067,0) + keep.pose("RightHand") * Vector3(0,.067,0))*.5)
	check(palms.distance_to(keep.hand_visual_ball.global_position) < .12 and not m.ball.visible, "Held-ball visual rests inside the gloves")
	for side in ["Left", "Right"]:
		var knee: Vector3 = keep.rig.global_transform * keep.pose(side + "Leg").origin
		var toe: Vector3 = keep.rig.global_transform * keep.pose(side + "ToeBase").origin
		print("Keeper changed crouch: ", side, " knee=",knee.y," toe=",toe.y)
		check(knee.y > .36 and absf(toe.y) < .105, side + " knee clear of the roof and toe grounded")
	var head: Transform3D = keep.pose("Head")
	var head_rest: Transform3D = keep.rest["Head"]
	var heading := (head.basis * head_rest.basis.inverse()).z.normalized()
	check(heading.z > .91 and heading.y > -.25, "Helmet stays facing forward, eyes up")
	check(keep.kit_material.get_shader_parameter("shirt") == m.KITS["monsoon"]["shirt"] and keep.kit_material.get_shader_parameter("pants") == m.KITS["monsoon"]["pants"], "Keeper uses his fielding team's shirt and trousers colors")
	var keeper_label := "02-keeper-crouch" if touchups else "04-keeper-catch"
	await snap(keeper_label, m.keeper.global_position + Vector3(.05,1.22,.15), Vector3(-2.8,1.02,-4.40), 31.)
	print("MODEL CHECKS ",checks-errors,"/",checks)
	m.queue_free()
	await process_frame
	quit(1 if errors else 0)
