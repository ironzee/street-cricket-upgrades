extends SceneTree
var m: Node
var checks := 0
var failed := 0
var visual := false
var out := "user://bowling-rules/"
func _initialize(): call_deferred("go")
func ck(ok: bool, label: String):
	checks += 1
	if not ok: failed += 1
	print("PASS " if ok else "FAIL ",label)
func snap(name: String, at := Vector3.ZERO, global_ui := false):
	if not visual: return
	if not global_ui:
		m.cam.position = at + Vector3(3.4,1.25,3.5)
		m.cam.look_at(at)
		m.cam.fov = 46.0
		m.ui._process(0.0)
		m.ui.banner.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+name+".png")
func reset():
	m.state = m.HITBALL
	m.ball_live = true
	m.bounce_count = 1
	m.bounced = true
	m.last_bounce_age = .21
	m.contacted = true
	m.ball_rolling = false
	m.cur_noball = false
	m.cur_wide = false
	m.free_hit = false
	m.wall_hit = false
	m.inbound_clock = 0.0
	m.runs_started = false
	m.live_run_count = 0
	m.running_extra = ""
	m.pad_checked = false
	m.ex.reset_card()
	m.ex.reset_summary()
	m.runs = 0
	m.balls = 0
	m.wickets = 0
	m.force_extra = "catch"
	m.trial_live = false
	m.pickup.clear()
	m.keeper_exchange.clear()
	m.catch_rolls.clear()
	m.catch_plan.clear()
	m.clear_held_ball()
	m.consult_next = false
	m.flow.set_free_hit(false)
	m.hud_timing.modulate.a = 0.0
	for tw in get_processed_tweens(): tw.kill()
func go():
	visual = DisplayServer.get_name() != "headless"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--field-proof="): out = a.trim_prefix("--field-proof=").trim_suffix("/") + "/"
	if visual: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.flow.set_process(false)
	m.bowl.set_process(false)
	m.head_look.set_process(false)
	m.cam_rig.set_process(false)
	m.ui.set_process(false)
	m.ui.goto("")
	m.meta.set_process(false)
	m.flow.mode = "match"
	m.fast = false
	m.auto_play = false
	m.cam_rig.reduce_motion = false
	reset()
	var bow: Node3D = m.bowler
	var ap: AnimationPlayer = bow.get_meta("anim")
	m.bstyle = m.Chars.Teen.bowl_style("fast")
	m.bowler.position = Vector3(0,0,-8.8)
	m.begin_bowler_arm(m.bstyle)
	m.animate_bowler_arm(m.bstyle,m.bstyle.release)
	m.state = m.FLIGHT
	m.continue_bowler_action(m.bstyle)
	(m.bowling_follow_tw as Tween).custom_step(.31)
	ck(bow.position.x < -.55 and bow.position.z > -8.3 and ap.current_animation_position > .49,"Bowler moves across the pitch through a continuous follow-through")
	await snap("follow", bow.position+Vector3(0,1.09,0))
	(m.bowling_follow_tw as Tween).custom_step(.38)
	ck(ap.current_animation == "bowl_slow_to_walk", "Follow-through decelerates into a recovery walk")
	reset()
	m.rain_on = true
	m.state = m.BETWEEN
	m.schedule_bowler_walkback(false)
	(m.bowler_walk_tw as Tween).custom_step(.32)
	ck(ap.current_animation == "bowl_wipe_walk" and m.held_hb.visible,"Bowler wipes the actual held ball on his shirt while walking")
	m.Chars.play_controlled(bow,"bowl_wipe_walk")
	ap.seek(.32,true)
	bow.rotation.y = 0.0  # show the shirt side of the walk-back pose
	await snap("shirt-wipe",bow.position+Vector3(0,1.14,0))
	reset()
	m.rain_on = false
	m.state = m.BETWEEN
	m.balls = 1
	m.schedule_bowler_walkback(false)
	(m.bowler_walk_tw as Tween).custom_step(.72)
	ck(ap.current_animation == "bowl_inspect" and m.held_hb.visible,"Bowler inspects and rolls the ball in hand at his mark")
	m.Chars.play_controlled(bow,"bowl_inspect")
	ap.seek(.31,true)
	await snap("inspect",bow.position+Vector3(0,1.14,0))
	reset()
	m.finish_bowler_delivery(6,false,"six")
	ck(ap.current_animation == "bowl_frustration" and m.consult_next,"Six triggers frustration and queues a pre-ball consultation")
	m.Chars.play_controlled(bow,"bowl_frustration")
	ap.seek(.40,true)
	await snap("frustration",bow.position+Vector3(0,1.23,0))
	m.next_ball()
	ck(ap.current_animation == "bowl_consult" and m.consult_time > .4,"Bowler starts with a brief teammate look after a boundary")
	reset()
	m.finish_bowler_delivery(0,true,"lbw")
	ck(ap.current_animation == "bowl_howzat","Bowler leads the appeal")
	m.Chars.play_controlled(bow,"bowl_howzat")
	ap.seek(.28,true)
	await snap("appeal",bow.position+Vector3(0,1.24,0))
	reset()
	m.trial_pending = true
	m.next_ball()
	m.end_ball(6,true,"bowled")
	ck(m.last_trial and not m.trial_live and m.balls == 0 and m.runs == 0 and m.wickets == 0,"A declared trial delivery does not change score, ball count or wickets")
	m.next_ball()
	ck(not m.trial_live,"Only the first delivery in the spell is a trial")
	reset()
	m.contacted = false
	m.cur_wide = true
	m.end_ball(0,false,"wide")
	ck(m.runs == 1 and m.balls == 0 and not m.free_hit,"A wide adds one and does not count as a delivery")
	m.contacted = false
	m.cur_noball = true
	m.end_ball(0,true,"bowled")
	ck(m.runs == 2 and m.balls == 0 and m.free_hit and m.wickets == 0,"No-ball beats wide, adds one, re-bowls and grants a free hit")
	for kind in [0,1,2]:
		reset()
		m.meta.bounce_rule = kind
		var f: Node3D = m.fielders[0]
		f.position = Vector3(3,0,3)
		m.show_flying_ball(Vector3(3.45,.91,3.24))
		m.ball_vel = Vector3(.76,.1,2)
		ck(m.house_catch_ready() == (kind > 0), "Catch rule eligibility " + str(kind))
		if kind > 0:
			ck(m.try_house_catch() and m.pickup.clip == ("field_tip_one" if kind == 1 else "field_scoop"),"First-bounce mode uses its own catch pose " + str(kind))
			m.advance_pickup(.18)
			if kind == 1: await snap("one-tip",f.position+Vector3(0,.8,0.1))
			m.advance_pickup(.28)
			ck(m.wickets == 1 and m.last_return.house == kind,"First-bounce catch settles as a wicket " + str(kind))
	reset()
	m.bowl.trial_now = false
	m.bowl.no_ball = true
	m.bowl.outcome = "bowled"
	m.bowl.out_runs = 0
	m.bowl.r_balls = 0
	m.bowl.r_wkts = 0
	m.bowl.r_runs = 0
	m.bowl.ball_result()
	ck(m.bowl.r_runs == 1 and m.bowl.r_balls == 0 and m.bowl.r_wkts == 0,"Player bowling applies the same one-run no-ball and rebowl")
	m.bowl.no_ball = false
	m.bowl.outcome = "wide"
	m.bowl.out_runs = 1
	m.bowl.ball_result()
	ck(m.bowl.r_runs == 2 and m.bowl.r_balls == 0,"Player bowling does not double-count the wide penalty")
	m.meta.bounce_rule = 1
	m.ball_pos.y = .54
	m.bounce_count = 2
	ck(not m.house_catch_ready(),"A second bounce is not eligible")
	m.bounce_count = 1
	m.free_hit = true
	ck(not m.house_catch_ready(),"Free hit overrides a one-bounce wicket")
	for pad in [false,true]:
		reset()
		m.contacted = false
		m.pad_checked = pad
		m.state = m.FLIGHT
		m.keeper.position = Vector3(0,0,10.1)
		m.batter.position = Vector3(.84,0,7)
		m.nonstriker.position = Vector3(-1.2,0,-8.1)
		m.ball_vel = Vector3(2,0,4)
		m.ball_pos = Vector3(2.5,.32,12.5)
		m.resolved = false
		m.track_keeper_delivery(.02)
		ck(not m.runs_started and m.keeper_exchange.get("phase") == "bye_chase","Missed keeper take stays live without sending the batters: " + str(pad))
		m._on_run_pressed()
		ck(m.runs_started and m.running_extra == ("LB" if pad else "B"),"Player steals the extra on the missed take: " + str(pad))
		m.advance_live_runs(m.RUN_LEG_TIME+.01)
		m.ball_pos = m.keeper.position + Vector3(.39,.31,.12)
		m.track_keeper_delivery(.02)
		ck(m.state == m.HITBALL and m.pickup.f == m.keeper,"Keeper collection transfers to the live return system")
		if pad:
			m.start_early_runs(2)
			m.advance_live_runs(.39)
			m.pickup.end = m.Z_STUMPS
			m.pickup.relay_done = false
			m.prepare_return_throw(m.keeper,m.Z_STUMPS)
			ck(m.pickup.phase == "carry_break","Keeper carries to their own stumps rather than throwing to self")
			m.judge_wicket(Vector3(0,0,1),false)
			m.advance_pickup(.37)
		else:
			for i in range(360):
				if m.state == m.HITBALL: m.advance_pickup(1.0/120.0)
				elif not m.keeper_exchange.is_empty(): m.advance_keeper_exchange(1.0/120.0)
				else: break
		ck(m.balls == 1 and m.runs == 1 and m.wickets == int(pad),"Completed extra stands; attempted next run can be run out")
		ck(m.ex.c_runs_bat == 0 and m.ex.c_extras == 1 and m.ex.c_byes == int(not pad) and m.ex.c_leg_byes == int(pad),"Scorecard credits the correct extras column, not the batter")
		ck(m.ex.cur_over.back() == ("LB1+W" if pad else "B1") and m.ex.over_runs() == [1],"Over ticker shows extra and any wicket with correct total")
		if pad: await snap("leg-bye-runout",m.keeper.position+Vector3(0,.85,-.95))
	reset()
	m.state = m.FLIGHT
	m.contacted = false
	m.keeper.position = Vector3(0,0,10.1)
	m.ball_pos = Vector3(.15,.62,10.00)
	m.track_keeper_delivery(.02)
	ck(m.keeper_exchange.phase == "take" and not m.runs_started,"A clean keeper take remains a dot")
	m.meta.trial_ball = true
	m.meta._sync_opt_btns()
	m.meta.panel.show()
	await snap("rules-settings",Vector3.ZERO,true)
	print("BOWLING RULES %d/%d" % [checks-failed,checks])
	quit(1 if failed else 0)
