extends SceneTree
var m: Node
var actor: Node3D
var view: Node3D
var out := ""
var proof_pair := false
var proof_field_of_view := 40.0
var proof_crop := Vector2i(790,755)
var failures := 0
func _initialize(): call_deferred("run")
func check(ok: bool, msg: String) -> void:
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures += 1
func snap(label: String) -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless": return
	if proof_pair and label not in ["01-waiting", "04-contact"]: return
	# Inspection camera only: skip foreground actors and transient particles
	# so fingers, blade and the ball at the recorded impact can be seen.
	var hidden: Array[Node3D] = []
	for other in [m.nonstriker,m.keeper,m.aim_ring,m.bowler,m.umpire,m.sq_umpire]+m.fielders:
		if other and other.visible:
			other.hide()
			hidden.append(other)
	for pool in [m.trail_pool,m.dust_pool,m.confetti_pool]:
		if pool:
			for fx: Node3D in pool.active:
				if fx.visible:
					fx.hide()
					hidden.append(fx)
	var focus := actor.global_position+Vector3.UP*1.43
	for entry in [["front",Vector3(5.65,.42,-.77)],["side",Vector3(.40,.52,-5.57)]]:
		m.cam.position=focus+entry[1]
		m.cam.look_at(focus)
		m.cam.fov=proof_field_of_view
		await process_frame
		RenderingServer.force_draw(true)
		var img := root.get_texture().get_image()
		var center: Vector2 = m.cam.unproject_position(focus)*Vector2(img.get_size())/root.get_visible_rect().size
		var box:=proof_crop
		assert(img.get_region(Rect2i(Vector2i(center)-box/2,box).intersection(Rect2i(Vector2i.ZERO,img.get_size()))).save_png(out.path_join(label+"-"+entry[0]+".png"))==OK)
	for node in hidden: node.show()
func capsule(a: Vector3,b: Vector3,c: Vector3,d: Vector3,r: float) -> float:
	var pp := Geometry3D.get_closest_points_between_segments(a,b,c,d)
	return pp[0].distance_to(pp[1])-r
func clearance(verbose := false) -> Vector2:
	var pose: Transform3D = view.handle_pose()
	var heel := pose * Vector3(0,.18,-.037)
	var tip: Vector3 = pose * view.CLUB_TOE
	var handle := pose * Vector3(0,-.060,0)
	var splice := pose * Vector3(0,.112,-.023)
	var worst := Vector2(1,1)
	var limits := [["Hips","Spine1",.094],["Spine1","Spine1",.096],["Head","Head",.083],["LeftUpLeg","LeftLeg",.057],["RightUpLeg","RightLeg",.057],["LeftLeg","LeftFoot",.052],["RightLeg","RightFoot",.052],["LeftArm","LeftForeArm",.032],["RightArm","RightForeArm",.032],["LeftForeArm","LeftHand",.025],["RightForeArm","RightHand",.025]]
	for chain in limits:
		var a: Vector3 = view.bone(chain[0]).origin
		var b: Vector3 = view.bone(chain[1]).origin
		var r: float = chain[2]
		worst.x = minf(worst.x,capsule(heel,tip,a,b,r+.028))
		if chain[1].ends_with("Hand"): b = a.lerp(b,.66)
		var space := capsule(handle,splice,a,b,r+.010)
		if verbose and space < 0.0: print("  handle near ",chain[0]," ",chain[1]," margin ",space)
		worst.y = minf(worst.y,space)
	return worst
func report(label: String):
	print(label," blade ",view.blade().origin," toe ",view.rig.global_transform*view.handle_pose()*view.CLUB_TOE," left error ",view.left_error," clearance ",clearance()," arm angles ",view.arm_quality)
func run():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--proof="): out=a.trim_prefix("--proof=")
		if a=="--proof-pair": proof_pair=true
	if not out.is_empty(): DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	for node in [m,m.flow,m.story,m.cam_rig,m.head_look,m.bowl,m.ui]: node.set_process(false)
	for tw in get_processed_tweens(): tw.kill()
	m.set_time_of_day("day")
	m.ui_root.hide()
	m.auto_play=false
	m.flow.mode="match"
	actor=m.batter
	actor.position=m.striker_home()
	actor.rotation.y=PI
	m.set_lefty(false)
	view=actor.get_meta("integrated_batter")
	view.set_process(false)
	m.state=m.BETWEEN
	view.address(0)
	var toe: Vector3 = view.rig.global_transform * view.handle_pose() * view.CLUB_TOE
	check(absf(toe.y-actor.position.y)<.018,"Waiting bat toe rests at ground level")
	check(minf(clearance().x,clearance().y)>0.0,"Waiting blade and handle clear the body envelope")
	report("STANCE")
	await snap("01-waiting")
	m.state=m.BOWL_ARM
	view.address(0)
	report("READY")
	await snap("02-ready")
	check(view.left_error < .004, "Left hand reaches its handle anchor at address")
	check((view.bone("Hips").basis.x as Vector3).z > .96, "Stance is side-on to the bowler")
	for side in ["Left","Right"]:
		var foot: Transform3D = view.bone(side+"Foot")
		var neutral: Transform3D = view.rest[side+"Foot"]
		check(absf(foot.origin.y-neutral.origin.y)<.004, side+" foot stays at its planted height")
	check(view.scene.find_children("*","MeshInstance3D",true,false).size()==2 and view.scene.find_child("FlameBat",true,false)==null, "The imported bat is the only visible bat")
	m.meta.trial_ball=false
	m.meta.hints_seen=true
	m.flow.force_defaults(true)
	m.flow.user_bats_first=true
	m.rng.seed=139822
	m.flow.launch_match()
	# The CPU feed now targets arrival at the crease, rather than pitch mark.
	# Keep this a real match ball; line up with its predicted crossing first.
	m.rng.seed=139822
	m.ball_kind=0
	m.balls=0
	m.next_ball()
	actor=m.batter
	view=actor.get_meta("integrated_batter")
	view.set_process(false)
	m.animate_bowler_arm(m.bstyle,float(m.bstyle.release))
	m.deliver()
	var feed: Dictionary = m.ph.inbound_sample(m.dd,m.ball_pos,m.delivery_launch,m.ball_kind,m.surface_at,m.Z_CONTACT)
	actor.position = Vector3(feed.point.x+.12,actor.position.y,6.775)
	view.address(0)
	check(m.state==m.FLIGHT and m.locked_shot.is_empty(), "A real delivery starts with no bat swing")
	var saved_actor: Vector3 = actor.position
	var overlay := root.get_visible_rect().size
	var down := InputEventScreenTouch.new()
	down.index=22
	down.position=overlay*Vector2(.74,.75)
	down.pressed=true
	var drag:=InputEventScreenDrag.new()
	drag.index=22
	drag.position=down.position+Vector2(sin(.75),-cos(.75))*46.0
	# Walk the seeded physical ball into the existing timing window. The
	# swipe below is the same one the live touch handler accepts.
	var did_swing := false
	var did_back := false
	var tick_count := 0
	while m.state==m.FLIGHT and tick_count<280:
		tick_count+=1
		if not did_swing and m.ball_pos.z>=m.Z_CONTACT-maxf(1.,m.ball_vel.z)*.080:
			m._begin_bat_event(down)
			m._owned_bat_event(drag)
			var up := InputEventScreenTouch.new()
			up.index=22
			up.position=drag.position
			up.pressed=false
			m._owned_bat_event(up)
			did_swing=true
			check(m.shot_accepted and not m.locked_shot.is_empty(),"Real touch drag triggers the imported swing")
		m.advance_live_clock(m.LIVE_TICK)
		view.update_visible_pose(m.LIVE_TICK)
		if did_swing and not did_back and view.last_time>=.131:
			did_back=true
			m.ball.position=m.ball_pos
			report("BACKSWING")
			await snap("03-backswing")
	check(did_back and actor.position.is_equal_approx(saved_actor),"Backswing plays without moving the game actor")
	check(m.contacted and m.state==m.HITBALL,"Moving blade actually strikes the seeded live ball")
	print("seeded contact ",m.ball_pos," t=",view.last_time," ",m.shot_name)
	if m.contacted:
		m.ball.global_position=m.ball_pos
		m.set_cb_ball(false)
		m.ball_look()
		m.ball.show()
		var exact: Dictionary = view.blade_hit(view.blade(),m.ball_pos,m.ph.BALL_RADIUS)
		check(exact.touch and view.left_error < .008,"Contact uses the exact visible blade and both grips")
		report("CONTACT")
		await snap("04-contact")
		while view.last_time<.52 and m.state==m.HITBALL:
			m.advance_swing(m.LIVE_TICK)
			view.update_visible_pose(m.LIVE_TICK)
		m.ball.hide()
		report("FOLLOW THROUGH")
		await snap("05-follow-through")
	for x in [-.45,0.0,.45]:
		for y in [.36,.72,1.05,1.45,1.85]:
			var pt := Vector3(x,y,6.2)
			var matrix: Transform3D = view.sample(.30,pt)
			var sample: Dictionary = view.blade_hit(matrix,pt,.16)
			print("GUIDE ",pt," ",sample.touch," d=",sample.distance," blade ",matrix.origin," L ",view.left_error)
	check(view.handle_pose().is_equal_approx(view.bone("RightHand")*view.handle_from_wrist), "The rigid grip transform is right-hand local")
	var min_clear := Vector2(1,1)
	var collision_count := 0
	var max_error := 0.0
	for i in range(169):
		var t := i/240.0
		view.sample(t,Vector3(.30,1.04,6.20))
		var cc := clearance()
		if minf(cc.x,cc.y) < 0.0:
			collision_count+=1
			clearance(true)
			print("CLIP ",t," ",cc," internal ",view.grip_clearance," cross ",view.grip_crossing)
		min_clear=min_clear.min(cc)
		max_error=maxf(max_error,view.left_error)
	check(collision_count==0 and max_error < .009,"240 Hz guided swing allows no sampled capsule intersections and both hands reach the grip")
	print("SWEEP ",min_clear," collisions ",collision_count," grip ",max_error)
	m.queue_free()
	await process_frame
	quit(failures)
