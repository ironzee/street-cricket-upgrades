extends SceneTree
## Bake arm twists for the two-grip stance and run-up transition on the game rig.
## First extract the two supplied animations with extract_orthodox_anims.py.
## godot --headless --path . --script tools/player_art/bake_orthodox_address.gd
func _initialize() -> void:
	call_deferred('run')

func run() -> void:
	RenderingServer.render_loop_enabled=false
	var game: Node=load('res://scenes/main.tscn').instantiate()
	root.add_child(game)
	await process_frame
	for node in [game,game.flow,game.story,game.cam_rig,game.head_look,game.bowl,game.ui]: node.set_process(false)
	var view: Node3D=game.batter.get_meta('integrated_batter')
	view.set_process(false)
	view.orthodox_baking=true
	view.orthodox_address_t=0.0
	view.travel=0.0
	view.stride_weight=0.0
	view.last_position=Vector2.INF
	assert(view.orthodox.has('stance'))
	game.state=game.BETWEEN
	var rows := []
	for index in range(97):
		view.lift=index/96.0
		view.address(.00000000001)
		var row := []
		for key in view.ARM_KEYS:
			var q: Quaternion=view.rig.get_bone_pose_rotation(view.ids[key])
			row.append([snappedf(q.x,.00001),snappedf(q.y,.00001),snappedf(q.z,.00001),snappedf(q.w,.00001)])
		var held: Transform3D=view.handle_pose()
		var right: Vector3=view.bone("RightArm").origin
		var left: Vector3=view.bone("LeftArm").origin
		var q:=held.basis.get_rotation_quaternion()
		row.append(vector(held.origin-(right+left)*.5))
		row.append([snappedf(q.x,.00001),snappedf(q.y,.00001),snappedf(q.z,.00001),snappedf(q.w,.00001)])
		row.append(vector(view.bone("RightForeArm").origin-right))
		row.append(vector(view.bone("LeftForeArm").origin-left))
		rows.append(row)
	var output := FileAccess.open(view.ORTHODOX_GRIP_FILE,FileAccess.WRITE)
	assert(output)
	output.store_string(JSON.stringify(rows)+'\n')
	output.close()
	print('ORTHODOX address: ',rows.size(),' local arm rows')
	game.queue_free()
	await process_frame
	quit()

func vector(v: Vector3) -> Array:
	return [snappedf(v.x,.00001),snappedf(v.y,.00001),snappedf(v.z,.00001)]
