extends Node3D
## Z's original skinned bat and handle. Neither mesh nor weighting is edited.
## The invisible blade box is expressed in the asset's RightHand/handle space.
const ASSET = preload("res://character/mixamo/batter-swing-clean.glb")
const BONES := ["Hips", "Spine1", "Head", "LeftArm", "RightArm", "LeftShoulder", "RightShoulder", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]
const BLADE_CENTER := Vector3(-.00108, .35269, -.07257)
const BLADE_HALF := Vector3(.04060, .17795, .02480)
const BLADE_TILT := -.2051
const CLIP_CONTACT := 1.395
const CLIP_FINISH := 1.83
const CLOCK_CONTACT := .30
const CLUB_TOE := Vector3(0,.526,-.114)
const LEFT_GRIP := Vector3(0,.035,-.004)
var actor: Node3D
var scene: Node3D
var rig: Skeleton3D
var swing: AnimationPlayer
var original_anim: AnimationPlayer
var clip: StringName
var ids: Dictionary = {}
var rest: Dictionary = {}
var handle_from_wrist: Transform3D
var lift := 0.0
var model_scale := 1.0
var following := false
var address_rotations: Array[Quaternion] = []
var address_hip := Vector3.ZERO
var last_time := -1.0
var last_guide := Vector3.INF
var last_position := Vector2.INF
var travel := 0.0
var stride_weight := 0.0
var left_error := 0.0

static func requested() -> bool:
	if "--classic-batter" in OS.get_cmdline_user_args(): return false
	if OS.has_feature("web"):
		return not bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('batter') === 'classic'"))
	return true

static func attach(k: Node3D) -> bool:
	if not k.has_meta("teen") or not requested(): return false
	var driver := Node3D.new()
	driver.set_script(load("res://scripts/integrated_batter.gd"))
	driver.name = "IntegratedBatter"
	k.add_child(driver)
	if not driver.setup(k):
		driver.queue_free()
		return false
	k.set_meta("integrated_batter", driver)
	return true

func setup(k: Node3D) -> bool:
	actor = k
	original_anim = k.get_meta("anim")
	scene = ASSET.instantiate()
	add_child(scene)
	rig = scene.find_children("*", "Skeleton3D", true, false)[0]
	swing = scene.find_children("*", "AnimationPlayer", true, false)[0]
	clip = swing.get_animation_list()[0]
	swing.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var handle := scene.find_child("handle_core", true, false) as Node3D
	if not handle: return false
	handle_from_wrist = handle.transform
	for bone in BONES:
		var i := rig.find_bone("mixamorig" + bone)
		if i < 0: return false
		ids[bone] = i
		rest[bone] = rig.get_bone_global_rest(i)
	var old: Node3D = k.get_meta("model")
	model_scale = old.scale.y * 1.98
	scene.scale = Vector3.ONE * model_scale
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.skin: mi.custom_aabb = AABB(Vector3(-.95,-.3,-.95),Vector3(1.9,1.9,1.9))
	old.hide()
	process_priority = 80
	return true

func bone(key: String) -> Transform3D:
	return rig.get_bone_global_pose(ids[key])

func global_rotation(key: String, b: Basis) -> void:
	var i: int = ids[key]
	var p := rig.get_bone_parent(i)
	var parent := rig.get_bone_global_pose(p).basis if p >= 0 else Basis.IDENTITY
	rig.set_bone_pose_rotation(i, (parent.inverse() * b).orthonormalized().get_rotation_quaternion())

func set_origin(key: String, target: Vector3) -> void:
	var i: int = ids[key]
	var p := rig.get_bone_parent(i)
	var parent := rig.get_bone_global_pose(p) if p >= 0 else Transform3D.IDENTITY
	rig.set_bone_pose_position(i, parent.affine_inverse() * target)

func aim_bone(key: String, child: String, target: Vector3) -> void:
	var a := bone(key)
	var direction := (bone(child).origin - a.origin).normalized()
	if direction.length_squared() > .5 and target.length_squared() > .0000001:
		global_rotation(key, Basis(Quaternion(direction, target.normalized())) * a.basis)

func fit_chain(upper: String, mid: String, lower: String, target: Vector3, turn: Basis, hint: Vector3) -> void:
	var shoulder := bone(upper).origin
	var elbow := bone(mid).origin
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(bone(lower).origin)
	var d := target-shoulder
	if d.length_squared() < .00000001: return
	var along := d.normalized()
	var reach := clampf(d.length(), absf(a-b)+.002, a+b-.001)
	var base := (a*a+reach*reach-b*b)/(2*reach)
	var pole := hint-shoulder
	var bend := (pole-along*pole.dot(along)).normalized()
	if bend.length_squared() < .5: bend = (Vector3.DOWN-along*along.dot(Vector3.DOWN)).normalized()
	var corner := shoulder+along*base+bend*sqrt(maxf(0,a*a-base*base))
	aim_bone(upper,mid,corner-shoulder)
	aim_bone(mid,lower,shoulder+along*reach-bone(mid).origin)
	global_rotation(lower,turn)

func arm(side: String, wrist: Vector3, turn: Basis, pole: Vector3) -> void:
	fit_chain(side+"Arm",side+"ForeArm",side+"Hand",wrist,turn,pole)

func basis_y(axis: Vector3, face: Vector3) -> Basis:
	var y := axis.normalized()
	var x := y.cross(face).normalized()
	return Basis(x,y,x.cross(y).normalized())

func handle_pose() -> Transform3D:
	return bone("RightHand") * handle_from_wrist

func blade() -> Transform3D:
	return rig.global_transform * handle_pose() * Transform3D(Basis(Vector3.RIGHT,BLADE_TILT),BLADE_CENTER)

func blade_hit(pose: Transform3D, center: Vector3, radius: float) -> Dictionary:
	var local := pose.affine_inverse() * center
	var point := pose * local.clamp(-BLADE_HALF,BLADE_HALF)
	var distance := point.distance_to(center)
	return {"touch": distance <= radius, "point":point,"distance":distance,"across":local.x/BLADE_HALF.x,"along":local.y/BLADE_HALF.y}

func reach(side: String) -> float:
	var middle := bone(side+"ForeArm").origin
	return middle.distance_to(bone(side+"Arm").origin)+middle.distance_to(bone(side+"Hand").origin)-.003

func rotate_shoulder(side: String, wrist: Vector3, weight: float) -> void:
	var joint := bone(side+"Shoulder")
	var axis := (bone(side+"Arm").origin-joint.origin).normalized()
	var goal := (wrist-joint.origin).normalized()
	var q := Quaternion(axis,goal)
	global_rotation(side+"Shoulder",Basis(Quaternion.IDENTITY.slerp(q,weight))*joint.basis)

func left_target(handle: Transform3D, shoulder: Vector3) -> Transform3D:
	var grip := handle * LEFT_GRIP
	var shaft := handle.basis.y.normalized()
	var ray := shoulder-grip
	var outward := (ray-shaft*ray.dot(shaft)).normalized()
	if outward.length_squared() < .5: outward=handle.basis.x
	return Transform3D(basis_y(-outward,shaft),grip+outward*.043)

func capsule(a: Vector3,b: Vector3,c: Vector3,d: Vector3,r: float) -> float:
	var points := Geometry3D.get_closest_points_between_segments(a,b,c,d)
	return points[0].distance_to(points[1])-r

func elbow_for(shoulder: Vector3,wrist: Vector3,hint: Vector3,lengths: Vector2) -> Vector3:
	var a := lengths.x
	var b := lengths.y
	var axis := (wrist-shoulder).normalized()
	var reach := clampf(shoulder.distance_to(wrist),absf(a-b)+.002,a+b-.001)
	var pole := hint-shoulder
	var bend := (pole-axis*pole.dot(axis)).normalized()
	if bend.length_squared()<.5: bend=(Vector3.DOWN-axis*axis.dot(Vector3.DOWN)).normalized()
	var along := (a*a+reach*reach-b*b)/(2*reach)
	return shoulder+axis*along+bend*sqrt(maxf(0,a*a-along*along))

func shaft_space(bat: Transform3D,a: Vector3,b: Vector3,r: float,partial := false) -> float:
	var heel := bat*Vector3(0,.18,-.037)
	var tip := bat*CLUB_TOE
	var end := bat*Vector3(0,-.060,0)
	var splice := bat*Vector3(0,.112,-.023)
	return minf(capsule(heel,tip,a,b,r+.028),capsule(end,splice,a,a.lerp(b,.66) if partial else b,r+.010))

func fit_targets(bat: Transform3D, shoulders: Array[Vector3], lengths: Array[Vector2], hints: Array[Vector3], hull: Array) -> Array:
	var elbows: Array[Vector3] = []
	var right := bat*handle_from_wrist.affine_inverse()
	var left := left_target(bat,shoulders[1])
	var wrists := [right.origin,left.origin]
	var clearance := 1.0
	for i in range(2):
		var s := shoulders[i]
		var w: Vector3 = wrists[i]
		var e := elbow_for(s,w,hints[i],lengths[i])
		var articulated := minf(shaft_space(bat,s,e,.032),shaft_space(bat,e,w,.025,true))
		if articulated < .008:
			var axis := (w-s).normalized()
			var best_e := e
			var best_cost := articulated
			for yaw in [-.95,-.61,-.32,.32,.61,.95]:
				var trial := s+Basis(axis,yaw)*(e-s)
				var space := minf(shaft_space(bat,s,trial,.032),shaft_space(bat,trial,w,.025,true))
				var cost := minf(.012,space)-absf(yaw)*.006
				if cost > best_cost:
					best_cost=cost
					best_e=trial
					articulated=space
			e=best_e
		elbows.append(e)
		clearance=minf(clearance,articulated)
	for i in range(0,hull.size(),3):
		clearance=minf(clearance,shaft_space(bat,hull[i],hull[i+1],hull[i+2]))
	var crossed := capsule(elbows[0],wrists[0],elbows[1],wrists[1],.039)
	var reach_over := maxf(0.0,shoulders[0].distance_to(wrists[0])-lengths[0].x-lengths[0].y+.002)+maxf(0.0,shoulders[1].distance_to(wrists[1])-lengths[1].x-lengths[1].y+.002)
	return [clearance,crossed,reach_over,elbows]

func couple(bat: Transform3D,rs: Vector3,ls: Vector3,rr: float,lr: float,passes: int) -> Transform3D:
	var offset := handle_from_wrist.affine_inverse().origin
	for i in range(passes):
		var d1 := bat*offset-rs
		if d1.length() > rr: bat.origin+=d1.limit_length(rr)-d1
		var d2 := left_target(bat,ls).origin-ls
		if d2.length() > lr: bat.origin+=d2.limit_length(lr)-d2
	return bat

func goal_penalty(handle: Transform3D, guide: Vector3, weight: float) -> float:
	if not guide.is_finite() or weight < .8: return 0.0
	var b := handle*Transform3D(Basis(Vector3.RIGHT,BLADE_TILT),BLADE_CENTER)
	var local := b.affine_inverse()*guide
	return maxf(0.0,(local-local.clamp(-BLADE_HALF,BLADE_HALF)).length()-.056)*1.72*weight

func grip_cost(handle: Transform3D, neutral: Transform3D, evaluation: Array, target: Vector3, guide_weight: float, ground_toe: bool) -> float:
	var toe := (handle*CLUB_TOE).y
	var d := handle.origin.distance_to(neutral.origin)
	var dr := handle.basis.get_rotation_quaternion().angle_to(neutral.basis.get_rotation_quaternion())
	return maxf(0,.004-evaluation[0])*2.8+maxf(0,.003-evaluation[1])*1.8+evaluation[2]*4.0+d*.17+dr*.018+goal_penalty(handle,target,guide_weight)+maxf(0,.003-toe)*3.0+(absf(.006-toe)*.35 if ground_toe else 0.0)

var grip_clearance := 0.0
var grip_crossing := 0.0

func fit_grip(requested: Transform3D, addressing := false, ground_toe := false, guide := Vector3.INF, steer := 0.0) -> void:
	var right_hint := bone("RightForeArm").origin
	var left_hint := bone("LeftForeArm").origin
	var body := bone("Spine1").basis.orthonormalized()
	if addressing:
		right_hint = bone("RightArm").origin+body*Vector3(-.11,-.30,.12)
		left_hint = bone("LeftArm").origin+body*Vector3(.12,-.28,.13)
	var handle := requested
	rotate_shoulder("Right",(handle*handle_from_wrist.affine_inverse()).origin,.20)
	rotate_shoulder("Left",handle*LEFT_GRIP,.42 if ground_toe else .57)
	var rs := bone("RightArm").origin
	var ls := bone("LeftArm").origin
	var rr := reach("Right")
	var lr := reach("Left")
	var wrist_adjust := handle_from_wrist.affine_inverse()
	var target_rig := rig.global_transform.affine_inverse() * guide if guide.is_finite() else Vector3.INF
	for pass_i in range(12 if target_rig.is_finite() and steer > 0.0 else 6):
		if target_rig.is_finite() and steer > 0.0:
			var normal := (rig.global_basis*handle.basis.z).normalized()
			if normal.dot(Vector3.FORWARD) < 0.0: normal=-normal
			var offset_contact := target_rig-rig.global_basis.inverse()*normal*.170
			var neutral := (requested.basis*BLADE_CENTER).normalized()
			var point := offset_contact-handle.origin
			var intent := Basis(Quaternion(neutral,point.normalized()))*requested.basis
			handle.basis = requested.basis.slerp(intent,steer).orthonormalized()
			var proposed := offset_contact-handle.basis*BLADE_CENTER
			handle.origin = handle.origin.lerp(proposed,.64*steer)
		var right: Transform3D = handle*wrist_adjust
		var d1 := right.origin-rs
		if d1.length() > rr: handle.origin += d1.limit_length(rr)-d1
		var d2 := left_target(handle,ls).origin-ls
		if d2.length() > lr: handle.origin += d2.limit_length(lr)-d2
	var shoulders: Array[Vector3] = [rs,ls]
	var lengths: Array[Vector2] = []
	var hints: Array[Vector3] = [right_hint,left_hint+body.z*.06+Vector3.DOWN*.043]
	for side in ["Right","Left"]:
		var elbow := bone(side+"ForeArm").origin
		lengths.append(Vector2(elbow.distance_to(bone(side+"Arm").origin),elbow.distance_to(bone(side+"Hand").origin)))
	var torso := bone("Spine1").origin
	var head := bone("Head").origin
	var hull := [bone("Hips").origin,torso,.092,torso,torso+Vector3.UP*.065,.096,head,head+Vector3.UP*.074,.083]
	for side in ["Left","Right"]:
		hull.append_array([bone(side+"UpLeg").origin,bone(side+"Leg").origin,.057,bone(side+"Leg").origin,bone(side+"Foot").origin,.052])
	var neutral_handle := handle
	var evaluated := fit_targets(handle,shoulders,lengths,hints,hull)
	var cost := grip_cost(handle,neutral_handle,evaluated,target_rig,steer,ground_toe)
	if cost > .0003:
		var axes := [Vector3.UP,body.z.normalized(),body.x.normalized()]
		for step: float in [.24,.18,.13,.09,.060,.038,.023,.012]:
			var start := handle
			var pivot := CLUB_TOE if ground_toe else (BLADE_CENTER if steer>.75 else LEFT_GRIP)
			for i in range(12):
				var v := 1.0 if i%2==0 else -1.0
				var trial := start
				if i<6:
					trial.basis=Basis(axes[i/2],step*v)*start.basis
					trial.origin=start*pivot-trial.basis*pivot
				else:
					trial.origin+=axes[(i-6)/2]*(step*.27*v)
				trial=couple(trial,rs,ls,rr,lr,5)
				var result := fit_targets(trial,shoulders,lengths,hints,hull)
				var candidate_cost := grip_cost(trial,neutral_handle,result,target_rig,steer,ground_toe)
				if candidate_cost < cost:
					cost=candidate_cost
					handle=trial
					evaluated=result
			if cost < .00015: break
	if minf(evaluated[0],evaluated[1]) < -.0008 or evaluated[2] > .002:
		var start := handle
		var anchor := start*LEFT_GRIP
		for axis in [Vector3.UP,body.x.normalized(),body.z.normalized()]:
			for angle in [-.42,-.25,-.12,.12,.25,.42]:
				for step in [-.042,0.0,.042]:
					var basis := Basis(axis,angle)*start.basis
					var trial := Transform3D(basis,anchor+body.z*step-basis*LEFT_GRIP)
					trial=couple(trial,rs,ls,rr,lr,8)
					var result := fit_targets(trial,shoulders,lengths,hints,hull)
					var candidate := grip_cost(trial,neutral_handle,result,target_rig,steer,ground_toe)
					if candidate < cost:
						cost=candidate
						handle=trial
						evaluated=result
	var final_right: Transform3D = handle*wrist_adjust
	var elbows: Array = evaluated[3]
	arm("Right",final_right.origin,final_right.basis,elbows[0])
	var left := left_target(handle_pose(),ls)
	arm("Left",left.origin,left.basis,elbows[1])
	left_error = bone("LeftHand").origin.distance_to(left.origin)
	grip_clearance=evaluated[0]
	grip_crossing=evaluated[1]

func ground() -> void:
	var bottom := 1.0
	for key in ["LeftFoot","RightFoot","LeftToeBase","RightToeBase"]:
		bottom = minf(bottom,bone(key).origin.y-(rest[key] as Transform3D).origin.y)
	var hip := bone("Hips").origin
	set_origin("Hips",hip-Vector3.UP*bottom)

func address(dt: float) -> void:
	following = false
	last_time = -1
	last_guide = Vector3.INF
	rig.reset_bone_poses()
	var game := actor.get_parent()
	var desired := 0.0
	if game.get("batter") == actor:
		if game.bowl.active:
			desired = smoothstep(.12,.70,game.bowl.t/maxf(.1,float(game.bowl.bstyle.get("dur",1.0)))) if game.bowl.phase == "run" else 1.0
		elif game.state == game.BOWL_RUNUP:
			desired = smoothstep(.45,.92,game.runup_t/maxf(.1,float(game.bstyle.get("dur",1.0))))
		elif game.state in [game.BOWL_ARM,game.FLIGHT]: desired = 1.0
	lift = move_toward(lift,desired,dt*4.6) if dt>0 else desired
	var yaw := Basis(Vector3.UP,-1.46)
	var hip := (rest["Hips"] as Transform3D).origin-Vector3.UP*.084
	set_origin("Hips",hip)
	global_rotation("Hips",yaw*Basis(Vector3.RIGHT,.10))
	global_rotation("Spine1",yaw*Basis(Vector3.RIGHT,lerpf(.25,.17,lift)))
	global_rotation("Head",Basis.IDENTITY)
	var root_ground := Vector2(actor.global_position.x,actor.global_position.z)
	var delta := root_ground-last_position if last_position.is_finite() else Vector2.ZERO
	last_position = root_ground
	var magnitude := delta.length()
	var speed := magnitude/maxf(dt,.001)
	if dt > 0.0:
		stride_weight = move_toward(stride_weight,smoothstep(.12,3.0,speed),dt*8.0)
		travel = fposmod(travel+magnitude/.76,1.0)
	var dir := (rig.global_basis.inverse()*Vector3(delta.x,0,delta.y)).normalized() if magnitude>.0001 else yaw.x
	for s in ["Left","Right"]:
		var sign_side := 1.0 if s=="Left" else -1.0
		var foot_rest: Transform3D = rest[s+"Foot"]
		var target := yaw*Vector3(sign_side*.101,0,.014*sign_side)
		target.y = foot_rest.origin.y
		var phase := travel*TAU+(0.0 if s=="Left" else PI)
		target += dir*cos(phase)*.084*stride_weight + Vector3.UP*maxf(0.0,sin(phase))*.040*stride_weight
		fit_chain(s+"UpLeg",s+"Leg",s+"Foot",target,yaw*foot_rest.basis,hip+yaw*Vector3(sign_side*.10,-.21,.26))
	var bat_down := basis_y(yaw*Vector3(-.15,-.98,.07),yaw.z)
	var bat_up := basis_y(yaw*Vector3(-.83,.55,.03),yaw.z)
	var turn := bat_down.slerp(bat_up,lift).orthonormalized()
	var toe := yaw * Vector3(-.099,.006,.154)
	var target_handle := (toe-bat_down*CLUB_TOE).lerp(yaw*Vector3(-.020,.602,.122),lift)
	fit_grip(Transform3D(turn,target_handle),true,lift < .04)
	rig.force_update_all_bone_transforms()

func sample(t: float, guide := Vector3.INF) -> Transform3D:
	if is_equal_approx(last_time,t) and last_guide == guide: return blade()
	last_time = t
	last_guide = guide
	if not following:
		address_rotations.clear()
		for i in range(rig.get_bone_count()): address_rotations.append(rig.get_bone_pose_rotation(i))
		address_hip = bone("Hips").origin
		swing.play(clip,0.0,0.0)
		swing.advance(0.0)
		following = true
	var clip_t := lerpf(.43,1.12,t/.20) if t < .20 else (lerpf(1.12,CLIP_CONTACT,(t-.20)/.10) if t<CLOCK_CONTACT else lerpf(CLIP_CONTACT,CLIP_FINISH,clampf((t-CLOCK_CONTACT)/.40,0,1)))
	swing.seek(clip_t,true)
	var h := bone("Hips").origin
	set_origin("Hips",Vector3(clampf(h.x,-.06,.06)*.38,h.y,clampf(h.z,-.11,.10)*.42))
	if t < .078:
		var blend := smoothstep(0.0,.078,t)
		for i in range(rig.get_bone_count()):
			rig.set_bone_pose_rotation(i,address_rotations[i].slerp(rig.get_bone_pose_rotation(i),blend))
		set_origin("Hips",address_hip.lerp(bone("Hips").origin,blend))
	ground()
	var weight := smoothstep(.18,.285,t)*(1.0-smoothstep(.32,.55,t))
	fit_grip(handle_pose(),false,false,guide,weight)
	rig.force_update_all_bone_transforms()
	return blade()

func _process(dt: float) -> void:
	var game := actor.get_parent()
	if not actor.is_visible_in_tree(): return
	if game.get("batter") == actor and not game.locked_shot.is_empty() and game.state in [game.FLIGHT,game.HITBALL] and original_anim.current_animation == game.locked_shot.clip:
		sample(original_anim.current_animation_position,game.locked_shot.get("new_bat_target",Vector3.INF))
	else:
		address(dt)
