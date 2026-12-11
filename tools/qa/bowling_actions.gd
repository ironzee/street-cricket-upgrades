extends SceneTree
var m: Node
var proof := "user://bowling-proof/"
var visual := false
var pass_count := 0
var total := 0
func _initialize(): call_deferred("run")
func ck(ok: bool, what: String):
	total += 1
	if ok: pass_count += 1
	print("PASS " if ok else "FAIL ", what)
func frame(name: String, focus: Vector3, offset: Vector3):
	if not visual: return
	m.cam.position = focus + offset
	m.cam.look_at(focus)
	m.cam.fov = 47.0
	m.ui.banner.hide()
	await process_frame
	m.cam.look_at(focus)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(proof + name + ".png")
func run():
	visual = DisplayServer.get_name() != "headless"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--field-proof="):
			proof = arg.trim_prefix("--field-proof=").trim_suffix("/") + "/"
	if visual: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(proof))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.bowl.set_process(false)
	for tw in get_processed_tweens(): tw.kill()
	m.cam_rig.set_process(false)
	m.head_look.set_process(false)
	m.flow.mode = "match"
	m.fast = false
	m.auto_play = false
	m.state = m.FLIGHT
	var ap: AnimationPlayer = m.bowler.get_meta("anim")
	var sk: Skeleton3D = m.bowler.get_meta("model").get_node("Skeleton3D")
	var heights := {}
	var wrists := {}
	var style_list := {}
	for key in m.ph.TYPES:
		var style: Dictionary = m.Chars.Teen.bowl_style(key)
		style_list[key] = style
		m.bowler.rotation = Vector3.ZERO
		m.bowler.position = Vector3(0,0,-8.80)
		m.begin_bowler_arm(style)
		m.animate_bowler_arm(style,style.release)
		m.hold_ball_with(m.bowler)
		var release: Vector3 = m.bowler_release_point()
		heights[key] = release.y
		wrists[key] = sk.get_bone_pose_rotation(sk.find_bone("wrR"))
		print("POSE ",key," ", release, " wrist ", wrists[key])
		var target: Vector3 = m.Chars.Teen.release_target(key) + Vector3(0,0,-8.80)
		ck(ap.has_animation(style.run) and ap.current_animation == style.bowl and release.distance_to(target) < .24, "Real hand release fits " + key)
		if key in ["fast","yorker","offspin","googly","carrom"]:
			await frame(key,m.bowler.position+Vector3(.23,1.42,0.05),Vector3(3.30,1.0,3.05))
	ck(heights.yorker < heights.fast - .55 and heights.bouncer > heights.fast + .04 and style_list.yorker.release < style_list.fast.release and style_list.bouncer.release > style_list.fast.release,"Yorker releases low and early, bouncer high and late")
	ck(absf(wrists.legspin.dot(wrists.googly)) < .79 and absf(wrists.carrom.dot(wrists.doosra)) < .85,"Wrong'un and flick varieties reverse the wrist")
	var walk: Dictionary = m.Chars.Teen.bowl_style("offspin",83.0,0)
	var run0: Dictionary = m.Chars.Teen.bowl_style("fast",145.0,0)
	m.Chars.play_controlled(m.bowler, walk.run)
	m.animate_bowler_approach(walk,walk.dur * .85)
	var walk_pos: Vector3 = m.bowler.position
	var spin_leg := sk.get_bone_pose_rotation(sk.find_bone("hipR"))
	await frame("walk",walk_pos+Vector3(0,1.1,0.2),Vector3(3.6,1.4,4.1))
	m.Chars.play_controlled(m.bowler, run0.run)
	m.animate_bowler_approach(run0,run0.dur * .89)
	var run_pos: Vector3 = m.bowler.position
	var run_leg := sk.get_bone_pose_rotation(sk.find_bone("hipR"))
	await frame("bound",run_pos+Vector3(0,1.1,0.2),Vector3(3.6,1.4,4.1))
	ck(float(walk.z0)>float(run0.z0)+3.5 and walk_pos.y < run_pos.y and absf(spin_leg.dot(run_leg)) < .995,"Upright spin strides differ from extended fast bound")
	var slide: Dictionary = m.Chars.Teen.bowl_style("fast",133.0,1)
	var quick: Dictionary = m.Chars.Teen.bowl_style("fast",150.0,2)
	m.animate_bowler_approach(slide,slide.dur*.89)
	var slide_pos: Vector3 = m.bowler.position
	m.animate_bowler_approach(quick,quick.dur*.89)
	ck(run_pos.x>0 and slide_pos.x<0 and absf(m.bowler.position.x)<run_pos.x and float(slide.dur)>float(quick.dur),"Jump-out, slide and quick stride paths, paced by delivery speed")
	var f: Node3D = m.fielders[0]
	m.clear_held_ball()
	m.pickup.clear()
	m.keeper_exchange = {"phase":"hold"}
	m.schedule_bowler_walkback(false)
	ck(not m.queued_walkback.is_empty() and not (m.bowler_walk_tw and m.bowler_walk_tw.is_valid()),"Walk-back queues while return owns the bowler")
	m.keeper_exchange.clear()
	m.end_ball(0,false,"settled return")
	ck(m.queued_walkback.is_empty() and m.bowler_walk_tw.is_valid(),"Dead-ball signal gives walk-back sole ownership")
	m.ball_pos = f.position + Vector3(.33,0.17,.43)
	m.ball_vel = Vector3(7,0,0)
	m.rain_on = false
	m.begin_pickup(f)
	var dry: float = m.pickup.duration
	m.rain_on = true
	if m.wet_shine:
		m.wet_shine.visible = true
	m.begin_pickup(f)
	ck(float(m.pickup.duration) > dry and m.pickup_profile(7,true).chance > m.pickup_profile(7,false).chance,"Wet outfield raises fumble chance and slows the same pickup")
	m.pickup.fumble = true
	m.advance_pickup(.39)
	m.advance_pickup(.17)
	ck(m.pickup.phase == "fumble", "Wet fumble stays in recovery long enough to see the bobble")
	await frame("wet-fumble",f.position + Vector3(.23,.87,.2),Vector3(-2.9,1.3,3.1))
	m.state = m.HITBALL
	m.ball_live = true
	m.Chars.play_controlled(f,"keeper_ready")
	m.show_flying_ball(f.position+Vector3(3.0,3.5,-1.2))
	for i in range(24): m.head_look._process(.016)
	var gaze: Vector2 = m.head_look.watchers[0].axis
	m.ball.visible = false
	for i in range(45): m.head_look._process(.016)
	ck(absf(gaze.x) > .4 and gaze.y > .2 and (m.head_look.watchers[0].axis as Vector2).length() < .01, "Fielders look up and across during flight, then return to the authored head pose")
	m.bowl.sel_type = "yorker"
	var yorker_mark: float = m.bowl.mark_off()
	m.bowl.sel_type = "fast"
	ck(yorker_mark == m.bowl.mark_off(), "Yorker does not give away a different ground marker")
	print("BOWLING ACTIONS %d/%d" % [pass_count,total])
	quit(0 if pass_count == total else 1)
