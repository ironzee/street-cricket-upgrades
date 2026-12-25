extends SceneTree
## Regenerate the 49 arm rows for the integrated batter's run-up lift.
## godot --headless --path . --script tools/player_art/bake_integrated_ready.gd -- --out=/tmp/ready.json
func _initialize() -> void: call_deferred('run')

func run() -> void:
	RenderingServer.render_loop_enabled=false
	var game: Node=load('res://scenes/main.tscn').instantiate()
	root.add_child(game)
	await process_frame
	for node in [game,game.flow,game.story,game.cam_rig,game.head_look,game.bowl,game.ui]: node.set_process(false)
	var batter: Node3D=game.batter
	var view: Node3D=batter.get_meta('integrated_batter')
	view.set_process(false)
	game.state=game.BETWEEN
	view.address(0)
	var wait: Transform3D=view.handle_pose()
	var desired: Basis = view.basis_y(Vector3(.03,.887,-.462),Vector3(.96,.14,.25))
	var finish := Transform3D(desired,Vector3(-.145,.500,-.113))
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(view.POSE_FILE))
	var path := '/tmp/b139-ready.json'
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with('--out='): path=arg.trim_prefix('--out=')
	var source: Array=data.address
	view.address_track=source
	var rows := [source[0]]
	var previous := wait
	for index in range(1,49):
		var p := index/48.
		view.lift=p
		view.address(.0000000001)
		var mix := smoothstep(.0,1.0,p)
		var reference := wait.interpolate_with(finish,mix)
		var hands := wait.origin.lerp(finish.origin,p)
		reference.origin=hands
		var shoulders: Array[Vector3]=[view.bone('RightArm').origin,view.bone('LeftArm').origin]
		var spine: Vector3=view.bone('Spine1').origin
		var head: Vector3=view.bone('Head').origin
		var hull: Array=[view.bone('Hips').origin,spine,.095,spine,spine+Vector3.UP*.065,.099,head,head+Vector3.UP*.074,.092]
		var lens: Array[Vector2]=[]
		var hints: Array[Vector3]=[]
		for side in ['Right','Left']:
			var at: Vector3=view.bone(side+'ForeArm').origin
			lens.append(Vector2(at.distance_to(shoulders[lens.size()]),at.distance_to(view.bone(side+'Hand').origin)))
			hints.append(shoulders[hints.size()]+Vector3(.02,-.11,-.03 if side=='Right' else .06))
			hull.append_array([view.bone(side+'UpLeg').origin,view.bone(side+'Leg').origin,.057,view.bone(side+'Leg').origin,view.bone(side+'Foot').origin,.052])
		var chosen := reference
		var elbow: Array=[]
		var best := INF
		var pivot: Vector3 = reference*view.LEFT_GRIP
		for base in [reference,previous]:
			for bank in [-.38,-.19,0.,.19,.38]:
				for roll in [-1.4,-.94,-.52,-.24,0.,.24,.52,.94,1.4]:
					var turned: Basis=Basis(Vector3.RIGHT,bank)*Basis(base.basis.y,roll)*base.basis
					for extra in [Vector3.ZERO,Vector3(-.032,0,0),Vector3(.027,0,0),Vector3(0,.022,0),Vector3(0,0,.030),Vector3(0,0,-.03)]:
						var trial: Transform3D=view.couple(Transform3D(turned,pivot-turned*view.LEFT_GRIP+extra),shoulders[0],shoulders[1],view.reach('Right')-.004,view.reach('Left'),8)
						var fit: Array=view.fit_targets(trial,shoulders,lens,hints,hull)
						var right: Transform3D=trial*view.wrist_from_handle
						var left: Transform3D=view.left_target(trial,shoulders[1])
						var wr: float=(right.origin-fit[3][0]).angle_to(right.basis*view.WRIST_FORWARD[0])
						var wl: float=(left.origin-fit[3][1]).angle_to(left.basis*view.WRIST_FORWARD[1])
						var loss: float=50*maxf(0.,.010-fit[0])+36*maxf(0.,.006-fit[1])+40*fit[2]+fit[4]*.5
						loss+=1.4*trial.basis.y.angle_to(reference.basis.y)+3.*trial.origin.distance_to(reference.origin)
						loss+=.50*trial.basis.get_rotation_quaternion().angle_to(previous.basis.get_rotation_quaternion())
						loss+=.6*maxf(0.,wr-.68)+.52*maxf(0.,wl-.75)+2.7*maxf(0.,fit[3][0].y-shoulders[0].y+.045)
						loss+=6*absf((trial*view.CLUB_TOE).y-(reference*view.CLUB_TOE).y)*(1.-smoothstep(.05,.22,p))
						if loss<best: best=loss; chosen=trial; elbow=fit[3]
		var right: Transform3D=chosen*view.wrist_from_handle
		var left: Transform3D=view.left_target(chosen,shoulders[1])
		view.arm('Right',right.origin,right.basis,elbow[0])
		view.arm('Left',left.origin,left.basis,elbow[1])
		var row := []
		for key in view.ARM_KEYS:
			var q: Quaternion=view.rig.get_bone_pose_rotation(view.ids[key])
			row.append([q.x,q.y,q.z,q.w])
		rows.append(row)
		previous=chosen
	data.address=rows
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	print('READY baked ',rows.size(),' rows to ',path)
	game.queue_free()
	await process_frame
	quit()
