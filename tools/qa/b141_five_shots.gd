extends 'res://tools/qa/b139_batting_reach.gd'
## Five checked finishes from real trainer swipes. No alternate contact rules.
var shot_order := ['COVER DRIVE','FORWARD DEFENCE','PULL SHOT','SQUARE CUT','SWEEP']

func run():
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
	m.set_time_of_day('day')
	m.ball_kind=0
	m.balls=0
	m.flow.mode='practice'
	m.ui_root.hide()
	var seq := 1
	for hand in [false,true]:
		m.set_lefty(hand)
		seq=1
		for shot in shot_order:
			m.flow.trainer_shot=shot
			m.rng.seed=141500+seq
			prep()
			var feed: Dictionary=m.ph.inbound_sample(m.dd,m.ball_pos,m.delivery_launch,m.ball_kind,m.surface_at,m.Z_CONTACT)
			var spec: Array=m.flow.TRAINER[shot]
			var result:=play(feed.point,float(spec[4]),bool(spec[5]))
			var sign_note := ' left-handed' if hand else ' right-handed'
			check(result.exact and result.shot==shot and minf(result.margin.x,result.margin.y)>0.,shot+sign_note+' hits on the actual blade')
			if not result.exact: continue
			var impact: Vector3=m.ball_pos
			var guide: Vector3=m.locked_shot.new_bat_target
			var finish := .502
			var early_jump := 0.0
			var peak := -INF
			var lowest := INF
			var min_room := Vector2.ONE
			var gap := 0.0
			var max_jump := 0.0
			var was: Vector3 = view.blade().origin
			var was_bat: Quaternion=(view.handle_pose() as Transform3D).basis.get_rotation_quaternion()
			var max_turn := 0.0
			var before := Vector3.ZERO
			var after := Vector3.ZERO
			for i in range(181):
				var t := i/240.0
				view.sample(t,guide)
				var toe: Vector3=(view.handle_pose() as Transform3D)*view.CLUB_TOE
				var bat: Quaternion=(view.handle_pose() as Transform3D).basis.get_rotation_quaternion()
				min_room=min_room.min(clearance())
				gap=maxf(gap,view.left_error)
				lowest=minf(lowest,toe.y)
				if t>.33 and t<.55: peak=maxf(peak,toe.y)
				if i>0:
					max_jump=maxf(max_jump,was.distance_to(view.blade().origin))
					if t<.135: early_jump=maxf(early_jump,was.distance_to(view.blade().origin))
					max_turn=maxf(max_turn,rad_to_deg(was_bat.angle_to(bat)))
				was=view.blade().origin
				was_bat=bat
				if i==roundi((float(result.time)-.016)*240.): before=was
				if i==roundi((float(result.time)+.016)*240.): after=was
			check(minf(min_room.x,min_room.y)>0. and gap<.008 and lowest>.002,shot+sign_note+' clears the sampled bat/body/ground envelopes with both hands on')
			view.sample(result.time,guide)
			var contact_toe: Vector3=(view.handle_pose() as Transform3D)*view.CLUB_TOE
			var contact_blade: Transform3D=view.blade()
			view.sample(finish,guide)
			var finish_toe: Vector3=(view.handle_pose() as Transform3D)*view.CLUB_TOE
			if shot=='SQUARE CUT': check(finish_toe.y<contact_toe.y-.06,'Square Cut finishes down through its contact height')
			if shot=='FORWARD DEFENCE': check(view.blade().origin.distance_to(contact_blade.origin)<.002,'Forward Defence checks the actual hit pose')
			else: check(after.distance_to(before)>.022,'The blade keeps traveling through contact')
			print('SHOT MOTION ',shot,sign_note,' time ',result.time,' grip ',gap,' room ',min_room,' toe min ',lowest,' toe contact ',contact_toe.y,' toe finish ',finish_toe.y,' toe peak ',peak,' early jump ',early_jump,' delta ',after.distance_to(before),' jump ',max_jump,' turn ',max_turn)
			if not hand and not out.is_empty():
				var prefix := '%02d-%s' % [seq,shot.to_lower().replace(' ','-')]
				m.ball.hide()
				view.sample(.02,guide)
				await proof(prefix+'-1-backlift',m.FLIGHT)
				view.sample(result.time,guide)
				m.ball.global_position=impact
				m.set_cb_ball(false)
				m.ball_look()
				m.ball.show()
				await proof(prefix+'-2-contact',m.FLIGHT)
				m.ball.hide()
				view.sample(finish,guide)
				await proof(prefix+'-3-finish',m.HITBALL)
			seq+=1
	m.queue_free()
	await process_frame
	quit(failures)

func proof(label: String, phase: int) -> void:
	if DisplayServer.get_name()=='headless': return
	var state: int=m.state
	m.state=phase
	m.cam_rig.old_state=-1
	m.cam_rig.batting_view=false
	m.cam_rig.pos=m.cam_base
	m.cam_rig.look=m.BAT_LOOK
	m.cam_rig.fov=m.BAT_FOV
	for i in range(12): m.cam_rig.update(1./60.,Vector3.ZERO)
	# Hide short-lived dust and contact ghosts so the blade is readable.
	# Keep the same game camera, pitch, and players.
	for pool in [m.trail_pool,m.dust_pool,m.confetti_pool]:
		if pool:
			for node: Node3D in pool.active: node.hide()
	var play_camera: Transform3D=m.cam.transform
	var play_fov: float=m.cam.fov
	await picture(label+'-game',false)
	var focus := actor.global_position+Vector3.UP*1.36
	m.cam.position=focus+Vector3(5.60,.56,-.65)
	m.cam.look_at(focus)
	m.cam.fov=43.
	await picture(label+'-front',true)
	m.cam.transform=play_camera
	m.cam.fov=play_fov
	m.state=state

func picture(label: String,crop: bool) -> void:
	await process_frame
	RenderingServer.force_draw(true)
	var img := root.get_texture().get_image()
	if crop:
		var center: Vector2=m.cam.unproject_position(actor.global_position+Vector3.UP*1.36)*Vector2(img.get_size())/root.get_visible_rect().size
		var box := Vector2i(roundi(img.get_height()*.96),roundi(img.get_height()*.98))
		img=img.get_region(Rect2i(Vector2i(center)-box/2,box).intersection(Rect2i(Vector2i.ZERO,img.get_size())))
	assert(img.save_jpg(out.path_join(label+'.jpg'),.91)==OK)
