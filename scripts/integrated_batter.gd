extends Node3D
## Original rigid bat and handle on the game-only sleeve-weight variant.
## The invisible blade box is expressed in the asset's RightHand/handle space.
const ASSET = preload("res://character/mixamo/batter-swing-game-sleeve.glb")
const PAD_ALBEDO = preload("res://character/materials/integrated_batter_white_pads.png")
const BONES := ["Hips", "Spine", "Spine1", "Spine2", "Head", "LeftArm", "RightArm", "LeftShoulder", "RightShoulder", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]
const BLADE_CENTER := Vector3(-.00108, .35269, -.07257)
const BLADE_HALF := Vector3(.04060, .17795, .02480)
const BLADE_TILT := -.2051
const CLIP_CONTACT := 1.395
const CLIP_FINISH := 1.83
const CLOCK_CONTACT := .30
const CLUB_TOE := Vector3(0,.526,-.114)
const WRIST_FORWARD := [Vector3(.712,-.683,.163),Vector3(.076,.993,.085)]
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
var wrist_from_handle: Transform3D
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
var arm_quality := Vector4.ZERO
var address_cache := {}
var bake_active := false
var bake_ref := Transform3D.IDENTITY
var bake_ref_valid := false
var address_track: Array = []
var swing_track: Array = []
static var poses: Dictionary = {}
static var orthodox: Dictionary = {}
static var cricket_bank: Dictionary = {}
static var cricket_paths: Dictionary = {}
const CRICKET_PATH_FILE := "res://character/materials/cricket_grip_track.json"
const CRICKET_BANK_FILE := "res://character/materials/cricket_motion_bank.json"
const ORTHODOX_FILE := "res://character/materials/orthodox_v2_motion.json"
const MOTION_STRIDE := 104 # 52 little-endian signed samples per frame
const MOTION_UNITS := 8192.0
var orthodox_address_t := 0.0
var orthodox_phase := 0.0
var orthodox_mix := 0.0
var orthodox_data := PackedByteArray()
var orthodox_elbow_left := Vector3.ZERO
var orthodox_elbow_right := Vector3.ZERO
var orthodox_address_track: Array = []
var orthodox_baking := false
var orthodox_guard := false
var orthodox_preceding := Transform3D.IDENTITY
var orthodox_has_preceding := false
const ORTHODOX_GRIP_FILE := "res://character/materials/orthodox_v2_address.json"
static var orthodox_grips: Array = []
const ARM_KEYS := ["RightArm","RightForeArm","RightHand","LeftArm","LeftForeArm","LeftHand"]
## Address: 49 lift samples of local ARM_KEYS rotations. Swing: 85 rig-local handle poses at 120 Hz.
## Both tables store quaternions in x, y, z, w order.
const POSE_FILE := "res://character/materials/integrated_batter_pose_track.json"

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
	wrist_from_handle = handle_from_wrist.affine_inverse()
	for bone in BONES:
		var i := rig.find_bone("mixamorig" + bone)
		if i < 0: return false
		ids[bone] = i
		rest[bone] = rig.get_bone_global_rest(i)
	var old: Node3D = k.get_meta("model")
	model_scale = old.scale.y * 1.98
	scene.scale = Vector3.ONE * model_scale
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.skin:
			mi.custom_aabb = AABB(Vector3(-.95,-.3,-.95),Vector3(1.9,1.9,1.9))
			var material := mi.get_active_material(0).duplicate() as StandardMaterial3D
			material.albedo_texture = PAD_ALBEDO
			mi.set_surface_override_material(0,material)
	old.hide()
	if poses.is_empty() and FileAccess.file_exists(POSE_FILE):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(POSE_FILE))
		if data is Dictionary: poses=data
	if orthodox.is_empty() and FileAccess.file_exists(ORTHODOX_FILE):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORTHODOX_FILE))
		if data is Dictionary and data.get("rate") == 60 and data.get("stride") == 52 and data.get("units") == int(MOTION_UNITS):
			for key in ["stance", "drive"]:
				var bytes := Marshalls.base64_to_raw(data[key].data)
				if bytes.size() == int(data[key].samples)*MOTION_STRIDE:
					orthodox[key]=bytes
	if orthodox_grips.is_empty() and FileAccess.file_exists(ORTHODOX_GRIP_FILE):
		var baked: Variant=JSON.parse_string(FileAccess.get_file_as_string(ORTHODOX_GRIP_FILE))
		if baked is Array and baked.size()==97 and baked[0] is Array and baked[0].size()==10: orthodox_grips=baked
	if cricket_bank.is_empty() and FileAccess.file_exists(CRICKET_BANK_FILE):
		var bank: Variant = JSON.parse_string(FileAccess.get_file_as_string(CRICKET_BANK_FILE))
		if bank is Dictionary and bank.get("rate") == 60 and bank.get("stride") == 52 and bank.get("units") == int(MOTION_UNITS):
			for key in bank.clips:
				var entry: Dictionary = bank.clips[key]
				var size := int(entry.samples)*MOTION_STRIDE
				var raw := Marshalls.base64_to_raw(entry.data).decompress(size,FileAccess.COMPRESSION_DEFLATE)
				if raw.size() == size:
					cricket_bank[key] = raw
	if cricket_paths.is_empty() and FileAccess.file_exists(CRICKET_PATH_FILE):
		var clean: Variant=JSON.parse_string(FileAccess.get_file_as_string(CRICKET_PATH_FILE))
		if clean is Dictionary and clean.get("rate")==240 and clean.get("units")==10000:
			for key in clean.clips:
				var entry: Dictionary=clean.clips[key]
				var size := int(entry.samples)*26
				var raw := Marshalls.base64_to_raw(entry.data).decompress(size,FileAccess.COMPRESSION_DEFLATE)
				if raw.size()==size: cricket_paths[key]=[raw,vector_row(entry.guide)]
	orthodox_address_track=orthodox_grips
	address_track=poses.get("address",[])
	swing_track=poses.get("swing",[])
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

func arm(side: String, wrist: Vector3, turn: Basis, elbow: Vector3) -> void:
	var upper := side+"Arm"
	var lower := side+"ForeArm"
	var hand := side+"Hand"
	var s := bone(upper).origin
	var old_u := (bone(lower).origin-s).normalized()
	var old_l := (bone(hand).origin-bone(lower).origin).normalized()
	var new_u := (elbow-s).normalized()
	var new_l := (wrist-elbow).normalized()
	var old_plane := old_u.cross(old_l).normalized()
	var new_plane := new_u.cross(new_l).normalized()
	# Begin with the source animation's bend plane. Retarget only rotation;
	# rest lengths and bind weights never change.
	var u := Basis(Quaternion(old_u,new_u))
	var l := Basis(Quaternion(old_l,new_l))
	var ua := clampf((u*old_plane).signed_angle_to(new_plane,new_u),-.60,.60)
	var la := clampf((l*old_plane).signed_angle_to(new_plane,new_l),-.60,.60)
	var authored_u := Basis(new_u,ua)*u*bone(upper).basis
	var authored_l := Basis(new_l,la)*l*bone(lower).basis
	var upper_bind: Basis = rest[upper].basis
	var lower_bind: Basis = rest[lower].basis
	var hand_bind: Basis = rest[hand].basis
	var shoulder_bind: Basis = rest[side+"Shoulder"].basis
	var q0 := (bone(side+"Shoulder").basis*shoulder_bind.inverse()).get_rotation_quaternion()
	var q3 := (turn*hand_bind.inverse()).get_rotation_quaternion()
	var ru := (authored_u*upper_bind.inverse()).get_rotation_quaternion()
	var rl := (authored_l*lower_bind.inverse()).get_rotation_quaternion()
	var best_u := ru
	var best_l := rl
	# A large twist between neighboring bones pinches linear skinning at the
	# sleeve and elbow. Keep the chain rotations as close together as the
	# chosen joint positions and the locked wrist allow.
	for step: float in [.60,.30,.15,.075]:
		var u0 := best_u
		var l0 := best_l
		var best := skin_turn_cost(q0,best_u,best_l,q3,ru,rl)
		for du: float in [-step,0.,step]:
			for dl: float in [-step,0.,step]:
				var qu := Quaternion(new_u,du)*u0
				var ql := Quaternion(new_l,dl)*l0
				var cost := skin_turn_cost(q0,qu,ql,q3,ru,rl)
				if cost < best:
					best=cost
					best_u=qu
					best_l=ql
	global_rotation(upper,Basis(best_u)*upper_bind)
	global_rotation(lower,Basis(best_l)*lower_bind)
	global_rotation(hand,turn)

func skin_turn_cost(q0: Quaternion, qu: Quaternion, ql: Quaternion, q3: Quaternion, ru: Quaternion, rl: Quaternion) -> float:
	var a := q0.angle_to(qu)
	var b := qu.angle_to(ql)
	var c := ql.angle_to(q3)
	return a*a*.90+b*b*1.38+c*c*.76+(qu.angle_to(ru)+ql.angle_to(rl))*.16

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
	var upper := middle.distance_to(bone(side+"Arm").origin)
	var lower := middle.distance_to(bone(side+"Hand").origin)
	return sqrt(upper*upper+lower*lower-2.*upper*lower*cos(deg_to_rad(153.)))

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

func angle_at(a: Vector3, b: Vector3, c: Vector3) -> float:
	return (a-b).angle_to(c-b)

func arm_cost(s: Vector3, e: Vector3, w: Transform3D, hint: Vector3, arm_i: int) -> float:
	var bend := angle_at(s,e,w.origin)
	var hinge := (w.origin-e).normalized().angle_to(w.basis*WRIST_FORWARD[arm_i])
	var base := (maxf(0.,.99-bend)+maxf(0.,bend-2.40))*.22+maxf(0.,hinge-.68)*.17+maxf(0.,hinge-1.22)*.42+e.distance_to(hint)*.15
	if not shot_shape.is_empty(): base+=maxf(0.,.94-bend)*.9+maxf(0.,hinge-1.01)*.81+maxf(0.,bend-2.57)*.72
	return base

# Reuse the four transformed bat endpoints for the entire candidate. The
# wrist reach tests need only a point, not the two-axis grip orientation.
func left_wrist(handle: Transform3D, shoulder: Vector3) -> Vector3:
	var grip := handle * LEFT_GRIP
	var shaft := handle.basis.y.normalized()
	var ray := shoulder-grip
	var outward := (ray-shaft*ray.dot(shaft)).normalized()
	if outward.length_squared() < .5: outward=handle.basis.x
	return grip+outward*.043

func fixed_shaft_space(heel: Vector3, tip: Vector3, end: Vector3, splice: Vector3, a: Vector3, b: Vector3, r: float, partial := false) -> float:
	return minf(capsule(heel,tip,a,b,r+.028),capsule(end,splice,a,a.lerp(b,.66) if partial else b,r+.010))

const ELBOW_NARROW := [-.52,-.26,.26,.52]
const ELBOW_WIDE := [-1.25,-.93,-.63,-.34,-.16,.16,.34,.63,.93,1.25]

func fit_targets(bat: Transform3D, shoulders: Array[Vector3], lengths: Array[Vector2], hints: Array[Vector3], hull: Array, budget := INF) -> Array:
	var elbows: Array[Vector3] = []
	var right := bat*wrist_from_handle
	var left := left_target(bat,shoulders[1])
	var wrists: Array[Transform3D] = [right,left]
	var heel := bat*Vector3(0,.18,-.037)
	var tip := bat*CLUB_TOE
	var end := bat*Vector3(0,-.060,0)
	var splice := bat*Vector3(0,.112,-.023)
	var clearance := 1.0
	# Body clearance can rule out expensive elbow searches on this candidate.
	for i in range(0,hull.size(),3):
		clearance=minf(clearance,fixed_shaft_space(heel,tip,end,splice,hull[i],hull[i+1],hull[i+2]))
		if shaft_penalty(clearance) > budget:
			return []
	var pose_cost := 0.0
	for i in range(2):
		var s := shoulders[i]
		var w := wrists[i].origin
		var e := elbow_for(s,w,hints[i],lengths[i])
		var articulated := minf(fixed_shaft_space(heel,tip,end,splice,s,e,.032),fixed_shaft_space(heel,tip,end,splice,e,w,.025,true))
		var axis := (w-s).normalized()
		var corner := e
		var natural_cost := arm_cost(s,e,wrists[i],hints[i],i)
		var arm_clearance_cost := 135.0 if fitting_cricket_path else (24.0 if not shot_shape.is_empty() and last_time>.38 else 9.0)
		var best_cost := natural_cost+maxf(0.,.008-articulated)*arm_clearance_cost
		var angles: Array = [-1.86,-1.60,-1.39,-1.19,-1.00,-.82,-.65,-.50,-.36,-.23,-.11,.11,.23,.36,.50,.65,.82,1.00,1.19,1.39,1.60,1.86] if fitting_cricket_path and articulated<.014 else (ELBOW_WIDE if articulated < .009 else (ELBOW_NARROW if best_cost > .003 else []))
		for yaw: float in angles:
			var trial := s+Basis(axis,yaw)*(corner-s)
			var trial_cost := arm_cost(s,trial,wrists[i],hints[i],i)
			var yaw_cost := absf(yaw)*.006
			# A nonnegative clearance penalty cannot make this elbow cheaper.
			if trial_cost+yaw_cost >= best_cost:
				continue
			var space := minf(fixed_shaft_space(heel,tip,end,splice,s,trial,.032),fixed_shaft_space(heel,tip,end,splice,trial,w,.025,true))
			var cost := trial_cost+maxf(0.,.008-space)*arm_clearance_cost+yaw_cost
			if cost < best_cost:
				best_cost=cost
				natural_cost=trial_cost
				e=trial
				articulated=space
		elbows.append(e)
		pose_cost+=natural_cost
		clearance=minf(clearance,articulated)
		if shaft_penalty(clearance)+pose_cost > budget:
			return []
	var crossed := capsule(elbows[0],right.origin,elbows[1],left.origin,.039)
	var reach_over := maxf(0.0,shoulders[0].distance_to(right.origin)-lengths[0].x-lengths[0].y+.002)+maxf(0.0,shoulders[1].distance_to(left.origin)-lengths[1].x-lengths[1].y+.002)
	if path_correction:
		reach_over+=maxf(0.,absf(lengths[0].x-lengths[0].y)+.004-shoulders[0].distance_to(right.origin))+maxf(0.,absf(lengths[1].x-lengths[1].y)+.004-shoulders[1].distance_to(left.origin))
	return [clearance,crossed,reach_over,elbows,pose_cost]

func couple(bat: Transform3D,rs: Vector3,ls: Vector3,rr: float,lr: float,passes: int) -> Transform3D:
	var offset := wrist_from_handle.origin
	for i in range(passes):
		var d1 := bat*offset-rs
		if d1.length() > rr: bat.origin+=d1.limit_length(rr)-d1
		var d2 := left_wrist(bat,ls)-ls
		if d2.length() > lr: bat.origin+=d2.limit_length(lr)-d2
	return bat

# The exact two-hand fit must stay away from full extension and from
# folding a wrist inside the difference between the two arm-bone lengths.
func correct_coupled_distance(bat: Transform3D, shoulders: Array[Vector3], lengths: Array[Vector2], max_r: Vector2) -> Transform3D:
	var min_r := Vector2(absf(lengths[0].x-lengths[0].y),absf(lengths[1].x-lengths[1].y))+Vector2(.011,.011)
	for i in range(12):
		var right := bat*wrist_from_handle.origin-shoulders[0]
		var left := left_wrist(bat,shoulders[1])-shoulders[1]
		var error_right := clampf(right.length(),min_r.x,max_r.x)-right.length()
		var error_left := clampf(left.length(),min_r.y,max_r.y)-left.length()
		if absf(error_right)+absf(error_left)<.0001: break
		bat.origin+=right.normalized()*error_right
		left=left_wrist(bat,shoulders[1])-shoulders[1]
		bat.origin+=left.normalized()*(clampf(left.length(),min_r.y,max_r.y)-left.length())
	return bat

func goal_penalty(handle: Transform3D, guide: Vector3, weight: float) -> float:
	if not guide.is_finite() or (weight < .8 and shot_shape.is_empty()): return 0.0
	var b := handle*Transform3D(Basis(Vector3.RIGHT,BLADE_TILT),BLADE_CENTER)
	var local := b.affine_inverse()*guide
	var distance := (local-local.clamp(-BLADE_HALF,BLADE_HALF)).length()
	if not shot_shape.is_empty(): return maxf(0.,distance-.025)*27.0*weight
	return maxf(0.0,distance-.035)*5.5*weight

var fit_front := Vector3.ZERO
var fit_chest := Vector3.ZERO
var fit_left_shoulder := Vector3.ZERO
var fit_front_load := 0.0

func grip_base_cost(handle: Transform3D, neutral: Transform3D, target: Vector3, guide_weight: float, ground_toe: bool) -> float:
	var toe := (handle*CLUB_TOE).y
	var d := handle.origin.distance_to(neutral.origin)
	var dr := handle.basis.get_rotation_quaternion().angle_to(neutral.basis.get_rotation_quaternion())
	var continuity := 0.0
	if orthodox_baking and orthodox_guard and orthodox_has_preceding:
		var prior_angle := orthodox_preceding.basis.get_rotation_quaternion().angle_to(handle.basis.get_rotation_quaternion())
		continuity+=maxf(0.0,prior_angle-.04)*9.5+orthodox_preceding.origin.distance_to(handle.origin)*20.0
	if bake_ref_valid:
		var angle := bake_ref.basis.get_rotation_quaternion().angle_to(handle.basis.get_rotation_quaternion())
		var limit := 1.18 if last_time < 0.0 else 2.15
		continuity=angle*.18+maxf(0.,angle-.14)*(limit if bake_active else 1.48)+bake_ref.origin.distance_to(handle.origin)*(.80 if bake_active else .38)
	if path_correction:
		continuity+=bake_ref.basis.get_rotation_quaternion().angle_to(handle.basis.get_rotation_quaternion())*6.5+bake_ref.origin.distance_to(handle.origin)*18.0
	if bake_active:
		continuity+=handle.basis.y.angle_to(neutral.basis.y)*(2.75 if last_time<0.0 and bake_ref_valid else .13)
	if fit_front_load > 0.0:
		var right := handle*wrist_from_handle.origin
		var left := left_wrist(handle,fit_left_shoulder)
		continuity += (maxf(0.,.115-(right-fit_chest).dot(fit_front))+maxf(0.,.105-(left-fit_chest).dot(fit_front)))*fit_front_load
	var floor_cost := maxf(0.,.012-toe)*155.0 if orthodox_mix>0.0 and not shot_shape.is_empty() else maxf(0,.003-toe)*3.0
	return continuity+d*.25+dr*.025+goal_penalty(handle,target,guide_weight)+floor_cost+(absf(.006-toe)*7.0 if ground_toe else 0.0)

func shaft_penalty(clearance: float) -> float:
	if orthodox_guard: return maxf(0.,.015-clearance)*245.0
	return maxf(0.,(.010 if not shot_shape.is_empty() else .004)-clearance)*(215.0 if not shot_shape.is_empty() and last_time>.38 else (76.0 if not shot_shape.is_empty() else 40.0))

func grip_cost(base: float, evaluation: Array) -> float:
	if orthodox_guard:
		return base+shaft_penalty(evaluation[0])+maxf(0.0,.010-evaluation[1])*80.+evaluation[2]*85.0+evaluation[4]
	var crossing := maxf(0.,.008-evaluation[1])*57.0 if not shot_shape.is_empty() else maxf(0.,.003-evaluation[1])*13.0
	if path_correction:
		return base+maxf(0.,.010-evaluation[0])*420.+maxf(0.,.010-evaluation[1])*170.+evaluation[2]*100.+evaluation[4]*.24
	return base+shaft_penalty(evaluation[0])+crossing+evaluation[2]*4.0+evaluation[4]

var grip_clearance := 0.0
var grip_crossing := 0.0

func fit_grip(requested: Transform3D, addressing := false, ground_toe := false, guide := Vector3.INF, steer := 0.0) -> void:
	var right_hint := bone("RightForeArm").origin
	var left_hint := bone("LeftForeArm").origin
	if orthodox_mix > 0.0:
		right_hint=right_hint.lerp(bone("RightArm").origin+orthodox_elbow_right*.082,orthodox_mix)
		left_hint=left_hint.lerp(bone("LeftArm").origin+orthodox_elbow_left*.082,orthodox_mix)
	if addressing:
		# Let the elbows drop from the clip's baseball carry into the cricket address.
		right_hint.y-=.046 if ground_toe else .031
		left_hint.y-=.020
	var body := bone("Spine1").basis.orthonormalized()
	var handle := requested
	if bake_active and bake_ref_valid:
		handle=handle.interpolate_with(bake_ref,.23 if addressing else .77)
		if ground_toe: handle.origin.y+=.006-(handle*CLUB_TOE).y
	if not addressing and (bake_active or swing_track.is_empty()) and last_time>.33 and last_time<.50:
		# The arms pass in front of the chest after impact, never across it.
		handle.origin+=body.z*.083*smoothstep(.33,.374,last_time)*(1.0-smoothstep(.398,.50,last_time))
	var rs := bone("RightArm").origin
	var ls := bone("LeftArm").origin
	var rr := reach("Right")-(.007 if ground_toe else 0.0)
	var lr := reach("Left")
	var wrist_adjust := wrist_from_handle
	var target_rig := rig.global_transform.affine_inverse() * guide if guide.is_finite() else Vector3.INF
	var from_corridor := not addressing and not bake_active and last_time >= 20./120. and last_time <= 34./120.
	if not addressing and not bake_active and not from_corridor:
		# Keep the follow-through on the chest side of the shoulders rather
		# than letting the legacy finish pull the handle into the crossing arms.
		if not path_correction and not shot_shape.is_empty() and shot_name != "straight_drive":
			var follow_space := smoothstep(.385,.485,last_time)*(1.0-.15*smoothstep(.60,.70,last_time))
			handle.origin+=body.z*(.25*follow_space)+Vector3.UP*(.016*follow_space)
		var lead_space := smoothstep(.205,.228,last_time)*(1.0-smoothstep(.237,.269,last_time))
		handle.origin+=body.z*.055*lead_space
	for pass_i in range(12 if target_rig.is_finite() and steer > 0.0 else 6):
		if target_rig.is_finite() and steer > 0.0 and shot_shape.is_empty() and (not from_corridor or steer > .85):
			# Present the blade in front of the incoming delivery. A fixed approach
			# plane avoids a 180-degree wrist flip when the blade normal changes sign.
			var normal := (rig.global_basis*requested.basis.z).normalized()
			# Choose the incoming-facing hemisphere once from the authored pose.
			if normal.dot(Vector3.FORWARD)<0.0: normal=-normal
			var approach := (Vector3.FORWARD+normal*.68).normalized()
			var offset_contact := target_rig-rig.global_basis.inverse()*approach*.137
			var neutral := (requested.basis*BLADE_CENTER).normalized()
			var point := offset_contact-handle.origin
			var intent := Basis(Quaternion(neutral,point.normalized()))*requested.basis
			handle.basis = requested.basis.slerp(intent,steer).orthonormalized()
			var proposed := offset_contact-handle.basis*BLADE_CENTER
			handle.origin = handle.origin.lerp(proposed,.64*steer)
		var right: Transform3D = handle*wrist_adjust
		var d1 := right.origin-rs
		if d1.length() > rr: handle.origin += d1.limit_length(rr)-d1
		var d2 := left_wrist(handle,ls)-ls
		if d2.length() > lr: handle.origin += d2.limit_length(lr)-d2
	var shoulders: Array[Vector3] = [rs,ls]
	var lengths: Array[Vector2] = []
	var hints: Array[Vector3] = [right_hint,left_hint]
	for side in ["Right","Left"]:
		var elbow := bone(side+"ForeArm").origin
		lengths.append(Vector2(elbow.distance_to(bone(side+"Arm").origin),elbow.distance_to(bone(side+"Hand").origin)))
	var torso := bone("Spine1").origin
	fit_front = Vector3(body.z.x,0,body.z.z).normalized()
	fit_chest = torso
	fit_left_shoulder = ls
	fit_front_load = 0.0 if shot_shape.is_empty() else 13.*smoothstep(.155,.229,last_time)*(1.-smoothstep(.35,.45,last_time))
	var head := bone("Head").origin
	if not addressing and last_time>.52:
		var lower_hands := .085*smoothstep(.52,.62,last_time)
		if bake_active: handle.origin-=Vector3.UP*lower_hands

	var hull := [bone("Hips").origin,torso,.095,torso,torso+Vector3.UP*.065,.099,head,head+Vector3.UP*.074,.092]
	for side in ["Left","Right"]:
		hull.append_array([bone(side+"UpLeg").origin,bone(side+"Leg").origin,.057,bone(side+"Leg").origin,bone(side+"Foot").origin,.052])
	var neutral_handle := handle if last_time>.21 and last_time<.254 else requested
	var evaluated := fit_targets(handle,shoulders,lengths,hints,hull)
	var cost := grip_cost(grip_base_cost(handle,neutral_handle,target_rig,steer,ground_toe),evaluated)
	if cost > .0003 and (not from_corridor or minf(evaluated[0],evaluated[1]) < .002 or steer > .85 or (not shot_shape.is_empty() and steer>.6)):
		var axes := [Vector3.UP,body.z.normalized(),body.x.normalized()]
		var pivot := CLUB_TOE if ground_toe else (BLADE_CENTER if steer>.75 else LEFT_GRIP)
		var start_roll := handle
		for roll: float in [-2.80,-2.30,-1.85,-1.45,-1.05,-.65,-.31,.31,.65,1.05,1.45,1.85,2.30,2.80] if bake_active or swing_track.is_empty() else [-.55,-.31,.31,.55]:
			var trial := start_roll
			trial.basis=Basis(start_roll.basis.y,roll)*start_roll.basis
			trial.origin=start_roll*pivot-trial.basis*pivot
			trial=couple(trial,rs,ls,rr,lr,6)
			var base := grip_base_cost(trial,neutral_handle,target_rig,steer,ground_toe)
			if base > cost + .0000001:
				continue
			var result := fit_targets(trial,shoulders,lengths,hints,hull,cost-base+.0000001)
			if result.is_empty():
				continue
			var candidate := grip_cost(base,result)
			if candidate < cost:
				cost=candidate
				handle=trial
				evaluated=result
		for step: float in [.24,.18,.13,.09,.060,.038,.023,.012]:
			var start := handle
			for i in range(12):
				var v := 1.0 if i%2==0 else -1.0
				var trial := start
				if i<6:
					trial.basis=Basis(axes[i/2],step*v)*start.basis
					trial.origin=start*pivot-trial.basis*pivot
				else:
					trial.origin+=axes[(i-6)/2]*(step*.27*v)
				trial=couple(trial,rs,ls,rr,lr,5)
				var base := grip_base_cost(trial,neutral_handle,target_rig,steer,ground_toe)
				if base > cost + .0000001:
					continue
				var result := fit_targets(trial,shoulders,lengths,hints,hull,cost-base+.0000001)
				if result.is_empty():
					continue
				var candidate_cost := grip_cost(base,result)
				if candidate_cost < cost:
					cost=candidate_cost
					handle=trial
					evaluated=result
			if cost < .00015: break
	if minf(evaluated[0],evaluated[1]) < .002 or evaluated[2] > .002:
		var start := handle
		var anchor := start*LEFT_GRIP
		for axis in [Vector3.UP,body.x.normalized(),body.z.normalized(),start.basis.y]:
			for angle in [-.76,-.53,-.34,-.17,.17,.34,.53,.76] if bake_active or swing_track.is_empty() else [-.43,-.24,-.12,.12,.24,.43]:
				for step in [-.090,-.052,-.025,0.0,.025,.052,.090]:
					var basis := Basis(axis,angle)*start.basis
					var trial := Transform3D(basis,anchor+body.z*step-basis*LEFT_GRIP)
					trial=couple(trial,rs,ls,rr,lr,8)
					var base := grip_base_cost(trial,neutral_handle,target_rig,steer,ground_toe)
					if base > cost + .0000001:
						continue
					var result := fit_targets(trial,shoulders,lengths,hints,hull,cost-base+.0000001)
					if result.is_empty():
						continue
					var candidate := grip_cost(base,result)
					if candidate < cost:
						cost=candidate
						handle=trial
						evaluated=result
	# If a tight contact or follow-through still crosses the envelope, look
	# beyond the pose plane before applying the small final grip correction.
	if evaluated[0] < .005 or evaluated[1] < .002:
		for step: float in [.066,.046,.026,.013]:
			var start := handle
			for direction: Vector3 in [body.x,-body.x,body.z,-body.z,Vector3.UP,Vector3.DOWN]:
				var trial := start.translated(direction*step)
				trial=couple(trial,rs,ls,rr,lr,8)
				var base := grip_base_cost(trial,neutral_handle,target_rig,steer,ground_toe)
				if base > cost + .0000001:
					continue
				var result := fit_targets(trial,shoulders,lengths,hints,hull,cost-base+.0000001)
				if result.is_empty():
					continue
				var candidate := grip_cost(base,result)
				if candidate < cost:
					cost=candidate
					handle=trial
					evaluated=result
	if evaluated[0] < .006:
		var start := handle
		for shift: float in [.038,.071,.105]:
			for turn_angle: float in [-.55,-.28,0.,.28,.55]:
				for axis: Vector3 in [start.basis.y,body.x,Vector3.UP]:
					var orientation := Basis(axis,turn_angle)*start.basis
					var trial := Transform3D(orientation,start*LEFT_GRIP+body.z*shift-orientation*LEFT_GRIP)
					trial=couple(trial,rs,ls,rr,lr,9)
					var base := grip_base_cost(trial,neutral_handle,target_rig,steer,ground_toe)
					if base > cost + .0000001:
						continue
					var result := fit_targets(trial,shoulders,lengths,hints,hull,cost-base+.0000001)
					if result.is_empty():
						continue
					var candidate := grip_cost(base,result)
					if candidate < cost:
						cost=candidate
						handle=trial
						evaluated=result
	if evaluated[0] < (.010 if orthodox_guard else (.004 if not shot_shape.is_empty() and last_time>.38 else 0.)):
		var start := handle
		# The torso corridor sometimes needs rotation and translation together.
		# Look around the current grip, preserving the clip's shoulder poses.
		var pivot := start*LEFT_GRIP
		for axis: Vector3 in [Vector3.UP,body.x,body.z,start.basis.y]:
			for turn_angle: float in [-1.15,-.75,-.40,0.,.40,.75,1.15]:
				var orientation := Basis(axis,turn_angle)*start.basis
				for shift: Vector3 in [body.z*.08,body.z*.13,body.x*.09,-body.x*.09,Vector3.UP*.09,Vector3.DOWN*.07]:
					var trial := Transform3D(orientation,pivot+shift-orientation*LEFT_GRIP)
					trial=couple(trial,rs,ls,rr,lr,10)
					var base := grip_base_cost(trial,neutral_handle,target_rig,steer,ground_toe)
					if base > cost + .0000001 and evaluated[0] >= 0.0:
						continue
					var result := fit_targets(trial,shoulders,lengths,hints,hull,INF if evaluated[0] < 0.0 else cost-base+.0000001)
					if result.is_empty():
						continue
					var candidate := grip_cost(base,result)
					if candidate < cost or (evaluated[0] < 0.0 and result[0] > .002):
						cost=candidate
						handle=trial
						evaluated=result
	if path_correction:
		var snapped := correct_coupled_distance(handle,shoulders,lengths,Vector2(rr,lr))
		var final_fit := fit_targets(snapped,shoulders,lengths,hints,hull)
		if minf(final_fit[0],final_fit[1]) > .001 and final_fit[2] < .0001:
			handle=snapped
			evaluated=final_fit
	var final_right: Transform3D = handle*wrist_adjust
	var elbows: Array = evaluated[3]
	arm("Right",final_right.origin,final_right.basis,elbows[0])
	var left := left_target(handle_pose(),ls)
	arm("Left",left.origin,left.basis,elbows[1])
	if not addressing and not path_correction:
		tuck_back_elbow(.64*smoothstep(.245,.274,last_time)*(1.0-smoothstep(.306,.355,last_time)))
	left_error = bone("LeftHand").origin.distance_to(left.origin)
	grip_clearance=evaluated[0]
	grip_crossing=evaluated[1]
	measure_arms()

# Fold the back (right) elbow inward at address. Rotate the bend plane, not
# the shoulder, and keep the wrist and the grounded toe exactly where they are.
func tuck_back_elbow(weight: float) -> void:
	if weight < .0001: return
	var wrist := bone("RightHand")
	var shoulder := bone("RightArm").origin
	var elbow := bone("RightForeArm").origin
	var axis := (wrist.origin-shoulder).normalized()
	var body_in := bone("Spine1").basis.x.normalized()
	var arm_plane := elbow-shoulder-axis*(elbow-shoulder).dot(axis)
	var inward := body_in-axis*body_in.dot(axis)
	var turn := clampf(arm_plane.signed_angle_to(inward,axis),-1.6,1.6)*weight
	var folded := shoulder+Basis(axis,turn)*(elbow-shoulder)
	var bat := handle_pose()
	if minf(shaft_space(bat,shoulder,folded,.032),shaft_space(bat,folded,wrist.origin,.025,true))>.004:
		arm("Right",wrist.origin,wrist.basis,folded)

func measure_arms() -> void:
	var qual: Array[float] = []
	for i in range(2):
		var side := "Right" if i==0 else "Left"
		var e := bone(side+"ForeArm").origin
		qual.append(rad_to_deg(angle_at(bone(side+"Arm").origin,e,bone(side+"Hand").origin)))
		qual.append(rad_to_deg((bone(side+"Hand").origin-e).angle_to(bone(side+"Hand").basis*WRIST_FORWARD[i])))
	arm_quality=Vector4(qual[0],qual[1],qual[2],qual[3])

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
	shot_anim = null
	shot_shape = []
	orthodox_mix = 0.0
	var game := actor.get_parent()
	var desired := 0.0
	if game.get("batter") == actor:
		if game.bowl.active:
			desired = smoothstep(.12,.70,game.bowl.t/maxf(.1,float(game.bowl.bstyle.get("dur",1.0)))) if game.bowl.phase == "run" else 1.0
		elif game.state == game.BOWL_RUNUP:
			desired = smoothstep(.45,.92,game.runup_t/maxf(.1,float(game.bstyle.get("dur",1.0))))
		elif game.state in [game.BOWL_ARM,game.FLIGHT]: desired = 1.0
	lift = move_toward(lift,desired,dt*4.6) if dt>0 else desired
	var pose_lift := lift if address_track.size()==49 else float(roundi(lift*48.))/48.
	# The supplied clip begins in a bend at both elbows. Retain its upper-body
	# rotations and skin roll as the reference, then author the cricket address.
	rig.reset_bone_poses()
	swing.play(clip,0.0,0.0)
	swing.seek(lerpf(.46,.62,pose_lift),true)
	var yaw := Basis(Vector3.UP,-1.46)
	var hip := (rest["Hips"] as Transform3D).origin-Vector3.UP*lerpf(.111,.084,pose_lift)
	set_origin("Hips",hip)
	global_rotation("Hips",yaw*Basis(Vector3.RIGHT,.10))
	global_rotation("Spine1",yaw*Basis(Vector3.RIGHT,lerpf(.25,.17,pose_lift)))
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
	var sweep := lerpf(.15,2.47,pose_lift)
	var turn := basis_y(yaw*Vector3(-sin(sweep),-cos(sweep),lerpf(.07,.14,pose_lift)),yaw.z)
	turn=Basis(turn.y,-.60*smoothstep(.10,1.0,pose_lift))*turn
	var toe := yaw * Vector3(-.104,.006,.147)
	var target_handle := (toe-bat_down*CLUB_TOE).lerp(yaw*Vector3(-.079,.557,.155),pose_lift)
	if orthodox.has("stance") and not bake_active and pose_lift < 1.0:
		orthodox_address_t=fposmod(orthodox_address_t+dt,1.8)
		orthodox_track("stance",orthodox_address_t)
		var weight := 1.0-smoothstep(.08,.98,pose_lift)
		orthodox_body(weight,stride_weight)
		var stance_handle := orthodox_handle()
		stance_handle.origin.y += maxf(0.0,.012-(stance_handle*CLUB_TOE).y)
		var ready_face := basis_y(Vector3(.03,.8865,-.4617),Vector3(.6891,.3163,.6520))
		var ready_handle := Transform3D(ready_face,Vector3(-.1368,.5289,-.0343))
		# Lift about the bent elbows on a backward arc, then roll the blade
		# into the existing b139 run-up pose as it rises toward the stumps.
		var raise_mix := smoothstep(.02,1.0,pose_lift)
		var shaft := stance_handle.basis.y.slerp(ready_face.y,raise_mix).normalized()
		var rotate := Basis(Quaternion(stance_handle.basis.y,shaft))*stance_handle.basis
		var raised := Basis(Quaternion(stance_handle.basis.y,ready_face.y))*stance_handle.basis
		var roll := raised.z.signed_angle_to(ready_face.z,ready_face.y)
		var grip := stance_handle.origin.lerp(ready_handle.origin,raise_mix)
		grip.x-=.087*sin(PI*raise_mix)
		grip.y+=.038*sin(PI*raise_mix)
		var request := Transform3D(Basis(shaft,roll*smoothstep(.28,1.0,raise_mix))*rotate,grip)
		if orthodox_address_track.size()==97 and not orthodox_baking:
			var between := pose_lift*96.
			var row := int(between)
			var span := between-row
			var a: Array=orthodox_address_track[row]
			var b: Array=orthodox_address_track[row+1]
			# Interpolate the rigid handle and elbow guides first. Local arm
			# twists can have two equivalent branches; blending them would send
			# the bat through the body between otherwise valid baked poses.
			var r := bone("RightArm").origin
			var l := bone("LeftArm").origin
			var origin := vector_row(a[6]).lerp(vector_row(b[6]),span)+(r+l)*.5
			var orientation := Basis(array_quat(a[7]).slerp(array_quat(b[7]),span))
			var held := couple(Transform3D(orientation,origin),r,l,reach("Right"),reach("Left"),10)
			var right := held*wrist_from_handle
			var left := left_target(held,l)
			for i in range(6):
				rig.set_bone_pose_rotation(ids[ARM_KEYS[i]],array_quat(a[i] if span<.5 else b[i]))
			cached_stance_arm("Right",right,r+vector_row(a[8]).lerp(vector_row(b[8]),span),held)
			cached_stance_arm("Left",left,l+vector_row(a[9]).lerp(vector_row(b[9]),span),held)
			var right_elbow := bone("RightForeArm").origin
			var left_elbow := bone("LeftForeArm").origin
			var r_room := minf(shaft_space(held,r,right_elbow,.032),shaft_space(held,right_elbow,right.origin,.025,true))
			var l_room := minf(shaft_space(held,l,left_elbow,.032),shaft_space(held,left_elbow,left.origin,.025,true))
			if minf(r_room,l_room)<.004:
				orthodox_guard=true
				fit_grip(held,true,false)
				orthodox_guard=false
			else:
				left_error=bone("LeftHand").origin.distance_to(left.origin)
				measure_arms()
		else:
			orthodox_guard=pose_lift>.035
			fit_grip(request,true,false)
			if orthodox_baking:
				orthodox_preceding=handle_pose()
				orthodox_has_preceding=true
			orthodox_guard=false
		orthodox_mix=0.0
		rig.force_update_all_bone_transforms()
		return
	var address_key := roundi(lift*48.)
	if not bake_active and address_track.size()==49:
		var phase := clampf(lift*48.,0.,48.)
		var row: int = floori(phase)
		var neighbor := mini(row+1,48)
		for i in range(6):
			rig.set_bone_pose_rotation(ids[ARM_KEYS[i]],array_quat(address_track[row][i]).slerp(array_quat(address_track[neighbor][i]),phase-row))
		var left := left_target(handle_pose(),bone("LeftArm").origin)
		arm("Left",left.origin,left.basis,bone("LeftForeArm").origin)
		tuck_back_elbow(1.0-smoothstep(0.0,.33,lift))
		measure_arms()
	elif address_cache.has(address_key) and not bake_active:
		var pose: Array = address_cache[address_key]
		for i in range(6):
			rig.set_bone_pose_rotation(ids[ARM_KEYS[i]],pose[i])
		arm_quality=pose[6]
	else:
		fit_grip(Transform3D(turn,target_handle),true,pose_lift < .04)
		var pose: Array = []
		for key in ARM_KEYS:
			pose.append(rig.get_bone_pose_rotation(ids[key]))
		pose.append(arm_quality)
		address_cache[address_key]=pose
	left_error=bone("LeftHand").origin.distance_to(left_target(handle_pose(),bone("LeftArm").origin).origin)
	rig.force_update_all_bone_transforms()

# Only keyed motion enters the game. The existing skeleton, glove bind pose,
# shape of the blade and the attachment inside the right glove are unchanged.
func orthodox_track(key: String, seconds: float) -> void:
	motion_track(orthodox[key],seconds)

func motion_track(data: PackedByteArray, seconds: float) -> void:
	orthodox_data=data
	orthodox_phase=clampf(seconds*60.0,0.0,float(orthodox_data.size()/MOTION_STRIDE-1))

func motion_vec(offset: int) -> Vector3:
	var a := int(orthodox_phase)*MOTION_STRIDE+offset*2
	var b := mini(a+MOTION_STRIDE,orthodox_data.size()-MOTION_STRIDE+offset*2)
	var u := orthodox_phase-floorf(orthodox_phase)
	var p := Vector3(orthodox_data.decode_s16(a),orthodox_data.decode_s16(a+2),orthodox_data.decode_s16(a+4))
	var q := Vector3(orthodox_data.decode_s16(b),orthodox_data.decode_s16(b+2),orthodox_data.decode_s16(b+4))
	return p.lerp(q,u)/MOTION_UNITS

func motion_quat(offset: int) -> Quaternion:
	var a := int(orthodox_phase)*MOTION_STRIDE+offset*2
	var b := mini(a+MOTION_STRIDE,orthodox_data.size()-MOTION_STRIDE+offset*2)
	var p := Quaternion(orthodox_data.decode_s16(a),orthodox_data.decode_s16(a+2),orthodox_data.decode_s16(a+4),orthodox_data.decode_s16(a+6)).normalized()
	var q := Quaternion(orthodox_data.decode_s16(b),orthodox_data.decode_s16(b+2),orthodox_data.decode_s16(b+4),orthodox_data.decode_s16(b+6)).normalized()
	return p.slerp(q,orthodox_phase-floorf(orthodox_phase))

func motion_rotation(key: String, target: Basis, weight: float) -> void:
	global_rotation(key,bone(key).basis.orthonormalized().slerp(target,weight).orthonormalized())

func motion_point(v: Vector3) -> Vector3:
	return Vector3(v.x*.61,v.y*.58+.002,v.z*.61-.019)

func orthodox_body(weight: float, walking := 0.0, step_in := 0.0, follow_in := 0.0) -> void:
	orthodox_mix=weight
	orthodox_elbow_left=motion_vec(39)
	orthodox_elbow_right=motion_vec(42)
	var feet := [bone("LeftFoot"),bone("RightFoot")]
	set_origin("Hips",bone("Hips").origin.lerp(motion_point(motion_vec(0))+Vector3.RIGHT*follow_in,weight))
	motion_rotation("Hips",Basis(motion_quat(3)),weight)
	motion_rotation("Spine",Basis(motion_quat(7)),weight*.74)
	motion_rotation("Spine1",Basis(motion_quat(11)),weight*.89)
	motion_rotation("Spine2",Basis(motion_quat(11)),weight*.85)
	motion_rotation("Head",Basis(motion_quat(15)),weight)
	var yaw := Basis(Vector3.UP,-PI/2.0)
	for i in range(2):
		var side := "Left" if i==0 else "Right"
		var foot := side+"Foot"
		var authored: Transform3D=feet[i]
		var src := motion_vec(19+3*i)
		var position := motion_point(src)
		position.x+=step_in if i==0 else 0.0
		position.y=(rest[foot] as Transform3D).origin.y+(src.y-.11)*.58
		var orientation := Basis(motion_quat(25+4*i))*yaw*(rest[foot] as Transform3D).basis
		var knee := bone(side+"Leg").origin.lerp(motion_point(motion_vec(33+3*i))+Vector3.RIGHT*lerpf(follow_in,step_in if i==0 else 0.0,.47),weight)
		var foot_weight := weight*(1.0-walking*.92)
		fit_chain(side+"UpLeg",side+"Leg",foot,authored.origin.lerp(position,foot_weight),authored.basis.slerp(orientation,foot_weight).orthonormalized(),knee)
	ground()

func orthodox_handle() -> Transform3D:
	var grip := motion_point(motion_vec(45))
	grip.y-=.022
	return Transform3D(Basis(motion_quat(48)),grip)

func orthodox_drive_time(t: float) -> float:
	# Map the source landmarks onto the existing shot clock: backlift,
	# plant, impact, checked finish, and return. Never retime blade probes.
	if t < .155: return lerpf(.25,.50,t/.155)
	if t < .219: return lerpf(.50,.686,(t-.155)/.064)
	if t < .284: return lerpf(.686,.746,(t-.219)/.065)
	if t < .502: return lerpf(.746,1.04,(t-.284)/.218)
	return lerpf(1.04,1.85,smoothstep(.57,.72,t))

func orthodox_drive_handle(t: float, guide: Vector3, follow_in: float) -> Transform3D:
	var wanted := orthodox_handle()
	if guide.is_finite():
		var target := rig.global_transform.affine_inverse()*guide
		var approach := (rig.global_basis.inverse()*Vector3.FORWARD).normalized()
		var correction := target+approach*.095/model_scale-wanted*BLADE_CENTER
		var w := smoothstep(.184,.235,t)*(1.0-smoothstep(.329,.40,t))
		wanted.origin+=correction.limit_length(.40)*w
	# Carry the grip with the weight transfer after impact. The source's
	# checked finish is above shoulder height, not across the front pad.
	var finish := smoothstep(.362,.461,t)*(1.0-smoothstep(.578,.70,t))
	wanted.origin.x += follow_in*.88*finish
	wanted.origin.y += .018*finish
	wanted.origin.y+=maxf(0.0,.018-(wanted*CLUB_TOE).y)
	return shot_initial_handle.interpolate_with(wanted,smoothstep(.0,.066,t))

func cricket_time(t: float) -> float:
	# Use the existing strike clock. At .30 an attacking clip is between
	# the poses on either side of its source stall, not sitting on it.
	if shot_name == "defend":
		if t < .30: return lerpf(.36,.6833,smoothstep(.12,.30,t))
		return .6833
	if t < .30:
		var u := clampf((t-.105)/.195,0.0,1.0)
		return lerpf(22.0,41.5,u*u*(2.0-u))/60.
	if t < .51:
		var u := (t-.30)/.21
		return (41.5+21.0*u+10.5*u*u-14.0*u*u*u)/60.
	return 59./60.

func cricket_handle(t: float, guide: Vector3, recovery: float, stance: Transform3D) -> Transform3D:
	var old := retarget_handle(t,track_pose(t),guide)
	var next := orthodox_handle()
	# Keep the established overlap envelope at impact; play the borrowed
	# approach and follow-through around it without changing the ball path.
	var window := smoothstep(.145,.224,t)*(1.0-smoothstep(.330,.403,t))
	var amount := smoothstep(.07,.19,t)*(.88-.88*window)
	var lower := smoothstep(.317,.484,t)
	if shot_name == "cut":
		# The source blade lifts at the finish. Keep its across-body arc but
		# drive the toe downward to finish below the line of impact.
		var shaft := next.basis.y
		var down := Vector3(shaft.x,minf(shaft.y,-.58),shaft.z).normalized()
		var axis := shaft.slerp(down,lower)
		next.basis = Basis(Quaternion(shaft,axis))*next.basis
		next.origin.y -= .09*lower
	var shaft := old.basis.y.slerp(next.basis.y,amount).normalized()
	var from_old := Basis(Quaternion(old.basis.y,shaft))*old.basis.z
	var from_next := Basis(Quaternion(next.basis.y,shaft))*next.basis.z
	var turn := from_old.signed_angle_to(from_next,shaft)*amount
	var face := Basis(shaft,turn)*basis_y(shaft,from_old)
	var center := (old*BLADE_CENTER).lerp(next*BLADE_CENTER,amount)
	var wanted := Transform3D(face,center-face*BLADE_CENTER)
	wanted = shot_initial_handle.interpolate_with(wanted,smoothstep(.04,.155,t))
	wanted = wanted.interpolate_with(stance,recovery)
	wanted.origin.y+=maxf(0.0,.014-(wanted*CLUB_TOE).y)
	return wanted

func path_number(raw: PackedByteArray, index: int) -> float:
	return raw.decode_s16(index*2)/10000.

func path_pose(key: String, t: float) -> Array:
	var raw: PackedByteArray=cricket_paths[key][0]
	var phase := clampf(t*240.0,0.,float(raw.size()/26-1))
	var i:=int(phase)*13
	var j:=mini(i+13,raw.size()/2-13)
	var u:=phase-floorf(phase)
	var pt := func(a: int, k: int) -> Vector3:
		return Vector3(path_number(raw,a+k),path_number(raw,a+k+1),path_number(raw,a+k+2))
	var aq:=Quaternion(path_number(raw,i+3),path_number(raw,i+4),path_number(raw,i+5),path_number(raw,i+6)).normalized()
	var bq:=Quaternion(path_number(raw,j+3),path_number(raw,j+4),path_number(raw,j+5),path_number(raw,j+6)).normalized()
	return [Transform3D(Basis(aq.slerp(bq,u)),pt.call(i,0).lerp(pt.call(j,0),u)),pt.call(i,7).lerp(pt.call(j,7),u),pt.call(i,10).lerp(pt.call(j,10),u)]

var path_correction := false
var fitting_cricket_path := false
# Wrist and blade turn start at different points in these corridors. Do not
# smooth only the rendered bat: the same pose also supplies the live blade.
const CUT_CLEARANCE_ARCS := [
	[.16486793756485,.23934930562973,-.03168854862452,-.01994852721691,.01078111305833,-.78390026092529,-.43490538001060,.12789508700371,.19769719243050,.27079284191132],
]
const PULL_CLEARANCE_ARCS := [
	[0.15253058075905,0.23561275005341,0.01274914294481,0.01286053657532,0.01806896179914,-0.69701993465424,0.22973430156708,0.37668225169182,0.,0.],
	[0.35293927590549,0.46634856067598,-0.0882343467474,0.09824400806427,-0.04978349435329,-1.22130336081982,1.67530853509903,1.19608127379417,0.14503437280655,0.14140775799751],
	[.599,.674,0.,-.025,0.,-.35,-.30,0.,0.,0.],
]
func slide_clear_of_body(held: Transform3D, hull: Array, shoulders: Array[Vector3], lengths: Array[Vector2], reach_limits: Vector2, bias: Vector3) -> Transform3D:
	# Prefer a small translation off the body before considering a different
	# bat orientation. Preserve the authored face whenever both wrists can reach.
	var start := held.origin
	for j in range(9):
		var correction := Vector3.ZERO
		var deepest := 0.0
		for k in range(0,hull.size(),3):
			var limb_a: Vector3 = hull[k]
			var limb_b: Vector3 = hull[k+1]
			var r: float = hull[k+2]
			for section in range(2):
				var a: Vector3 = held*(Vector3(0,.18,-.037) if section==0 else Vector3(0,-.060,0))
				var b: Vector3 = held*(CLUB_TOE if section==0 else Vector3(0,.112,-.023))
				var nearest := Geometry3D.get_closest_points_between_segments(a,b,limb_a,limb_b)
				var normal := nearest[0]-nearest[1]
				var depth := r+(.028 if section==0 else .010)+.011-normal.length()
				if depth <= deepest: continue
				deepest=depth
				correction=(normal.normalized()+bias*.18).normalized()*depth
		if deepest <= .00007: break
		held.origin+=correction
		held.origin.y+=maxf(0.,.015-(held*CLUB_TOE).y)
		held.origin=start+(held.origin-start).limit_length(.105)
		held=correct_coupled_distance(held,shoulders,lengths,reach_limits)
	return held

func apply_cricket_path(t: float,guide: Vector3,recover: float) -> void:
	var pose := path_pose(shot_name,t)
	var base_guide: Vector3=cricket_paths[shot_name][1]
	var shift := Vector3.ZERO
	var held: Transform3D=pose[0]
	var reh: Vector3=pose[1]
	var leh: Vector3=pose[2]
	var guide_weight := smoothstep(.205,.235,t)*(1.0-smoothstep(.297,.352,t))
	if guide.is_finite():
		var incoming := rig.global_transform.affine_inverse()*guide
		shift=(incoming-base_guide)*guide_weight
		shift.z*=.90
		# An inside-line correction eased in during the crowded downswing
		# snaps the elbow fit. Bring it in just before contact instead.
		if shot_name=="pull" and shift.x<0.:
			shift.x*=smoothstep(.234,.254,t)
		held.origin+=shift
	if t < .065: held=shot_initial_handle.interpolate_with(held,smoothstep(.0,.065,t))
	if t >= defensive_stop_at:
		# Work from the actual contact pose and rotate around the shaft's
		# safest arc instead of rolling across a quaternion hemisphere.
		var stance_mark: Transform3D=path_pose(shot_name,.75)[0]
		var shaft := defensive_stop.basis.y.slerp(stance_mark.basis.y,recover).normalized()
		var first := Basis(Quaternion(defensive_stop.basis.y,shaft))*defensive_stop.basis.z
		var dest := Basis(Quaternion(stance_mark.basis.y,shaft))*stance_mark.basis.z
		var roll := first.signed_angle_to(dest,shaft)*smoothstep(.23,1.0,recover)
		var room := bone("Spine1").basis.z.normalized()*.048*sin(recover*PI)
		held=Transform3D(Basis(shaft,roll)*basis_y(shaft,first),defensive_stop.origin.lerp(stance_mark.origin,recover)+room)
		reh=bone("RightForeArm").origin.lerp(reh,recover)
		leh=bone("LeftForeArm").origin.lerp(leh,recover)
	for bridge: Array in PULL_CLEARANCE_ARCS if shot_name=="pull" else (CUT_CLEARANCE_ARCS if shot_name=="cut" else []):
		if t<=float(bridge[0]) or t>=float(bridge[1]): continue
		var a: Transform3D=path_pose(shot_name,bridge[0])[0]
		var b: Transform3D=path_pose(shot_name,bridge[1])[0]
		var p := (t-float(bridge[0]))/(float(bridge[1])-float(bridge[0]))
		var turn_lead := float(bridge[8])
		var shift_lead := float(bridge[9])
		var u := smoothstep(0.,1.,p+shift_lead*sin(p*PI))
		var turn_u := smoothstep(0.,1.,p+turn_lead*sin(p*PI))
		var w := pow(sin(p*PI),2.)
		var plain := a.interpolate_with(b,turn_u)
		plain.origin=a.origin.lerp(b.origin,u)
		var y := plain.basis.y.normalized()
		var next_y := (y+Vector3(bridge[5],bridge[6],bridge[7])*w).normalized()
		plain.basis=Basis(Quaternion(y,next_y))*plain.basis
		plain.origin+=Vector3(bridge[2],bridge[3],bridge[4])*w+shift
		var seam := smoothstep(0.,.14,p)*(1.0-smoothstep(.86,1.,p))
		held=held.interpolate_with(plain,seam)
	held.origin.y+=maxf(0.0,.021-(held*CLUB_TOE).y)
	var rs := bone("RightArm").origin
	var ls := bone("LeftArm").origin
	var rr := reach("Right")
	var lr := reach("Left")
	held=couple(held,rs,ls,rr,lr,14)
	var shoulders: Array[Vector3] = [rs,ls]
	var lengths: Array[Vector2] = []
	for side in ["Right","Left"]:
		var elbow := bone(side+"ForeArm").origin
		lengths.append(Vector2(elbow.distance_to(bone(side+"Arm").origin),elbow.distance_to(bone(side+"Hand").origin)))
	held=correct_coupled_distance(held,shoulders,lengths,Vector2(rr,lr))
	var right := held*wrist_from_handle
	var left := left_target(held,ls)
	var hints: Array[Vector3] = [reh+shift*.35,leh+shift*.35]
	var torso := bone("Spine1").origin
	var head := bone("Head").origin
	var hull := [bone("Hips").origin,torso,.095,torso,torso+Vector3.UP*.065,.099,head,head+Vector3.UP*.074,.092]
	for side in ["Left","Right"]:
		hull.append_array([bone(side+"UpLeg").origin,bone(side+"Leg").origin,.057,bone(side+"Leg").origin,bone(side+"Foot").origin,.052])
	held=slide_clear_of_body(held,hull,shoulders,lengths,Vector2(rr,lr),bone("Spine1").basis.z.normalized())
	right=held*wrist_from_handle
	left=left_target(held,ls)
	var fit := fit_targets(held,shoulders,lengths,hints,hull)
	if minf(fit[0],fit[1]) < .002 or fit[2]>.001:
		bake_ref=held
		bake_ref_valid=true
		path_correction=true
		fit_grip(held,false,false,guide,guide_weight*.62)
		path_correction=false
		return
	arm("Right",right.origin,right.basis,fit[3][0])
	arm("Left",left.origin,left.basis,fit[3][1])
	left_error=bone("LeftHand").origin.distance_to(left.origin)
	measure_arms()

func vector_row(v: Array) -> Vector3:
	return Vector3(v[0],v[1],v[2])

func cached_stance_arm(side: String, wrist: Transform3D, pole: Vector3, held: Transform3D) -> void:
	var shoulder := bone(side+"Arm").origin
	var elbow := bone(side+"ForeArm").origin
	var lengths := Vector2(elbow.distance_to(shoulder),bone(side+"Hand").origin.distance_to(elbow))
	var e := elbow_for(shoulder,wrist.origin,pole,lengths)
	var shaft_room := minf(shaft_space(held,shoulder,e,.032),shaft_space(held,e,wrist.origin,.025,true))
	if shaft_room < .006:
		var axis := (wrist.origin-shoulder).normalized()
		var preferred := e-shoulder
		var best := INF
		for i in range(1,24):
			for side_sign: float in [-1.0,1.0]:
				var turn := i*.12*side_sign
				var trial := shoulder+Basis(axis,turn)*preferred
				var s := minf(shaft_space(held,shoulder,trial,.032),shaft_space(held,trial,wrist.origin,.025,true))
				var cost := maxf(0.0,.007-s)*80.0+absf(turn)+maxf(0.0,trial.y-shoulder.y+.01)*12.
				if cost<best:
					best=cost
					e=trial
	arm(side,wrist.origin,wrist.basis,e)

func array_quat(q: Array) -> Quaternion:
	return Quaternion(q[0],q[1],q[2],q[3]).normalized()

func track_pose(t: float) -> Transform3D:
	var phase := clampf(t*120.,0.,swing_track.size()-1.)
	var i := floori(phase)
	var j := mini(i+1,swing_track.size()-1)
	var a: Array=swing_track[i]
	var b: Array=swing_track[j]
	return Transform3D(Basis(array_quat(a[1]).slerp(array_quat(b[1]),phase-i)),Vector3(a[0][0],a[0][1],a[0][2]).lerp(Vector3(b[0][0],b[0][1],b[0][2]),phase-i))

# Retarget the chosen classic clip's motion, rather than playing one swing at
# every swipe. The source rig supplies the shoulder/roll reference; the shared
# handle solver keeps the supplied bat and both hands in the same pose.
const SHOT_SHAPES := {
	"straight_drive": [Vector3(.39,-.87,.30),Vector3(.12,.92,.38),.09],
	"off_drive": [Vector3(.08,-.88,.46),Vector3(-.41,.81,.42),.085],
	"cover_drive": [Vector3(.34,-.79,.48),Vector3(-.67,.65,.36),.105],
	"square_drive": [Vector3(.60,-.51,.61),Vector3(-.72,.54,.39),.10],
	"on_drive": [Vector3(.59,-.74,.32),Vector3(.57,.76,.32),.089],
	"flick": [Vector3(.65,-.65,.35),Vector3(.64,.69,.28),.08],
	"glance": [Vector3(.46,-.83,.36),Vector3(.59,-.70,.42),.074],
	"cut": [Vector3(.44,-.19,.88),Vector3(-.75,.24,.61),.062],
	"late_cut": [Vector3(.38,-.31,.87),Vector3(-.78,-.10,.61),.06],
	"back_punch": [Vector3(-.38,-.77,.50),Vector3(-.50,.65,.56),.072],
	"pull": [Vector3(.79,-.09,.60),Vector3(.90,.30,.30),.08],
	"hook": [Vector3(.64,.21,.74),Vector3(.78,.49,.38),.075],
	"defend": [Vector3(.34,-.93,.16),Vector3(-.05,-.99,.12),.065],
	"back_defend": [Vector3(.13,-.78,.61),Vector3(.10,-.66,.74),.065],
	"sweep": [Vector3(.64,-.57,.52),Vector3(.93,.17,.31),.055],
	"paddle_sweep": [Vector3(.62,-.55,.56),Vector3(.80,.06,.51),.053],
	"reverse_sweep": [Vector3(-.65,-.53,.55),Vector3(-.87,.28,.37),.053],
	"slog": [Vector3(.72,-.35,.62),Vector3(.57,.73,.34),.083],
	"loft": [Vector3(.46,-.49,.74),Vector3(.08,.94,.30),.085],
	"ramp": [Vector3(.28,-.55,.79),Vector3(.24,.74,.62),.078],
}
var shot_anim: Animation
var shot_name := ""
var shot_shape: Array = []
var shot_hip_track := -1
var shot_spine_track := -1
var shot_head_track := -1
var shot_hips_rot := -1
var shot_initial_handle := Transform3D.IDENTITY
var defensive_stop_at := INF
var low_cover_fallback := false
var cover_line_known := false
var defensive_stop := Transform3D.IDENTITY
var defensive_body: Array[Quaternion] = []
var defensive_hip := Vector3.ZERO

func brake_on_blade(contact_time: float) -> void:
	if shot_name != "defend" or not cricket_bank.has("defend"): return
	defensive_stop_at=contact_time
	defensive_stop=handle_pose()
	defensive_body.clear()
	for i in range(rig.get_bone_count()): defensive_body.append(rig.get_bone_pose_rotation(i))
	defensive_hip=bone("Hips").origin

func retarget_body(t: float) -> void:
	if not shot_anim or shot_shape.is_empty(): return
	var phase := minf(t,shot_anim.length)
	var blend := smoothstep(.035,.145,t)
	var hip_sample := shot_anim.position_track_interpolate(shot_hip_track,phase)-shot_anim.position_track_interpolate(shot_hip_track,.0)
	var crouch := maxf(-.23,hip_sample.y*.55) if shot_name.contains("sweep") else maxf(-.14,hip_sample.y*.44)
	var hip := bone("Hips")
	var foot_l := bone("LeftFoot")
	var foot_r := bone("RightFoot")
	var pelvis := shot_anim.rotation_track_interpolate(shot_hips_rot,phase).get_euler()
	var torso := shot_anim.rotation_track_interpolate(shot_spine_track,phase).get_euler()
	var eyes := shot_anim.rotation_track_interpolate(shot_head_track,phase).get_euler()
	set_origin("Hips",hip.origin+Vector3(hip_sample.x*.24,crouch,hip_sample.z*.32)*blend)
	global_rotation("Hips",Basis(Vector3.UP,pelvis.y*.40*blend)*hip.basis)
	var spine := bone("Spine1")
	var turn := Basis(Vector3.UP,clampf(torso.y,-.75,.80)*.62*blend)
	var lean := Basis(Vector3.RIGHT,clampf(torso.x-.23,-.50,.60)*.40*blend)
	global_rotation("Spine1",turn*lean*spine.basis)
	var head := bone("Head")
	global_rotation("Head",Basis(Vector3.UP,clampf(eyes.y,-.85,.85)*.24*blend)*head.basis)
	# Keep both shoes braced on the rendered pitch while the retargeted hips
	# shift weight. The existing lower-leg chain keeps full bone lengths.
	var stride := Vector3(hip_sample.x*.23,0,hip_sample.z*.30)*blend
	fit_chain("LeftUpLeg","LeftLeg","LeftFoot",foot_l.origin+stride,foot_l.basis,bone("LeftLeg").origin)
	fit_chain("RightUpLeg","RightLeg","RightFoot",foot_r.origin-stride*.25,foot_r.basis,bone("RightLeg").origin)

func retarget_handle(t: float, handle: Transform3D, guide: Vector3) -> Transform3D:
	if shot_shape.is_empty(): return handle
	var axis: Vector3 = shot_shape[0]
	var finish: Vector3 = shot_shape[1]
	var close := smoothstep(.165,.272,t)
	var follow := smoothstep(.306,.59,t)
	var desired_axis := axis.normalized().slerp(finish.normalized(),follow)
	# Blend the shaft and turn the face separately. Quaternion blending the
	# whole grip can swing the toe the wrong way to avoid rolling the face.
	var influence := close*(.86 if shot_name.contains("defend") else .83)
	var shaft := handle.basis.y.slerp(desired_axis,influence).normalized()
	var source_face := Basis(Quaternion(handle.basis.y,shaft))*handle.basis.z
	var face := Vector3(0,.19,.98)
	var desired_face := (face-shaft*face.dot(shaft)).normalized()
	var twist := clampf(source_face.signed_angle_to(desired_face,shaft),-.70,.70)*influence
	var roll := Basis(shaft,twist)*basis_y(shaft,source_face)
	var center := handle*BLADE_CENTER
	var changed := Transform3D(roll,center-roll*BLADE_CENTER)
	if shot_name == "straight_drive":
		var direct := basis_y(desired_axis,Vector3(0,.19,.98))
		roll=handle.basis.slerp(direct,close*.76).orthonormalized()
		changed=Transform3D(roll,center-roll*BLADE_CENTER)
	if guide.is_finite():
		var in_rig := rig.global_transform.affine_inverse()*guide
		var forward := (rig.global_basis.inverse()*Vector3.FORWARD).normalized()
		var margin: float = float(shot_shape[2])/model_scale
		var catch_weight := (smoothstep(.226,.276,t) if shot_name == "straight_drive" else smoothstep(.217,.263,t))*(1.-smoothstep(.314,.366,t))
		changed.origin=changed.origin.lerp(in_rig+forward*margin-roll*BLADE_CENTER,catch_weight*.94)
	var since_start := smoothstep(.0,.112,t)
	return shot_initial_handle.interpolate_with(changed,since_start)

func set_shot_clip(locked_clip: String) -> void:
	last_time = -1.0
	defensive_stop_at=INF
	low_cover_fallback=false
	cover_line_known=false
	shot_anim=null
	shot_shape=[]
	shot_name=locked_clip.trim_prefix("bat_")
	if locked_clip != "" and original_anim.has_animation(locked_clip) and SHOT_SHAPES.has(shot_name):
		shot_anim=original_anim.get_animation(locked_clip)
		shot_shape=SHOT_SHAPES[shot_name]
		shot_hip_track=shot_anim.find_track("Skeleton3D:hips",Animation.TYPE_POSITION_3D)
		shot_hips_rot=shot_anim.find_track("Skeleton3D:hips",Animation.TYPE_ROTATION_3D)
		shot_spine_track=shot_anim.find_track("Skeleton3D:spine",Animation.TYPE_ROTATION_3D)
		shot_head_track=shot_anim.find_track("Skeleton3D:head",Animation.TYPE_ROTATION_3D)

func begin_swing(locked_clip := "") -> void:
	if following: return
	if not locked_clip.is_empty(): set_shot_clip(locked_clip)
	shot_initial_handle=handle_pose()
	address_rotations.clear()
	for i in range(rig.get_bone_count()): address_rotations.append(rig.get_bone_pose_rotation(i))
	address_hip = bone("Hips").origin
	swing.play(clip,0.0,0.0)
	swing.advance(0.0)
	following = true

func sample(t: float, guide := Vector3.INF) -> Transform3D:
	if is_equal_approx(last_time,t) and last_guide == guide: return blade()
	last_time = t
	last_guide = guide
	begin_swing()
	if shot_name=="cover_drive" and not cover_line_known and guide.is_finite():
		# The new clip cannot safely get its longer blade under very low
		# deliveries. Keep the existing cover-drive pose for that case.
		low_cover_fallback=(rig.global_transform.affine_inverse()*guide).y<.208
		cover_line_known=true
	var new_clip := not low_cover_fallback and cricket_bank.has(shot_name)
	if new_clip: rig.reset_bone_poses()
	var clip_t := lerpf(.43,1.12,t/.20) if t < .20 else (lerpf(1.12,CLIP_CONTACT,(t-.20)/.10) if t<CLOCK_CONTACT else lerpf(CLIP_CONTACT,CLIP_FINISH,clampf((t-CLOCK_CONTACT)/.40,0,1)))
	swing.seek(clip_t,true)
	var h := bone("Hips").origin
	set_origin("Hips",Vector3(clampf(h.x,-.06,.06)*.38,h.y,clampf(h.z,-.11,.10)*.42))
	if t < .078:
		var blend := smoothstep(0.0,.078,t)
		for i in range(rig.get_bone_count()):
			rig.set_bone_pose_rotation(i,address_rotations[i].slerp(rig.get_bone_pose_rotation(i),blend))
		set_origin("Hips",address_hip.lerp(bone("Hips").origin,blend))
	orthodox_mix=0.0
	var straight := not bake_active and shot_name == "straight_drive" and orthodox.has("drive")
	var motion: PackedByteArray = PackedByteArray() if straight or bake_active or not new_clip else cricket_bank.get(shot_name,PackedByteArray())
	var recover := smoothstep(.555,.742,t)
	var stance := Transform3D.IDENTITY
	var follow_in := 0.0
	if straight:
		orthodox_track("drive",orthodox_drive_time(t))
		var step_in := 0.0
		if guide.is_finite():
			var ball := rig.global_transform.affine_inverse()*guide
			var authored_line := -.20
			var across := clampf((ball.x-authored_line)*.80,0.0,.22)
			# Add the sideways part to the source lead-foot step while it is
			# already in the air, then keep the foot on that marked spot.
			step_in=across*.87*smoothstep(.10,.219,t)*(1.0-smoothstep(.57,.74,t))
			follow_in=across*smoothstep(.147,.245,t)*(1.0-smoothstep(.52,.70,t))
		orthodox_body(smoothstep(.0,.07,t)*.95,0.0,step_in,follow_in)
	else:
		retarget_body(t)
		if not motion.is_empty():
			motion_track(motion,cricket_time(t))
			var near_contact := smoothstep(.155,.226,t)*(1.0-smoothstep(.335,.405,t))
			var back := -.055*smoothstep(.14,.44,t) if shot_name == "cut" else 0.0
			orthodox_body(smoothstep(.07,.186,t)*(.82-.82*near_contact),0.0,0.0,back)
			if t >= defensive_stop_at:
				for i in range(rig.get_bone_count()): rig.set_bone_pose_rotation(i,defensive_body[i])
				set_origin("Hips",defensive_hip)
			if recover > 0.0:
				var saved_phase := orthodox_phase
				orthodox_track("stance",orthodox_address_t)
				orthodox_body(recover)
				stance=orthodox_handle()
				motion_track(motion,saved_phase/60.)
		ground()
	var weight := smoothstep(.18,.285,t)*(1.0-smoothstep(.322,.392,t))
	if not bake_active and swing_track.size()>=85:
		weight*=smoothstep(.182,.263,t)*(1.0-smoothstep(.319,.39,t))
	var authored := handle_pose()
	if not bake_active and swing_track.size()>=85:
		if straight: authored=orthodox_drive_handle(t,guide,follow_in)
		elif t >= defensive_stop_at:
			# A successful soft block is checked on the exact moving blade
			# pose that hit, then eases away with the body during recovery.
			authored=defensive_stop.interpolate_with(stance,recover)
			if recover == 0.0:
				rig.force_update_all_bone_transforms()
				return blade()
			weight=0.0
		elif not motion.is_empty(): authored=cricket_handle(t,guide,recover,stance)
		else: authored=retarget_handle(t,track_pose(t),guide)
		bake_ref=authored
		bake_ref_valid=true
	if not motion.is_empty() and cricket_paths.has(shot_name):
		fitting_cricket_path=true
		apply_cricket_path(t,guide,recover)
		fitting_cricket_path=false
	else:
		fit_grip(authored,false,false,guide,weight)
	if not bake_active: bake_ref_valid=false
	rig.force_update_all_bone_transforms()
	return blade()

func _process(dt: float) -> void:
	update_visible_pose(dt)

func update_visible_pose(dt: float) -> void:
	var game := actor.get_parent()
	if not actor.is_visible_in_tree(): return
	if game.get("batter") == actor and not game.locked_shot.is_empty() and game.state in [game.FLIGHT,game.HITBALL] and original_anim.current_animation == game.locked_shot.clip:
		sample(original_anim.current_animation_position,game.locked_shot.get("new_bat_target",Vector3.INF))
	else:
		address(dt)
