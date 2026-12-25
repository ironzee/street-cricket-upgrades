extends 'res://tools/qa/b139_batting_reach.gd'
## Poses from the in-game rig, including a ball hit by a real timed swipe.
func run():
	proof_field_of_view=42.0
	proof_crop=Vector2i(900,755)
	for a in OS.get_cmdline_user_args():
		if a.begins_with('--proof='): out=a.trim_prefix('--proof=')
	if not out.is_empty(): DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	m=load('res://scenes/main.tscn').instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	for n in [m,m.flow,m.story,m.cam_rig,m.head_look,m.bowl,m.ui]: n.set_process(false)
	for tween in get_processed_tweens(): tween.kill()
	m.auto_play=false
	m.meta.trial_ball=false
	m.meta.hints_seen=true
	m.flow.force_defaults(true)
	m.flow.user_bats_first=true
	m.flow.launch_match()
	m.fast=true
	m.qa_log=false
	m.set_time_of_day('day')
	m.set_lefty(false)
	actor=m.batter
	view=actor.get_meta('integrated_batter')
	view.set_process(false)
	m.ui_root.hide()
	m.ball.hide()
	check(view.orthodox.has('stance') and view.orthodox.has('drive'),'Both animation-only tracks are loaded')
	check(view.scene.find_children('*','MeshInstance3D',true,false).size()==2,'Only the current batter and bat are drawn')
	m.state=m.BETWEEN
	view.address(0)
	check(view.left_error<.008 and minf(clearance().x,clearance().y)>0.0,'Stance holds both gloves on the bat and clears the body')
	report('STANCE')
	await snap('01-stance')
	var address_clearance := Vector2.ONE
	var address_grip := 0.0
	for i in range(385):
		view.lift=i/384.0
		view.address(.00000000001)
		var stance_space:=clearance()
		if minf(stance_space.x,stance_space.y)<0.0 or view.left_error>.008:
			print('ADDRESS OVERLAP ',i,' ',stance_space,' left ',view.left_error)
			clearance(true)
		address_clearance=address_clearance.min(stance_space)
		address_grip=maxf(address_grip,view.left_error)
	print('ADDRESS TRANSITION ',address_clearance,' gap ',address_grip)
	check(minf(address_clearance.x,address_clearance.y)>0.0 and address_grip<.008,'Stance and ready transition clear the body and keep both grips')
	m.ball_kind=0
	m.balls=0
	m.flow.mode='practice'
	m.flow.trainer_shot='STRAIGHT DRIVE'
	m.rng.seed=139402
	prep()
	var feed: Dictionary=m.ph.inbound_sample(m.dd,m.ball_pos,m.delivery_launch,m.ball_kind,m.surface_at,m.Z_CONTACT)
	var spec: Array=m.flow.TRAINER['STRAIGHT DRIVE']
	var result:=play(feed.point,float(spec[4]),false)
	check(result.exact and result.shot=='STRAIGHT DRIVE' and result.left<.008 and minf(result.margin.x,result.margin.y)>0.0,'Timed drag and swipe hits the physical blade with both hands still on it')
	print('CONTACT RESULT ',result)
	if result.touch:
		var guide: Vector3=m.locked_shot.new_bat_target
		m.ball.hide()
		view.sample(.155,guide)
		report('BACKLIFT')
		await snap('02-backlift')
		view.sample(result.time,guide)
		m.ball.global_position=m.ball_pos
		m.ball.show()
		m.set_cb_ball(false)
		m.ball_look()
		report('CONTACT')
		await snap('03-contact')
		m.ball.hide()
		view.sample(.502,guide)
		report('FINISH')
		await snap('04-finish')
		var crossings := 0
		var least := Vector2.ONE
		var lowest := INF
		for i in range(179):
			view.sample(i/240.0,guide)
			var c:=clearance()
			var toe := (view.handle_pose() as Transform3D)*(view.CLUB_TOE as Vector3)
			lowest=minf(lowest,toe.y)
			least=least.min(c)
			if minf(c.x,c.y)<0 or view.left_error>.008:
				crossings+=1
				print('CLEARANCE AT ',i/240.,' ',c,' ',view.left_error)
		check(crossings==0,'No sampled bat/body crossings or broken grips at 240 Hz')
		print('CLEARANCE minima ',least,' lowest blade toe ',lowest)
		check(lowest>=.002,'Blade toe stays above the pitch over the sampled drive')
	m.queue_free()
	await process_frame
	quit(failures)
