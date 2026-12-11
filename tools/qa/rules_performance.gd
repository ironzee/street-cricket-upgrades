extends SceneTree
var m: Node
var passed := 0
var failed := 0
var out := ""
func _initialize(): call_deferred("go")
func check(ok: bool, text: String):
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",text)
func snap(name: String):
	if out.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func go():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): out = arg.trim_prefix("--proof=")
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for node in [m,m.ui,m.bowl,m.flow,m.meta,m.cam_rig,m.head_look]: node.set_process(false)
	await process_frame
	m.flow.mode = "match"
	m.flow.super_over = false
	m.flow.wkts = 5
	m.meta.pick_rules(1,false)
	m.ui.refresh_rules()
	m.state = m.TITLE
	m.ui.goto("title")
	m.ui.banner.hide()
	m.ui._process(0.0)
	check(m.ui.rules_button.text.ends_with("TAPE-BALL LEAGUE") and m.meta.bounce_rule==1 and m.meta.trial_ball and m.meta.retire_limit==25,"Title preset applies tape-ball rules together")
	await snap("rules-preset")
	m.flow._apply_limits()
	check(m.TOTAL_WICKETS == 6,"Full-roster tape-ball match permits a final lone batter")
	var c: RefCounted = m.MatchCard.new(m.SQUAD_YOU,m.SQUAD_OPP)
	c.record_bat(0,26,true,4)
	c.try_retire(0,25)
	for who in [2,3,4,5]: c.replace_out(who,true)
	check(c.striker == 0 and not c.solo and c.bat[0].r==26,"Retiree first returns with their score before a last-man innings")
	c.replace_out(0,true)
	check(c.solo and c.striker==1 and c.partner==-1,"After bench and retirement queue empty, surviving batter takes strike")
	m.ui.goto("")
	m.match_card=c
	m.state=m.BETWEEN
	m.switch_to_solo()
	m.runs_started = false
	m.start_early_runs(1)
	check(not m.nonstriker.visible and not m.runs_started,"Last-man state hides dismissed partner and does not post a single")
	m.start_early_runs(2)
	m.advance_live_runs(m.RUN_LEG_TIME+.2)
	check(m.live_completed_runs()==0,"Solo runner must return before the pair counts")
	m.advance_live_runs(m.RUN_LEG_TIME)
	check(m.live_completed_runs()==2,"Out and back scores two for the lone batter")
	m.cancel_early_runs()
	m.runs = 26
	m.wickets = 5
	m.balls = 8
	m.ui._process(0.0)
	m.ui.banner.hide()
	m.cam.position = Vector3(-3.75,2.95,11.4)
	m.cam.look_at(Vector3(0,1.08,m.batter.position.z))
	await snap("last-batter")
	m.dd = {"x_t":.12}
	m.stump_bound=true
	m.bounced=true
	m.contacted=false
	m.free_hit=false
	m.cur_noball=false
	m.trial_live=false
	var p := Vector3(.12,.54,7.13)
	check(not m.laws_pad_out(p-Vector3(0,0,.01),p),"Tape-ball has no LBW")
	m.meta.pick_rules(2,false)
	check(m.laws_pad_out(p-Vector3(0,0,.01),p) and m.meta.retire_limit==0 and m.meta.bounce_rule==0,"Laws-ish protects standard catch and straight-pad rule")
	m.free_hit=true
	check(not m.laws_pad_out(p-Vector3(0,0,.01),p),"Free hit protects this simplified LBW decision")
	m.TOTAL_BALLS=18
	m.TOTAL_WICKETS=5
	check(m.result_margin(14,20,5,18)=="Won by 5 runs" and m.result_margin(20,20,4,17)=="Won by 1 wicket (1 ball left)" and m.result_margin(19,20,3,18)=="Scores tied","Result margins handle run wins, chase wins and ties")
	m.quality=2
	m.fx_clock=0
	for j in range(150):
		m.spawn_confetti(Vector3(0,3,1),1)
		m.spawn_ghost(Vector3(j*.005,1,3))
		m.dust_mote(Vector3(1,0,3),.22,Color(.9,.8,.3,.7),.2)
	check(m.confetti_pool.items.size()==60 and m.trail_pool.items.size()<=24 and m.dust_pool.items.size()==24,"Confetti, trail and transient dust never exceed their fixed pools")
	var old_id: int = m.confetti_pool.items[0].get_instance_id()
	m.update_fx(4.0)
	m.spawn_confetti(Vector3(0,2,5),60)
	check(m.confetti_pool.items[0].get_instance_id()==old_id and m.trail_pool.active.is_empty() and m.dust_pool.active.is_empty(),"Expired effects recycle real nodes rather than freeing and rebuilding")
	m.set_time_of_day("dusk")
	m.update_ambient_particles()
	var fx_id: int = m.firefly_batch.multimesh.get_instance_id()
	m.set_time_of_day("golden")
	m.update_ambient_particles()
	m.set_time_of_day("dusk")
	m.update_ambient_particles()
	check(m.firefly_batch.visible and m.firefly_batch.multimesh.get_instance_id()==fx_id and m.mote_batch.multimesh.instance_count==20,"Dusk and golden-hour particle banks reuse two multimeshes")
	var ring = preload("res://scripts/vector_ring.gd").new(3)
	for j in range(6): ring.append(Vector3(j,0,0))
	check(ring.size()==3 and ring.sample(0).x==3 and ring.sample(2).x==5,"Trajectory ring reads last samples in chronological order after overwrite")
	ring.clear()
	check(ring.size()==0 and ring.values.size()==3,"Reset leaves trajectory backing storage intact")
	var a: AnimationPlayer=m.batter.get_meta("anim")
	var b: AnimationPlayer=m.bowler.get_meta("anim")
	check(a.get_animation_library("")==b.get_animation_library("") and a!=b,"Rigs share clip resources, not playback state")
	m.Chars.play(m.bowler,"run",1.0,.32)
	var time:=a.current_animation_position
	var at:=b.current_animation_position
	m.Chars.play(m.bowler,"run")
	check(is_equal_approx(b.current_animation_position,at) and is_equal_approx(a.current_animation_position,time),"Repeated loop selection leaves both animation playheads intact")
	m.force_mobile_fx=true
	m.apply_quality(1)
	check(m.sun_light.directional_shadow_max_distance==22 and m.sun_light.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,"Mobile medium tier keeps two cascades near the pitch")
	m.cam.position=Vector3(0,4,22)
	m.cam.look_at(Vector3(0,1,0))
	m.apply_quality(0)
	check(not m.sun_light.shadow_enabled and m.crowd_lod[0].proxy.visible and not m.crowd_lod[0].rig.visible,"Low tier disables shadows and swaps a far spectator to its proxy")
	m.set_time_of_day("day")
	m.hud_timing.modulate.a = 0.0
	m.ui.banner.hide()
	m.cam.position = Vector3(-17,10,14)
	m.cam.look_at(Vector3(-14.5,7.8,-9.4))
	m.update_scene_lod()
	await snap("mobile-lod")
	m.meta.sfx_vol=1.0
	for i in range(4): m.sfx("whoosh")
	m.sfx("stumps")
	var voices:=0
	var important:=false
	for voice in m.sfx_pool:
		voices+=int(voice.playing)
		important=important or (voice.playing and int(voice.get_meta("priority",0))==5)
	check(voices==4 and important,"Low tier caps effects at four voices and gives stumps priority")
	m.ui.sync_scoreboard(true)
	var updates: int=m.ui.score_updates
	for j in range(75): m.ui.sync_scoreboard(true)
	check(m.ui.score_updates==updates,"An unchanged score leaves canvas text and pills alone")
	m.runs+=1
	m.ui.sync_scoreboard(true)
	check(m.ui.score_updates==updates+1 and m.ui.s_score.text.begins_with(str(m.runs)),"A changed score refreshes the canvas once")
	for seconds in [0.12,.40,1.0,2.0,3.4]:
		var distance: float = m.ph.field_distance_for_time(seconds,.9)
		check(absf(m.ph.field_reach_seconds(distance,.9)-seconds)<.001,"Squared interception threshold inverts exact travel time at %.2f seconds" % seconds)
	print("RULES PERF %d/%d" % [passed,passed+failed])
	quit(int(failed>0))
