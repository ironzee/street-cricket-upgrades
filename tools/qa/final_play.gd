extends SceneTree
var m: Node
var out := ""
var checks := 0
var bad := 0
func _initialize(): call_deferred("go")
func ck(ok: bool, label: String):
	checks += 1
	if not ok: bad += 1
	print("PASS " if ok else "FAIL ",label)
func snap(name: String):
	if out.is_empty() or DisplayServer.get_name() == "headless": return
	m.ui._process(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/"+name+".png")
func go():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): out = arg.get_slice("=",1)
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for n in [m,m.flow,m.bowl,m.ui,m.cam_rig,m.head_look]: n.set_process(false)
	m.auto_play = false
	m.fast = false
	m.cam_rig.reduce_motion = false
	m.ui.goto("trainer")
	ck(m.ui.trainer_pick.text == "COVER DRIVE" and m.flow.TRAINER.size() == 20,"Title trainer picker offers 20 reference strokes")
	await snap("trainer-picker")
	for shot in m.flow.TRAINER:
		m.flow.trainer_shot = shot
		var data: Array = m.flow.TRAINER[shot]
		var d: Dictionary = m.flow.trainer_feed(1.0)
		var l: Dictionary = m.flow.trainer_feed(-1.0)
		ck(d.type==data[0] and d.length==data[1] and is_equal_approx(d.x_t,-l.x_t) and m.flow.trainer_matches(data[4],data[5],shot.contains("DEFENCE")),shot+" feed, mirror and gesture")
	m.flow.open_trainer("COVER DRIVE")
	ck(m.flow.mode=="practice" and m.TOTAL_BALLS==5,"Drill opens as five practice balls")
	m.next_ball()
	ck(m.pending_dd.type=="fast" and m.pending_dd.length=="full" and is_equal_approx(m.pending_dd.x_t,.82),"Next delivery uses the selected trainer feed")
	m.ui.banner.hide()
	await snap("trainer-drill")
	m.deliver()
	m.state=m.FLIGHT
	var saw := false
	# Wait for fielding and the return, not only the shot to the boundary.
	for i in 1200:
		if m.state not in [m.FLIGHT,m.HITBALL]: break
		if not saw and m.ball_pos.z >= 5.55:
			saw=true
			m.swipe_apply(Vector2(sin(.75),-cos(.75))*30.0)
			m._on_swing()
		m.advance_live_clock(m.LIVE_TICK)
	ck(saw and m.shot_name=="COVER DRIVE" and m.flow.prac_shots==1 and not m.flow.trainer_grade.is_empty(),"Actual delivery, timed swing and physics give a trainer grade")
	await snap("trainer-grade")
	m.flow.trainer_shot=""
	m.flow.mode="match"
	m.state=m.FLIGHT
	m.balls=0
	m.meta.stats.matches=0
	m.loft=false
	m.aim_idx=2
	m.use_swipe_ang=false
	ck(not m.first_over_aim_hint().is_empty(),"First-over aim shows the predicted stroke for a new player")
	m.balls=6
	ck(m.first_over_aim_hint().is_empty(),"Hints stop after the first over")
	m.ex.set_difficulty("EASY")
	var easy: float = m.ex.shot_window("HOOK SHOT",m.dd)
	m.ex.set_difficulty("HARD")
	ck(easy > m.ex.shot_window("HOOK SHOT",m.dd) and m.ex.shot_window("FORWARD DEFENCE",m.dd) > m.ex.shot_window("HOOK SHOT",m.dd),"Advanced shots require closer timing on Hard")
	m.rain_on=false
	var dry: float = m.mix_gain("bat_crack")
	m.rain_on=true
	ck(m.mix_gain("bat_crack") > dry,"Bat contact stays audible in wet mix")
	m.state=m.RESULT
	m.result_title.text="SO CLOSE!"
	m._pop_result(false)
	ck(m.cam_rig.cine_t>0.0,"Loss starts an independent walk-off camera beat")
	m.cam_rig.reset()
	m.result_title.text="VICTORY!"
	m._pop_result(true)
	ck(m.cam_rig.cine_look.z==1.0,"Victory camera frames the team huddle")
	print("FINAL PLAY %d/%d" % [checks-bad,checks])
	quit(1 if bad else 0)
