extends SceneTree
var m: Node
var fails := 0
var checks := 0
var visual := false
var output := "user://field-probe/"
func _initialize(): call_deferred("go")
func ck(ok: bool, label: String):
	print("PASS " if ok else "FAIL ", label)
	checks += 1
	if not ok: fails += 1
func frame(name: String, target: Vector3, offset: Vector3):
	if not visual: return
	m.cam.position = target + offset
	m.cam.look_at(target)
	m.cam.fov = 48.0
	m.ui.banner.hide()
	await process_frame
	m.cam.look_at(target)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output + name + ".png")
func reset():
	m.clear_held_ball()
	m.kill_run_tweens()
	if m.bowler_walk_tw and m.bowler_walk_tw.is_valid(): m.bowler_walk_tw.kill()
	if m.deject_tw and m.deject_tw.is_valid(): m.deject_tw.kill()
	m.restore_stumps()
	m.hud_timing.modulate.a = 0.0
	for tw in get_processed_tweens(): tw.kill()
	for n in [m.batter,m.nonstriker,m.keeper,m.bowler]:
		n.rotation = Vector3.ZERO
		m.Chars.play(n,"idle")
	m.batter.position = Vector3(.68,0,7)
	m.nonstriker.position = Vector3(-.85,0,-8)
	m.bowler.position = Vector3(-1.5,0,-7.40)
	m.bowler.scale.x = abs(m.bowler.scale.x)
	m.keeper.scale.x = abs(m.keeper.scale.x)
	m.keeper.position = Vector3(0,0,9.1)
	m.runs_started = false
	m.live_run_count = 0
	m.run_elapsed = 0.0
	m.wickets = 0
	m.runs = 0
	m.balls = 0
	m.waiting_for_guard = false
	m.walk_pending = false
	m.state = m.HITBALL
	m.ball_live = true
	m.contacted = true
	m.bounced = true
	m.cur_noball = false
	m.cur_wide = false
	m.free_hit = false
	m.freeze_t = 0.0
	m.force_extra = ""
	m.pickup.clear()
	m.keeper_exchange.clear()
	m.body_blocks.clear()
	m.catch_rolls.clear()
	m.catch_plan.clear()
	m.last_return.clear()
	m.rope_used = false
	for i in range(m.fielders.size()):
		m.fielders[i].position = Vector3(-12+i*6,0,-2.5)
		m.fielders[i].visible = true
		m.Chars.play(m.fielders[i], "idle")
func run_logic(steps: int):
	for i in range(steps):
		if m.state == m.FLIGHT and not m.keeper_exchange.is_empty():
			m.advance_keeper_exchange(.01)
		elif m.state == m.HITBALL and not m.pickup.is_empty():
			if m.runs_started: m.advance_live_runs(.01)
			m.advance_pickup(.01)
		else:
			break
func until_phase(target: String, limit := 320) -> bool:
	for i in range(limit):
		if m.pickup.get("phase", "") == target: return true
		if m.pickup.is_empty() or m.state != m.HITBALL: return false
		run_logic(1)
	return m.pickup.get("phase", "") == target
func init_throw(f: Node3D, z: float, direct: bool, offset := 0.0):
	m.pickup = {"f":f,"style":"field_collect","phase":"throw","elapsed":0.0,"runs":m.live_run_count,"end":z,"relay_done":false,"recovery":0,"fumble":false,"start":f.position}
	m.hold_ball_with(f)
	m.prepare_return_throw(f,z)
	m.force_extra = "runout" if direct else ""
	m.launch_field_throw(f)
	if not direct:
		m.pickup.direct = false
		m.pickup.throw_error = offset
		m.pickup.goal = Vector3(offset,1.02,z + signf(z)*.84)
func go():
	visual = DisplayServer.get_name() != "headless"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--field-proof="):
			output = arg.trim_prefix("--field-proof=").trim_suffix("/") + "/"
	if visual:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	for tw in get_processed_tweens(): tw.kill()
	m.cam_rig.set_process(false)
	m.fast = true
	m.flow.mode = "match"
	m.auto_play = false
	m.cam_rig.reduce_motion = false
	m.force_extra = ""
	var f: Node3D = m.fielders[0]
	reset()
	ck(m.choose_return_end(Vector3(2,0,-7.5)) == m.Z_BOWL_STUMPS and m.choose_return_end(Vector3(-3,0,7)) == m.Z_STUMPS, "Shortest safe return branches to both receivers")
	m.start_early_runs(2)
	m.advance_live_runs(1.43)
	ck(m.crease_margin(m.Z_STUMPS) > 0.0 and m.crease_margin(m.Z_BOWL_STUMPS) < 0.0 and m.choose_return_end(Vector3(4,0,0)) == m.Z_BOWL_STUMPS, "Both crease margins and throw length drive the choice")
	m.bowler_back_for_return(1.0)
	ck(m.bowler.position.distance_to(m.BOWL_RETURN_SPOT) < 0.25, "Bowler moves off his follow-through line to the wicket")
	reset()
	for z in [m.Z_STUMPS,m.Z_BOWL_STUMPS]:
		for behind in [false,true]:
			reset()
			f.position = Vector3(2.8,0,z - signf(z)*6.25)
			m.start_early_runs(1)
			if behind: m.advance_live_runs(1.10 if z < 0 else .98)
			if z < 0: m.bowler_back_for_return(1.0)
			init_throw(f,z,false)
			var phase: bool = until_phase("break")
			ck(phase, ("Keeper" if z > 0 else "Bowler") + " takes the throw into a break pose")
			if phase:
				for i in range(13): run_logic(1)
				if not behind: await frame("keeper-break" if z > 0 else "bowler-break", Vector3(0,0.90,z - signf(z)*.26),Vector3(3.2,1.15,-2.2*signf(z)))
				run_logic(50)
				print("DETAIL break ", z," safe ",behind," ",m.last_return)
				ck(m.last_return.has("margin") and m.last_return.out == (not behind), "Held ball touches wicket; result uses exact receiving frame")
	reset()
	f.position = Vector3(1.55,0,5.9)
	m.start_early_runs(2)
	m.advance_live_runs(1.62)
	init_throw(f,m.Z_STUMPS,true)
	ck(m.pickup.direct and m.return_hits_stumps(Vector3(-.3,.53,7.72),Vector3(.02,.63,8.21),m.Z_STUMPS) and not m.return_hits_stumps(Vector3(.88,.8,7.6),Vector3(.84,.6,8.3),m.Z_STUMPS),"Flat return geometry distinguishes a direct hit from a wide throw")
	ck(until_phase("decision") and m.last_return.direct and m.last_return.out, "Direct hit breaks the striker-end wicket before the runner grounds")
	if visual:
		for tw in get_processed_tweens(): tw.custom_step(0.19)
	await frame("direct-hit",Vector3(0,.86,8.0),Vector3(-4.2,1.10,-2.0))
	run_logic(55)
	ck(m.wickets == 1 and m.runs == 1, "Run-out counts the completed leg and drops the unfinished one")
	ck(m.cam_rig.cine_t == 0.0,"Broadcast batting does not cut away for a direct-hit close call")
	reset()
	m.cam_rig.cine_t = 0.0
	m.cam_rig.reduce_motion = true
	m.cam_rig.close_call(Vector3(0,0,8),Vector3.FORWARD)
	ck(m.cam_rig.cine_t == 0.0 and Engine.time_scale == 1.0,"Reduce motion skips the close-call camera and slow-mo")
	m.cam_rig.reduce_motion = false
	for z in [m.Z_STUMPS,m.Z_BOWL_STUMPS]:
		reset()
		f.position = Vector3(2,0,z-signf(z)*9)
		m.fielders[1].position = Vector3(0,0,z+signf(z)*2.6)
		init_throw(f,z,false,1.15)
		ck(m.pickup.backup == m.fielders[1],"A nearby teammate covers the line beyond wicket " + str(z))
		ck(until_phase("overthrow"), "A missed throw remains live at " + str(z))
		if m.pickup.get("phase") == "overthrow":
			m.fielders[1].position = m.ball_pos * Vector3(1,0,1) + Vector3(.05,0,0)
			ck(until_phase("gather",60) and m.pickup.backed and not m.pickup.get("extra_run",false), "Nearby backup gathers before an extra run")
	reset()
	f.position = Vector3(-5.0,0,5.1)
	init_throw(f,m.Z_STUMPS,false,1.67)
	for i in range(1,m.fielders.size()): m.fielders[i].visible = false
	m.pickup.backup = null
	ck(until_phase("overthrow"),"An unbacked miss turns into a second chase")
	run_logic(55)
	ck(m.pickup.get("extra_run",false) and not m.runs_started,"Unbacked overthrow offers an extra leg without sending the runner")
	m._on_run_pressed()
	ck(m.runs_started and m.live_run_count == 1,"Player calls the offered overthrow run")
	m.fielders[1].visible = true
	m.advance_live_runs(.63)
	m.fielders[1].position = m.ball_pos * Vector3(1,0,1)
	ck(until_phase("gather",80),"A second fielder gathers the rolling overthrow")
	run_logic(470)
	ck(m.last_return.overthrow and m.runs == 1,"Completed overthrow run is recorded once")
	reset()
	f.position = Vector3(18.5,0,-14)
	m.fielders[1].position = Vector3(8.25,0,-10.2)
	m.pickup = {"f":f,"style":"field_collect","phase":"rise","elapsed":0.19,"runs":0,"fumble":false,"start":f.position}
	m.hold_ball_with(f)
	m.plan_field_return(f)
	ck(m.pickup.relay == m.fielders[1],"Deep pickup selects the available halfway relay")
	ck(until_phase("relay_hold"),"The relay catches the first leg")
	run_logic(21)
	await frame("relay", m.fielders[1].position+Vector3(0,.85,0),Vector3(-3.1,1.55,2.64))
	run_logic(530)
	ck(m.last_return.relay,"The relay actually releases a second throw to the wicket")
	reset()
	f.position=Vector3(17.8,0,-1.88)
	m.ball_pos=Vector3(19.42,.52,-1.76)
	m.ball_vel=Vector3(7.5,-.28,.15)
	m.bounced=false
	f.position.x=18.37
	ck(m.try_rope_save(Vector3(19.34,.53,-1.76)),"Low aerial ball triggers a boundary slide from inside")
	run_logic(18)
	await frame("rope-slide",f.position+Vector3(0,.60,.1),Vector3(-3.3,1.39,2.08))
	run_logic(20)
	ck(m.rope_used and m.ball_live and m.bounced and m.ball_vel.x<0 and m.ball_pos.x<20,"Slide flick sends the possible six inside and keeps the ball live")
	reset()
	f.position=Vector3(-5,0,-4.6)
	m.bounced=false
	m.ball_pos=Vector3(-1,2.1,-1.0)
	m.ball_vel=Vector3(-3.0,8.5,-2.2)
	var plan: Dictionary=m.plan_high_catch(m.ball_path(3.3,.06))
	print("DETAIL plan ",plan)
	ck(not plan.is_empty() and plan.time>0.75,"High ball is assigned well before it descends into reach")
	for near in [false,true]:
		reset()
		m.bounced=false
		m.force_extra="catch"
		f.position=Vector3(19.18 if near else 5.0,0,3.2)
		m.ball_pos=f.position+Vector3(1.42,1.25,0.07)
		m.ball_vel=Vector3(2.8,-1.8,0.24)
		m.catch_plan={"f":f,"time":.04,"at":Vector2(m.ball_pos.x,m.ball_pos.z)}
		ck(m.try_live_catch() and m.pickup.clip=="dive","Reachable stretch uses dive, not standing catch")
		run_logic(29)
		if not near: await frame("live-dive",f.position+Vector3(.34,.65,0),Vector3(-1.6,1.44,-3.9))
		run_logic(22)
		ck(m.last_return.rope==near and ((m.runs==6 and m.wickets==0) if near else (m.runs==0 and m.wickets==1)),"Catch result checks inside/outside landing before scoring")
	reset()
	m.end_ball(0,false,"dot (keeper)")
	var ap: AnimationPlayer=m.bowler.get_meta("anim")
	var queued: bool = m.bowler_walk_tw.is_valid()
	(m.bowler_walk_tw as Tween).custom_step(.01)
	ck(queued and ap.current_animation=="field_walk","Ordinary dead ball queues and starts the bowler walk-back")
	reset()
	m.end_ball(0,true,"bowled")
	queued = m.bowler_walk_tw.is_valid()
	(m.bowler_walk_tw as Tween).custom_step(.01)
	ck(queued and ap.current_animation=="field_walk","Wickets also queue and start the bowler walk-back")
	print("RESULT ", checks-fails, "/", checks, " failed=",fails)
	quit(fails)
