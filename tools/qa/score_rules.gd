extends SceneTree
var m: Node
var failed := 0
var checked := 0
var out := ""
func _initialize(): call_deferred("go")
func ck(v: bool,msg: String):
	checked += 1
	if not v: failed += 1
	print("PASS " if v else "FAIL ", msg)
func snap(file: String, aim := Vector3.INF):
	if out.is_empty(): return
	if aim != Vector3.INF:
		m.cam.position = aim + Vector3(2.8,.65,3.65)
		m.cam.look_at(aim)
		m.cam.fov = 46
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
func go():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): out = arg.trim_prefix("--proof=")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for node in [m,m.ui,m.bowl,m.flow,m.meta,m.cam_rig,m.head_look]: node.set_process(false)
	m.fast = false
	m.auto_play = false
	m.flow.mode = "match"
	m.ui.goto("")
	m.flow.panel_info.hide()
	m.flow.panel_setup.hide()
	m.flow.panel_toss.hide()
	m.state = m.BETWEEN
	m.match_card = m.MatchCard.new(m.SQUAD_YOU,m.SQUAD_OPP)
	var c: RefCounted = m.match_card
	for i in 25: c.record_bat(0,1,true,0)
	ck(c.try_retire(0,25) and c.striker == 2 and not c.bat[0].out,"Retire at 25 admits the next batter without a wicket")
	for i in 10: c.record_bat(2,5,true,0)
	ck(c.try_retire(2,50) and c.striker == 3,"Optional 50-run retirement uses batter runs")
	for i in [3,4,5]: c.replace_out(i)
	ck(c.striker == 0 and c.bat[0].r == 25 and not c.bat[0].retired,"First retiree can resume the same line when the bench empties")
	c.record_bat(0,4,true,4)
	c.record_bat(1,6,true,6)
	c.record_bowl(0,11,true,true)
	c.record_bowl(1,3,false,false)
	ck(c.bat[0].r == 29 and c.bat[0].b == 26 and c.bat[0].four == 1,"Individual retained runs, balls and boundaries")
	ck(c.figures[0] == {"b":1,"r":11,"w":1} and c.figures[1].b == 0,"Bowling figures retain legal balls, run charges and wickets")
	ck(c.ordered_bowler(5) == 0 and c.ordered_bowler(6) == 1,"New bowler figures start at the legal over boundary")
	m.ui.show_match_card()
	ck(m.ui.card_batting.text.contains("AARAV") and m.ui.card_bowling.text.contains("SUNNY"),"Scorecard displays batter and bowler tables")
	await snap("scorecard")
	m.ui.card_overlay.hide()
	m.flow.scheduled_balls = 18
	m.rain_on = true
	m.runs = 85
	m.wickets = 2
	m.ex.shots = [{"a":0.8,"d":1.0,"r":6,"w":false},{"a":-1.6,"d":0.8,"r":4,"w":false}]
	m.flow.setup_break_for_bowling()
	m.ui._process(0.0)
	ck(m.ui.cur_screen == "info" and m.ui.info_summary.text.contains("TOP BAT") and m.ui.info_wheel.shots.size() == 2,"Innings break presents actual highlights and shot map")
	await snap("innings-break")
	var rain: Dictionary = m.flow.plan_chase(36,18,true)
	ck(rain.balls == 12 and rain.par == 28 and rain.target == 29,"Monsoon removes one over and sets arcade par plus one")
	ck(m.flow.plan_chase(36,6,true).target == 37 and m.flow.plan_chase(36,18,false).balls == 18,"One-over and dry games keep normal target")
	ck(m.flow.required_text(19,12).contains("9.5/OV") and m.flow.required_text(1,0).contains("NO BALLS LEFT"),"Required-rate calculation handles a chase and no-ball-left end state")
	m.ui.goto("")
	m.flow.panel_info.hide()
	m.state = m.BETWEEN
	for rule in ["wide","no_ball","leg_bye"]:
		m.umpire.position = Vector3(1.8,0,2.0)
		m.umpire.rotation.y = 0
		m.umpire_ruling(rule)
		var ap: AnimationPlayer = m.umpire.get_meta("anim")
		ck(ap.current_animation == "signal_"+rule,"Dedicated umpire ruling animation for "+rule)
		m.Chars.play_controlled(m.umpire,"signal_"+rule)
		ap.seek(.5,true)
		await snap(rule,m.umpire.position+Vector3(0,1.1,0))
	m.state = m.HITBALL
	m.ball_live = true
	m.trial_live = false
	m.free_hit = true
	m.ball_rolling = true
	var prior: Array = [m.runs,m.balls,m.wickets]
	for i in [0,m.prop_pockets.size()-1]:
		m.trapped_age = 0.0
		var pocket: AABB = m.prop_pockets[i]
		m.ball_pos = pocket.get_center()
		m.ball_vel = Vector3(.4,0,0)
		for step in 9:
			if m.check_trapped_ball(m.ball_pos,.02): break
		ck(m.state == m.BETWEEN and prior == [m.runs,m.balls,m.wickets] and m.free_hit,"Trapped ball re-bowls without score or free-hit loss")
		m.state = m.HITBALL
	m.runs = 0
	m.balls = 0
	m.wickets = 0
	m.free_hit = true
	m.cur_wide = true
	m.cur_noball = false
	m.contacted = false
	m.end_ball(0,true,"bowled")
	ck(m.free_hit and m.balls == 0 and m.wickets == 0,"Wide does not consume the free hit")
	m.cur_wide = false
	m.end_ball(0,true,"bowled")
	ck(not m.free_hit and m.balls == 1 and m.wickets == 0,"Legal free hit protects bowled dismissal then is consumed")
	m.balls = 0
	m.wickets = 0
	m.runs = 0
	m.free_hit = true
	m.last_return = {"end":m.Z_STUMPS}
	m.end_ball(0,true,"run out (direct hit)")
	ck(not m.free_hit and m.wickets == 1,"Free hit does not protect a run-out")
	m.state = m.HITBALL
	m.contacted = true
	m.bounced = false
	m.ball_live = true
	m.free_hit = false
	m.ball_rolling = false
	m.ball_scuff = .33
	m.ball_pos = Vector3(m.ROOF_HALF - .06,4.0,0)
	m.ball_vel = Vector3(13,0,0)
	var before_six: int = m.runs
	m.step_ball(.12)
	ck(m.replace_lost_ball and m.runs == before_six + 6,"Airborne parapet exit scores six and reserves a replacement ball")
	m.prepare_replacement_ball()
	ck(not m.replace_lost_ball and m.ball_scuff == 0.0,"Replacement ball clears the old ball's scuffs")
	m.cancel_early_runs()
	m.batter.position.z = 7.0
	m.nonstriker.position.z = -8.15
	m.start_early_runs(3)
	m.advance_live_runs(m.RUN_LEG_TIME*3)
	m.pickup = {"runs":3,"recovery":0,"backup":null,"elapsed":0.0,"end":m.Z_STUMPS,"throw_error":0.9}
	m.state = m.HITBALL
	m.ball_live = true
	m.ball_pos = Vector3(2,.2,8)
	for f in m.fielders: f.visible = false
	m.begin_overthrow(Vector3(.8,0,.4))
	m.pickup.elapsed = .5
	m.advance_overthrow(.015)
	ck(m.pickup.get("extra_run",false) and m.live_run_count == 3,"Ungathered overthrow offers a fourth leg after three completed runs")
	m._on_run_pressed()
	ck(m.live_run_count == 4,"Player calls the offered overthrow leg")
	m.advance_live_runs(m.RUN_LEG_TIME)
	ck(m.live_completed_runs() == 4,"Fourth completed leg is not clamped to three")
	var previous_runs: int = m.runs
	m.finish_field_return(false,"fielded overthrow")
	ck(m.runs == previous_runs+4 and m.last_return.overthrow_runs == 1,"The completed overthrow and all three earlier legs post exactly once")
	for f in m.fielders: f.visible = true
	m.pickup.clear()
	m.cancel_early_runs()
	m.rp.mark_release()
	for j in 26: m.rp.record(.04)
	ck(not m.rp.request_runout(m.Z_BOWL_STUMPS,false),"Broadcast batting does not queue an automatic run-out replay")
	var last_state: int = m.state
	m.state = m.CHASE  # Non-batting replay still offers the same crease view.
	m.rp.request_runout(m.Z_BOWL_STUMPS,false)
	m.state = last_state
	ck(m.rp.pending and m.rp.review_end == m.Z_BOWL_STUMPS,"Close run-out review queues against the correct wicket")
	for j in 20: m.rp.record(.04)
	m.rp.begin("runout")
	m.rp._camera(m.rp.clip[0],1.0)
	ck(m.rp.playing and m.rp.angles == ["crease","crease_high"],"Run-out uses crease angles and a broadcast decision")
	await snap("run-out-review")
	m.rp.finish()
	m.rp.buf.clear()
	m.bowl.bot = true
	m.flow.start_super_over()
	ck(m.flow.super_over and m.TOTAL_BALLS == 6 and m.TOTAL_WICKETS == 2,"Regulation tie opens a six-ball, two-wicket innings")
	m.runs = 9
	m.finish_super_over()
	ck(m.flow.super_leg == 2 and m.bowl.active and m.bowl.target == 10,"Super over backs the user's six balls with an interactive defending innings")
	m.ai_runs = 9
	m.finish_super_over_result()
	ck(m.flow.super_round == 2 and m.flow.super_leg == 1,"A tied super over restarts rather than silently picking a winner")
	print("SCORE RULES %d/%d" % [checked-failed,checked])
	quit(1 if failed else 0)
