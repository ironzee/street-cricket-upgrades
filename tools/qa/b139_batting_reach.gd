extends 'res://tools/qa/b136_integrated_batter.gd'
## 60 seeded CPU deliveries, and a separate real touch exercise for each shot.
## No scripted contact, extended blade, auto bat, or substituted scoring path.
var stats := {"wide":0,"stumps":0,"off":0,"leg":0,"bouncer":0,"high":0,"outside":0,"reachable":0,"tested":0,"noball":0}
var checks := true
var lineup := ["STRAIGHT DRIVE","COVER DRIVE","ON DRIVE","SQUARE CUT","PULL SHOT","FORWARD DEFENCE","SWEEP","LOFTED STRAIGHT DRIVE"]

func run():
	for a in OS.get_cmdline_user_args():
		if a.begins_with('--proof='): out=a.trim_prefix('--proof=')
		if a=='--shots-only': checks=false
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
	m.flow.mode='match'
	m.rng.seed=139822
	m.flow.launch_match()
	m.fast=true
	m.qa_log=false
	m.set_time_of_day('day')
	actor=m.batter
	view=actor.get_meta('integrated_batter')
	view.set_process(false)
	m.ui_root.hide()
	m.state=m.BETWEEN
	view.address(0)
	await snap('00-waiting')
	m.state=m.BOWL_ARM
	view.address(0)
	report('READY')
	await snap('01-ready')
	if checks:
		for i in range(60):
			m.rng.seed=139822+i*1009
			m.ball_kind=i%3
			m.set_lefty(i%2==1)
			m.balls=i%18
			prep()
			var sample: Dictionary = m.ph.inbound_sample(m.dd,m.ball_pos,m.delivery_launch,m.ball_kind,m.surface_at,m.Z_CONTACT)
			var at: Vector3 = sample.point
			stats.tested+=1
			if m.cur_wide:
				stats.wide+=1
				continue
			if m.cur_noball: stats.noball+=1
			var line: String = m.dd.line
			stats[line]+=1
			if m.dd.length=='bouncer': stats.bouncer+=1
			var limit: float=m.dd.strike_cap
			if at.y>limit+.004: stats.high+=1
			if at.x*(-1.0 if m.lefty else 1.0)>.704 or at.x*(-1.0 if m.lefty else 1.0)<-.604: stats.outside+=1
			var hand := -1.0 if m.lefty else 1.0
			var line_x := at.x*hand
			var aim := 0.0
			if m.dd.length in ['bouncer','short']:
				aim = 1.53 if line_x>.55 else (-1.35 if line_x<.37 else 0.0)
			elif line_x<-.18: aim=-.46
			elif line_x>.55: aim=.75
			elif line_x>.25: aim=.39
			elif m.dd.length=='good': aim=.72
			var result:=play(at,aim,false)
			if result.exact: stats.reachable+=1
			print('BALL ',i,' ',m.dd.type,' ',m.lefty,' ',at,' ',line,' ',result)
		print('DELIVERY STATS ',stats)
		check(stats.high==0 and stats.outside==0,'All non-wide feeds cross inside the line and height limits')
		check(stats.reachable==stats.tested-stats.wide,'All non-wide balls connect with a timed drag and swipe')
	m.set_lefty(false)
	m.ball_kind=0
	m.balls=0
	m.flow.mode='practice'
	var seq:=2
	for shot in lineup:
		m.flow.trainer_shot=shot
		m.rng.seed=139400+seq
		prep()
		var sample: Dictionary = m.ph.inbound_sample(m.dd,m.ball_pos,m.delivery_launch,m.ball_kind,m.surface_at,m.Z_CONTACT)
		var spec: Array=m.flow.TRAINER[shot]
		var at: Vector3=sample.point
		var result:=play(at,float(spec[4]),bool(spec[5]))
		check(result.exact and m.locked_shot.name==shot and result.left<.008 and minf(result.margin.x,result.margin.y)>0.,shot+' connects on the real blade with a clear grip')
		print('SHOT ',shot,' ',at,' ',result)
		if result.touch:
			m.ball.position=m.ball_pos
			m.ball.show()
			m.set_cb_ball(false)
			m.ball_look()
			report(shot)
			await snap('%02d-%s' % [seq,shot.to_lower().replace(' ','-')])
		if checks and result.touch:
			var worst := Vector2(1,1)
			var worst_grip := 0.0
			var crossings := 0
			for i in range(169):
				var t := i/240.0
				view.sample(t,m.locked_shot.new_bat_target)
				var space := clearance()
				worst=worst.min(space)
				worst_grip=maxf(worst_grip,view.left_error)
				if minf(space.x,space.y)<0.0:
					crossings+=1
					print('PATH OVERLAP ',shot,' ',t,' ',space)
					clearance(true)
			check(crossings==0 and worst_grip<.008,shot+' clears the sampled 240 Hz blade and handle envelopes, with both hands on the bat')
			print('MOTION ',shot,' ',worst,' crossings=',crossings,' left=',worst_grip)
		seq+=1
	m.queue_free()
	await process_frame
	quit(failures)

func prep() -> void:
	m._cancel_bat_pointers()
	m.locked_shot={}
	m.next_ball()
	actor=m.batter
	view=actor.get_meta('integrated_batter')
	view.set_process(false)
	m.animate_bowler_arm(m.bstyle,float(m.bstyle.release))
	m.deliver()
	view.address(0)

func press(index: int, xy: Vector2, pressed := true) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index=index
	event.position=xy
	event.pressed=pressed
	return event

func drag(index: int, xy: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index=index
	event.position=xy
	return event

func play(at: Vector3, angle: float, lofted: bool) -> Dictionary:
	var box := root.get_visible_rect().size
	var hand := -1.0 if m.lefty else 1.0
	var walk_at := box*Vector2(.74 if m.lefty else .26,.70)
	var hit_at := box*Vector2(.26 if m.lefty else .74,.70)
	var alignment := .22 if m.flow.mode=='practice' else .12
	var delta_x := at.x+alignment*hand-actor.position.x
	var head_depth := actor.position.z-6.775
	var delta := Vector2(delta_x/5.8,-head_depth/3.25)*minf(box.x,box.y)
	m._begin_bat_event(press(1,walk_at))
	m._owned_bat_event(drag(1,walk_at+delta))
	m._owned_bat_event(press(1,walk_at+delta,false))
	var distance := 117.0 if lofted else 46.0
	var swipe := Vector2(sin(angle*hand),-cos(angle*hand))*distance
	var used := false
	for i in range(400):
		if m.state != m.FLIGHT: break
		m._bat_drag_update(m.LIVE_TICK)
		if not used and m.ball_pos.z>=m.Z_CONTACT-maxf(1.0,m.ball_vel.z)*.080:
			used=true
			view.address(0)
			m._begin_bat_event(press(2,hit_at))
			m._owned_bat_event(drag(2,hit_at+swipe))
			m._owned_bat_event(press(2,hit_at+swipe,false))
		m.advance_live_clock(m.LIVE_TICK)
	var touched: bool=m.contacted and m.state==m.HITBALL
	var margin := Vector2.ZERO
	if touched: margin=clearance()
	var exact: bool = touched and view.blade_hit(view.blade(),m.ball_pos,m.ph.BALL_RADIUS).touch
	return {'touch':touched,'exact':exact,'accepted':used and not m.locked_shot.is_empty(),'shot':m.locked_shot.get('name',''),'x':actor.position.x,'z':actor.position.z,'time':view.last_time,'margin':margin,'left':view.left_error}
