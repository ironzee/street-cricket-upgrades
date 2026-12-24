extends Node3D
## Render-only Mixamo skin. The legacy rig is the authoring/physics rig:
## nothing in this node can move a gameplay actor, the hit zone, or the ball.
const Glove = preload("res://scripts/batter_glove.gd")
const Chars = preload("res://scripts/chars.gd")
const KIT_SHADER = preload("res://character/mixamo/kit.gdshader")
const DIRECTORY := "res://character/mixamo/"
const FLAG := "rooftop_xi/rigged_players"
const BAT_POS := Vector3(0.0, 0.065, 0.022)
const BAT_ROT := Quaternion(-0.1357, 0.2395, 0.9613, 0.0116)
const BAT_SCALE := 0.58
const BLADE_CENTER := Vector3(0.0, -0.385, 0.0)
const BLADE_ALIGN := Basis(Vector3.RIGHT, -PI / 2.0)
static var BAT_BASIS := Basis(BAT_ROT.normalized())
const KEEPER_DEPTH := 0.88
const KEEPER_SIDE := 0.62
const RIG_BONES := ["Hips", "Spine1", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
# The old procedural rig labels left and right by screen X, not anatomy.
const ARM_MAP := [["Left", "R"], ["Right", "L"]]
static var models: Dictionary = {}
var actor: Node3D
var legacy: Node3D
var source: Skeleton3D
var rig: Skeleton3D
var skin_scene: Node3D
var role := ""
var ids: Dictionary = {}
var sr: Dictionary = {}
var rest: Dictionary = {}
var kit_material: ShaderMaterial
var flame_bat: Node3D
var bat_gloves: Array[MeshInstance3D] = []

var hand_visual_ball: MeshInstance3D
var logical_ball: MeshInstance3D
var reach_weight := 0.0
var far_pose_clock := 0.0
var last_ground := Vector2.INF
var gait_direction := Vector3.FORWARD * -1.0
var gait_phase := 0.0
var gait_weight := 0.0
var gait_run := 0.0
var gait_side := 0.0
var gait_stride := .80
var gait_speed := 0.0

static func enabled() -> bool:
	var on: bool = ProjectSettings.get_setting(FLAG, true)
	if "--legacy-players" in OS.get_cmdline_user_args():
		return false
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('players') === 'legacy'")):
		return false
	return on

static func scene_for(key: String) -> PackedScene:
	if not models.has(key):
		models[key] = load(DIRECTORY + key + ".glb")
	return models.get(key)

static func attach(k: Node3D, kind: String) -> void:
	if not k.has_meta("teen") or k.has_meta("mixamo"):
		return
	var view := Node3D.new()
	view.set_script(load("res://scripts/mixamo_players.gd"))
	view.name = "NewPlayerVisual"
	k.add_child(view)
	if view.setup(k, kind):
		k.set_meta("mixamo", view)
	else:
		view.queue_free()

func setup(k: Node3D, kind: String) -> bool:
	actor = k
	role = kind
	legacy = k.get_meta("model")
	source = legacy.get_node("Skeleton3D")
	var packed := scene_for("bowler" if kind == "fielder" else kind)
	if not packed:
		return false
	skin_scene = packed.instantiate()
	add_child(skin_scene)
	var rigs := skin_scene.find_children("*", "Skeleton3D", true, false)
	var meshes := skin_scene.find_children("*", "MeshInstance3D", true, false)
	if rigs.is_empty() or meshes.is_empty():
		return false
	rig = rigs[0] as Skeleton3D
	var mi := meshes[0] as MeshInstance3D
	if not rig or not mi:
		return false
	for bone: String in RIG_BONES:
		var i := rig.find_bone("mixamorig" + bone)
		if i < 0:
			return false
		ids[bone] = i
		rest[bone] = rig.get_bone_global_rest(i)
	for i in source.get_bone_count():
		sr[source.get_bone_name(i)] = i
	var box := mi.get_aabb()
	# Match each old player's individual scale and overall height. No vertex
	# decimation or atlas downsizing. World movement stays on the old actor.
	var factor := legacy.scale.y * 1.98 / box.size.y
	skin_scene.scale = Vector3.ONE * factor
	skin_scene.position.y = -box.position.y * factor
	mi.custom_aabb = AABB(Vector3(-1.3, -0.35, -1.2), Vector3(2.6, 1.9, 2.4))
	var original := mi.get_active_material(0) as StandardMaterial3D
	if original and original.albedo_texture:
		kit_material = ShaderMaterial.new()
		kit_material.shader = KIT_SHADER
		kit_material.set_shader_parameter("original", original.albedo_texture)
		kit_material.set_shader_parameter("keeper", role == "keeper")
		kit_material.set_shader_parameter("field_kit", role in ["bowler", "fielder"])
		if role in ["keeper", "bowler", "fielder"]:
			kit_material.set_shader_parameter("arm_tone", Color(.69, .42, .26))
		mi.set_surface_override_material(0, kit_material)
	if role == "batter":
		var bat_scene := scene_for("flame-bat")
		if not bat_scene:
			return false
		var right := socket("RightHand")
		flame_bat = bat_scene.instantiate()
		flame_bat.name = "FlameBat"
		flame_bat.transform = Transform3D(BAT_BASIS.scaled(Vector3.ONE * BAT_SCALE), BAT_POS)
		right.add_child(flame_bat)
		for left in [true, false]:
			var glove := Glove.make(left)
			glove.name = "TopGlove" if left else "BottomGlove"
			flame_bat.add_child(glove)
			bat_gloves.append(glove)
	else:
		logical_ball = legacy.get_meta("hand_ball")
		if logical_ball:
			hand_visual_ball = MeshInstance3D.new()
			hand_visual_ball.mesh = logical_ball.mesh
			hand_visual_ball.material_override = logical_ball.material_override
			hand_visual_ball.hide()
			add_child(hand_visual_ball)
	if role == "keeper":
		position = Vector3(-KEEPER_SIDE, 0.0, -KEEPER_DEPTH)
	process_priority = 80
	legacy.hide()
	return true

func socket(bone: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	b.name = bone + "Socket"
	b.bone_name = "mixamorig" + bone
	rig.add_child(b)
	return b

func apply_kit(kit: Dictionary) -> void:
	if kit_material:
		kit_material.set_shader_parameter("shirt", kit["shirt"])
		kit_material.set_shader_parameter("pants", kit["pants"])
		kit_material.set_shader_parameter("pad_accent", kit.get("stripe", kit["shirt"]))
		kit_material.set_shader_parameter("recolor", true)

func tint_shirt(color: Color) -> void:
	if kit_material:
		kit_material.set_shader_parameter("shirt", color)

func fade_for_crease(active: bool) -> void:
	if kit_material:
		kit_material.set_shader_parameter("crease_fade", active)

func old(bone: String) -> Transform3D:
	return source.get_bone_global_pose(sr[bone])

func pose(bone: String) -> Transform3D:
	return rig.get_bone_global_pose(ids[bone])

func put(bone: String, basis: Basis):
	var i: int = ids[bone]
	var parent := rig.get_bone_parent(i)
	var base := rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	rig.set_bone_pose_rotation(i, (base.inverse() * basis).orthonormalized().get_rotation_quaternion())

func point_bone(bone: String, child: String, direction: Vector3):
	var a := pose(bone)
	var neutral := (pose(child).origin - a.origin).normalized()
	if direction.length_squared() > 0.000001 and neutral.length_squared() > .5:
		put(bone, Basis(Quaternion(neutral, direction.normalized())) * a.basis)

func fit_arm(side: String, wrist: Vector3, turn: Basis, set_hand: bool, elbow_hint: Vector3):
	fit_chain(side + "Arm", side + "ForeArm", side + "Hand", wrist, turn, set_hand, elbow_hint)

func fit_chain(arm: String, elbow: String, hand: String, wrist: Vector3, turn: Basis, set_hand: bool, elbow_hint: Vector3):
	var shoulder := pose(arm).origin
	var mid := pose(elbow).origin
	var upper := (mid - shoulder).length()
	var lower := (pose(hand).origin - mid).length()
	var target := wrist - shoulder
	if target.length_squared() < 0.00001:
		return
	var axis := target.normalized()
	var reach := clampf(target.length(), absf(upper - lower) + .006, upper + lower - .004)
	var le := (upper*upper + reach*reach - lower*lower) / (2.0 * reach)
	var t := elbow_hint - shoulder
	var bend := (t - axis * t.dot(axis)).normalized()
	if bend.length_squared() < .5:
		bend = (Vector3.DOWN - axis * Vector3.DOWN.dot(axis)).normalized()
	if bend.length_squared() < .5:
		bend = Vector3.FORWARD
	var arc := bend * sqrt(maxf(0.0, upper*upper - le*le))
	point_bone(arm, elbow, axis * le + arc)
	point_bone(elbow, hand, shoulder + axis * reach - pose(elbow).origin)
	if set_hand:
		put(hand, turn)

func deficit(side: String, wrist: Vector3) -> Vector3:
	var shoulder := pose(side + "Arm").origin
	var reach := shoulder.distance_to(pose(side + "ForeArm").origin) + pose(side + "ForeArm").origin.distance_to(pose(side + "Hand").origin) - .014
	var target := wrist - shoulder
	return target.normalized() * maxf(0.0, target.length() - reach)

func lean_with_feet_planted(shift: Vector3) -> void:
	if shift.length_squared() < .00001:
		return
	var l := pose("LeftFoot")
	var r := pose("RightFoot")
	var lh := pose("LeftLeg").origin + Vector3(0.0, 0.0, .09)
	var rh := pose("RightLeg").origin + Vector3(0.0, 0.0, .09)
	rig.set_bone_pose_position(ids["Hips"], rig.get_bone_pose_position(ids["Hips"]) + shift)
	fit_chain("LeftUpLeg", "LeftLeg", "LeftFoot", l.origin, l.basis, true, lh)
	fit_chain("RightUpLeg", "RightLeg", "RightFoot", r.origin, r.basis, true, rh)

func grip_gloves(weight: float, world_target: Vector3) -> void:
	if weight <= .001:
		return
	var to_rig := rig.global_transform.affine_inverse()
	var target := to_rig * world_target
	# Keep the ball just ahead of the mitten, not inside the wrist joint.
	var side := "Left" # procedural wrR is on the anatomical left
	var shoulder := pose(side + "Arm").origin
	var palm := target - (target - shoulder).normalized() * .032
	if role == "keeper":
		palm = target + Vector3(.070, .014, -.060)
	var wrist := pose(side + "Hand").origin.lerp(palm, weight)
	var support := target + Vector3(-.070, .014, -.060)
	var lean := deficit(side, wrist)
	if role == "keeper":
		lean += deficit("Right", support) * (.6 * weight)
		lean.y = maxf(lean.y, -.024)
	lean_with_feet_planted(lean.limit_length(.13 if role == "keeper" else .12))
	fit_arm(side, wrist, Basis.IDENTITY, false, pose(side + "ForeArm").origin + Vector3(.06, -.12, -.04))
	if role == "keeper":
		fit_arm("Right", pose("RightHand").origin.lerp(support, weight), Basis.IDENTITY, false, pose("RightForeArm").origin + Vector3(-.12, -.12, -.05))
		for hand in ["LeftHand", "RightHand"]:
			var glove := pose(hand)
			var direction := (target - glove.origin).normalized()
			if direction.length_squared() > .5:
				var turn := Quaternion(glove.basis.y.normalized(), direction)
				put(hand, Basis(Quaternion.IDENTITY.slerp(turn, weight)) * glove.basis)

func watch_catch(world_target: Vector3, weight: float) -> void:
	var head := pose("Head")
	var gaze := (rig.global_transform.affine_inverse() * world_target - head.origin).normalized()
	if gaze.length_squared() < .5:
		return
	# Keep the grille facing the bowler and the eyes tracking over the gloves.
	# Clamp pitch, rather than copying the old rig's steep downward nod.
	var yaw := clampf(atan2(gaze.x, maxf(.13, gaze.z)), -.29, .29)
	var pitch := clampf(-atan2(gaze.y, Vector2(gaze.x, gaze.z).length()), -.16, .23)
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * (rest["Head"] as Transform3D).basis
	put("Head", head.basis.slerp(turn, weight).orthonormalized())

# The phase reads actual distance moved, not animation playback time or input.
# One foot travels back exactly as fast as the actor moves while planted.
# This has no root motion and does not pass inputs back to the game.
func sample_gait(dt: float, clip: String, guard: bool) -> void:
	var at := Vector2(actor.global_position.x, actor.global_position.z)
	var motion := at - last_ground if last_ground.is_finite() else Vector2.ZERO
	last_ground = at
	var distance := motion.length()
	var stepping := clip in ["run", "field_walk", "field_sprint", "bowl_wipe_walk"] or clip.begins_with("runup_")
	if not guard and not stepping:
		# The authored swing, release and catch are authoritative at impact.
		gait_weight = 0.0
		gait_speed = 0.0
		return
	if dt <= 0.0:
		return
	if distance > maxf(.55, dt * 21.0):
		# Reset/teleport between balls. Do not stride across the reset.
		gait_weight = 0.0
		gait_phase = 0.0
		gait_speed = 0.0
		return
	var rate := 1.0 - exp(-18.0 * dt)
	gait_speed = lerpf(gait_speed, distance / dt, rate)
	gait_weight = move_toward(gait_weight, smoothstep(.08, .64, gait_speed), dt * 10.0)
	if gait_weight <= .001:
		gait_phase = 0.0
		return
	if distance > .0003:
		var local := rig.global_basis.inverse() * Vector3(motion.x, 0, motion.y)
		local.y = 0
		var step_direction := local.normalized()
		if gait_direction.dot(step_direction) < -.35 or gait_weight <= .25:
			gait_direction = step_direction
		else:
			gait_direction = gait_direction.lerp(step_direction, rate).normalized()
	var side := absf(gait_direction.x) if guard else 0.0
	gait_side = lerpf(gait_side, side, rate)
	gait_run = lerpf(gait_run, smoothstep(1.7, 5.0, gait_speed) * (1.0 - gait_side), rate)
	gait_stride = lerpf(lerpf(.84, 1.55, gait_run), .76, gait_side)
	gait_phase = fposmod(gait_phase + distance / gait_stride, 1.0)

func footstep(side: String, h: Vector3, guard: bool) -> void:
	var foot := pose(side + "Foot")
	var neutral: Transform3D = rest[side + "Foot"]
	var phase := fposmod(gait_phase + (0.5 if side == "Right" else 0.0), 1.0)
	var stand := lerpf(.59, .49, gait_run)
	var swing := clampf((phase - stand) / (1.0 - stand), 0.0, 1.0)
	var slide := stand * .5 - phase if phase <= stand else lerpf(-stand * .5, stand * .5, smoothstep(0.0, 1.0, swing))
	var stride := gait_stride / rig.global_basis.x.length()
	var height := sin(PI * swing) * lerpf(.048, .135, gait_run)
	var from := Vector3.ZERO
	if guard:
		# Leave room for the pads when the batter is shuffling laterally.
		from = Vector3(.080 if side == "Left" else -.080, 0.0, .020 if side == "Left" else -.020)
	var target := neutral.origin + from + gait_direction * (slide * stride) + Vector3.UP * height
	var toe := Basis(Vector3.RIGHT, sin(TAU * swing) * .26) * neutral.basis
	var hint := h + Vector3(.11 if side == "Left" else -.11, -.26, .32)
	fit_chain(side + "UpLeg", side + "Leg", side + "Foot", foot.origin.lerp(target, gait_weight), foot.basis.slerp(toe, gait_weight), true, hint)

func look_to_bowler() -> void:
	var bowler := actor.get_parent().get("bowler") as Node3D
	if not is_instance_valid(bowler) or not bowler.is_inside_tree():
		return
	var head := pose("Head")
	var point := (rig.global_transform.affine_inverse() * (bowler.global_position + Vector3.UP * 1.4)) - head.origin
	var yaw := clampf(atan2(point.x, maxf(.1, point.z)), -.32, .32)
	var pitch := clampf(-atan2(point.y, Vector2(point.x, point.z).length()), -.12, .10)
	put("Head", Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * (rest["Head"] as Transform3D).basis)

# The striker's two address poses are authored directly on the Mixamo rest
# skeleton. Legacy clips below this section still own game timing and contact.
var stance_lift := 0.0
var stance_initialized := false
var address_start: Array[Quaternion] = []
var address_hip := Vector3.ZERO
var address_bat := Transform3D.IDENTITY
var was_address := false
var starts_from_address := false
const STANCE_BODY_YAW := -1.28
const STANCE_FOOT_YAW := -PI * .5
const BAT_TOE := -.655
const ADDRESS_BAT_SCALE := .66
const TOP_GRIP := .148
const BOTTOM_GRIP := .052
const CUFF_CENTER := .084

func is_address(clip: String) -> bool:
	return clip.begins_with("bat_idle") or clip in ["bat_guard", "bat_tap", "bat_trigger"]

func ready_weight(game: Node, clip: String, beat: float) -> float:
	if game.bowl.active:
		if game.bowl.phase == "run":
			return smoothstep(.08, .66, game.bowl.t / maxf(.1, float(game.bowl.bstyle.get("dur", 1.0))))
		return 1.0 if game.bowl.phase in ["arm", "fly"] else 0.0
	if game.state == game.BOWL_RUNUP:
		return smoothstep(.65, .90, beat) if clip == "bat_tap" else 0.0
	return 1.0 if game.state in [game.BOWL_ARM, game.FLIGHT] else 0.0

func basis_y(along: Vector3, face: Vector3) -> Basis:
	var y := along.normalized()
	var x := y.cross(face).normalized()
	return Basis(x, y, x.cross(y).normalized())

func pose_stance_leg(side: String, h: Vector3, body: Basis, floor_y: float) -> void:
	var sign_side := 1.0 if side == "Left" else -1.0
	var neutral: Transform3D = rest[side + "Foot"]
	var angle := STANCE_FOOT_YAW - (.09 if side == "Left" else -.05)
	var foot_turn := Basis(Vector3.UP, angle) * neutral.basis
	# Feet split along the pitch, with toe lines crossing toward off-side.
	var target := body * Vector3(sign_side * .108, 0, .002 + sign_side * .007)
	target.y = neutral.origin.y + floor_y
	var step := fposmod(gait_phase + (.5 if side == "Right" else 0.0), 1.0)
	var plant := .57
	var sweep := clampf((step - plant) / (1.0 - plant), 0.0, 1.0)
	var toe_travel := plant * .5 - step if step <= plant else lerpf(-plant * .5, plant * .5, smoothstep(0.0, 1.0, sweep))
	target += gait_direction * (gait_weight * toe_travel * gait_stride / rig.global_basis.x.length())
	target.y += gait_weight * sin(PI * sweep) * .079
	var hint := h + body * Vector3(sign_side * .085, -.23, .26)
	put(side + "UpLeg", body * (rest[side + "UpLeg"] as Transform3D).basis)
	rig.set_bone_pose_rotation(ids[side + "Leg"], rig.get_bone_rest(ids[side + "Leg"]).basis.get_rotation_quaternion())
	fit_chain(side + "UpLeg", side + "Leg", side + "Foot", target, foot_turn, true, hint)

func glove_target(bat: Transform3D, side: String, body: Basis) -> Transform3D:
	var left := side == "Left"
	var center := bat * Vector3(0, TOP_GRIP if left else BOTTOM_GRIP, 0)
	var axis := bat.basis.y.normalized()
	var outside := body.x * (1.0 if left else -1.0)
	var shoulder := pose(side + "Arm").origin
	var cuff_ray := (shoulder - center).normalized() * .8 + outside * .64 - Vector3.UP * .48
	var wrist_axis := (cuff_ray - axis * cuff_ray.dot(axis)).normalized()
	if wrist_axis.length_squared() < .5:
		wrist_axis = bat.basis.z.normalized()
	var turn := Basis(wrist_axis, axis, wrist_axis.cross(axis).normalized())
	return Transform3D(turn.scaled(Vector3.ONE * bat.basis.y.length()), center)

func grip_elbow(shoulder: Vector3, wrist: Vector3, upper: float, lower: float, pole: Vector3) -> Vector3:
	var delta := wrist - shoulder
	var axis := delta.normalized()
	var reach := clampf(delta.length(), absf(upper - lower) + .006, upper + lower - .004)
	var base := (upper * upper + reach * reach - lower * lower) / (2.0 * reach)
	var bend := (pole - axis * axis.dot(pole)).normalized()
	if bend.length_squared() < .5:
		bend = (Vector3.DOWN - axis * axis.dot(Vector3.DOWN)).normalized()
	return shoulder + axis * base + bend * sqrt(maxf(0.0, upper * upper - base * base))

func seg_distance(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	var pair := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return pair[0].distance_to(pair[1])

func bat_clearance(bat: Transform3D, a: Vector3, b: Vector3, radius: float) -> float:
	var toe := bat * Vector3(0, BAT_TOE, 0)
	var splice := bat * Vector3(0, -.06, 0)
	var knob := bat * Vector3(0, .20, 0)
	var scale := bat.basis.y.length()
	return minf(seg_distance(a, b, toe, splice) - (.047 * scale + radius), seg_distance(a, b, splice, knob) - (.0188 * scale + radius))

# Evaluate both wrists and elbow poles as a pair, before any bones are written.
# Capsules approximate the sleeves/pads; a grip is intentionally not an obstacle.
func score_grip(bat: Transform3D, body: Basis, shoulders: Array[Vector3], lengths: Array[Vector2], hull: Array[Vector3]) -> Dictionary:
	var gloves: Array[Transform3D] = []
	var arms: Array[Vector3] = []
	var wrists: Array[Vector3] = []
	var reach_over := 0.0
	var clearance := 2.0
	for i in range(2):
		var sign_side := 1.0 if i == 0 else -1.0
		var side := "Left" if i == 0 else "Right"
		var glove := glove_target(bat, side, body)
		var wrist := glove * Vector3(CUFF_CENTER, 0, 0)
		var pole := body.x * sign_side * .20 - Vector3.UP * .23 + body.z * .075
		var elbow := grip_elbow(shoulders[i], wrist, lengths[i].x, lengths[i].y, pole)
		var reach := wrist.distance_to(shoulders[i])
		reach_over += maxf(0.0, reach - lengths[i].x - lengths[i].y + .005)
		reach_over += maxf(0.0, absf(lengths[i].x - lengths[i].y) + .006 - reach)
		clearance = minf(clearance, bat_clearance(bat, shoulders[i], elbow, .032))
		clearance = minf(clearance, bat_clearance(bat, elbow, wrist, .025))
		gloves.append(glove)
		arms.append(elbow)
		wrists.append(wrist)
	var crossing := seg_distance(arms[0], wrists[0], arms[1], wrists[1]) - .044
	for i in range(6):
		clearance = minf(clearance, bat_clearance(bat, hull[i * 2], hull[i * 2 + 1], .094 if i == 0 else (.079 if i == 5 else (.068 if i % 2 == 1 else .062))))
	return {"gloves": gloves, "elbows": arms, "wrists": wrists, "reach": reach_over, "clearance": clearance, "crossing": crossing,
		"error": reach_over * 2.8 + maxf(0.0, -clearance) * 2.4 + maxf(0.0, -crossing) * 1.7}

var grip_clearance := 0.0
var grip_crossing := 0.0
var grip_reach_error := 0.0
var grip_adjustment := 0.0

func hold_bat(desired: Transform3D, body: Basis, grounded := false) -> void:
	var shoulders: Array[Vector3] = [pose("LeftArm").origin, pose("RightArm").origin]
	var lengths: Array[Vector2] = []
	var hull: Array[Vector3] = [pose("Hips").origin, shoulders[0].lerp(shoulders[1], .5)]
	for side in ["Left", "Right"]:
		var elbow := pose(side + "ForeArm").origin
		lengths.append(Vector2(elbow.distance_to(pose(side + "Arm").origin), elbow.distance_to(pose(side + "Hand").origin)))
		hull.append(pose(side + "UpLeg").origin)
		hull.append(pose(side + "Leg").origin)
		hull.append(pose(side + "Leg").origin)
		hull.append(pose(side + "Foot").origin)
	var head := pose("Head").origin
	hull.append(head + Vector3.UP * .011)
	hull.append(head + Vector3.UP * .082)
	var bat := desired
	var best := score_grip(bat, body, shoulders, lengths, hull)
	# Pivot about the authored blade first. When that would still clip, find
	# the smallest local offset that suits both wrists and the body envelope.
	if float(best.error) > .0001 and not grounded:
		var fixed := desired * BLADE_CENTER
		var pivot := Basis.IDENTITY
		var shift := Vector3.ZERO
		var axes := [body.z.normalized(), body.x.normalized(), Vector3.UP]
		var deltas := [body.z.normalized(), Vector3.UP, body.x.normalized()]
		for step: float in [.24, .19, .15, .115, .090, .068, .050, .034, .022, .014, .008]:
			if best.error < .00005: break
			var next_pivot := pivot
			var next_shift := shift
			for j in range(12):
				var side := 1.0 if j % 2 == 0 else -1.0
				var k := j / 2
				var q := pivot
				var d := shift
				if k < 3:
					q = Basis(axes[k], step * side) * pivot
				else:
					d += deltas[k-3] * (step * .30 * side)
				var basis := q * desired.basis
				var trial := Transform3D(basis, fixed + d - basis * BLADE_CENTER)
				var score := score_grip(trial, body, shoulders, lengths, hull)
				score.error += q.get_rotation_quaternion().get_angle() * .006 + d.length() * .070
				if score.error < best.error:
					best = score
					bat = trial
					next_pivot = q
					next_shift = d
			pivot = next_pivot
			shift = next_shift
	# The original loosened-hand follow-through can put the shaft behind an
	# elbow. If the small adjustment isn't enough, fan the blade around the
	# middle of the two hands, rather than allowing it to cross the body.
	if not grounded and (best.clearance < -.001 or best.crossing < -.001 or best.reach > .001):
		var handle_mid := Vector3(0, (TOP_GRIP + BOTTOM_GRIP) * .5, 0)
		var original := bat
		var center := original * handle_mid
		for axis in [body.x.normalized(), body.z.normalized(), Vector3.UP]:
			for angle in [.16, -.16, .30, -.30, .48, -.48, .67, -.67]:
				for away in [0.0, .038, -.038, .076]:
					var basis := Basis(axis, angle) * original.basis
					var trial := Transform3D(basis, center + body.z * away - basis * handle_mid)
					var score := score_grip(trial, body, shoulders, lengths, hull)
					var deviation := (trial * BLADE_CENTER).distance_to(desired * BLADE_CENTER)
					var candidate: float = score.error * 4.0 + deviation * .035
					var incumbent: float = (maxf(0,-best.clearance)*2.4+maxf(0,-best.crossing)*1.7+best.reach*2.8)*4.0 + (bat * BLADE_CENTER).distance_to(desired * BLADE_CENTER)*.035
					if candidate < incumbent:
						best = score
						bat = trial
	grip_clearance = best.clearance
	grip_crossing = best.crossing
	grip_reach_error = best.reach
	grip_adjustment = (bat * BLADE_CENTER).distance_to(desired * BLADE_CENTER)
	for i in range(2):
		var side := "Left" if i == 0 else "Right"
		var glove: Transform3D = best.gloves[i]
		var wrist: Vector3 = best.wrists[i]
		var elbow: Vector3 = best.elbows[i]
		var hand_basis := basis_y(-glove.basis.x, glove.basis.z)
		put(side + "Arm", body * (rest[side + "Arm"] as Transform3D).basis)
		rig.set_bone_pose_rotation(ids[side + "ForeArm"], rig.get_bone_rest(ids[side + "ForeArm"]).basis.get_rotation_quaternion())
		fit_arm(side, wrist, hand_basis, true, elbow)
		bat_gloves[i].transform = bat.affine_inverse() * glove
	flame_bat.transform = pose("RightHand").affine_inverse() * bat

func solve_address_pose(clip: String, beat: float, dt: float) -> void:
	var game := actor.get_parent()
	var goal := ready_weight(game, clip, beat)
	stance_lift = move_toward(stance_lift, goal, dt * 4.8) if stance_initialized and dt > 0.0 else goal
	stance_initialized = true
	var body := Basis(Vector3.UP, STANCE_BODY_YAW)
	var pelvis: Transform3D = rest["Hips"]
	var floor_world := 0.0
	var floor_y := (rig.global_transform.affine_inverse() * Vector3(actor.global_position.x, floor_world, actor.global_position.z)).y
	var center := body * Vector3(0.0, 0.0, -.058)
	center.y = pelvis.origin.y + floor_y - .006 + .001 * stance_lift
	center += gait_direction * (gait_weight * sin(gait_phase * TAU) * .019)
	rig.set_bone_pose_position(ids["Hips"], center)
	put("Hips", body * Basis(Vector3.RIGHT, lerpf(.22, .15, stance_lift)) * pelvis.basis)
	var hinge := body * Basis(Vector3.RIGHT, lerpf(.39, .25, stance_lift))
	put("Spine1", hinge * (rest["Spine1"] as Transform3D).basis)
	# Level gaze down the crease, not a head nod from the old clip.
	put("Head", (rest["Head"] as Transform3D).basis)
	pose_stance_leg("Left", center, body, floor_y)
	pose_stance_leg("Right", center, body, floor_y)
	var tap := 0.0
	if stance_lift < .12 and gait_weight < .15:
		if clip == "bat_tap":
			for mark: float in Chars.Teen.BAT_TAP_MARKS:
				tap = maxf(tap, sin(PI * clampf((beat - mark + .16) / .16, 0.0, 1.0)))
		elif game.state == game.BETWEEN:
			tap = pow(maxf(0.0, sin(beat * TAU * 1.25)), 3.0) * .28
	var down := basis_y(body * Vector3(.35, .937, -.015), body.z)
	var up := basis_y(body * Vector3(.86, -.44, -.07), body.z)
	var rot := down.slerp(up, stance_lift).orthonormalized()
	var toe := body * Vector3(-.244, 0, .106)
	toe.y = floor_y + .006 + tap * .048 + gait_weight * .045
	var scale := lerpf(.749, ADDRESS_BAT_SCALE, stance_lift)
	var grounded := toe - down.y * (BAT_TOE * scale)
	var back_hip := center + body * Vector3(-.105, .088, .164)
	var raised := back_hip - up.y * (.078 * ADDRESS_BAT_SCALE)
	var bat := Transform3D(rot.scaled(Vector3.ONE * scale), grounded.lerp(raised, stance_lift))
	hold_bat(bat, body, stance_lift < .06)
	rig.force_update_all_bone_transforms()

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	# Near actors keep the full frame rate. Long-distance clones only ask
	# for 30 pose samples per second; their motion/root still updates fully.
	if role == "fielder":
		var cam := get_viewport().get_camera_3d()
		if cam and global_position.distance_squared_to(cam.global_position) > 16.0 * 16.0:
			far_pose_clock += dt
			if far_pose_clock < 1.0 / 30.0:
				return
			dt = far_pose_clock
		far_pose_clock = 0.0
	sync(dt)

func sync(dt := 0.0) -> void:
	if not is_instance_valid(rig):
		return
	# Copy the current frame, including animation seeks for impact, the straight
	# cricket release and keeper take. Source Mixamo sports clips stay archived.
	var ap: AnimationPlayer = actor.get_meta("anim")
	var clip := str(ap.current_animation)
	var game := actor.get_parent()
	var live_striker: bool = role == "batter" and game.get("batter") == actor
	var bowling_idle: bool = live_striker and game.bowl.active and clip == "idle"
	var striker_idle: bool = live_striker and game.state in [game.BETWEEN, game.BOWL_RUNUP] and clip == "idle"
	if live_striker and (is_address(clip) or bowling_idle or striker_idle):
		sample_gait(dt, clip, true)
		flame_bat.visible = bool(actor.get_meta("bat").visible)
		solve_address_pose(clip, ap.current_animation_position, dt)
		if address_start.is_empty():
			address_start.resize(RIG_BONES.size())
		for i in range(RIG_BONES.size()):
			address_start[i] = rig.get_bone_pose_rotation(ids[RIG_BONES[i]])
		address_hip = rig.get_bone_pose_position(ids["Hips"])
		address_bat = pose("RightHand") * flame_bat.transform
		was_address = true
		starts_from_address = false
		return
	if was_address:
		was_address = false
		starts_from_address = dt > 0.0 and clip.begins_with("bat_") and not address_start.is_empty()
	if role == "batter":
		flame_bat.transform = Transform3D(BAT_BASIS.scaled(Vector3.ONE * BAT_SCALE), BAT_POS)
	var guard := role == "batter" and (clip.begins_with("bat_idle") or clip in ["bat_backup_ready", "bat_tap", "bat_guard"])
	var field_ready := role in ["fielder", "bowler"] and clip in ["keeper_ready", "field_set", "field_brake"]
	sample_gait(dt, clip, guard)
	var low_catch := role == "keeper" and ("keeper_take" in clip or "catch" in clip or "scoop" in clip or "gather" in clip)
	var drive := 0.0
	if role == "batter" and clip.ends_with("drive"):
		var t := ap.current_animation_position
		drive = smoothstep(.14, .27, t) * (1.0 - smoothstep(.35, .68, t))
	var source_hip := old("hips")
	var root_rest: Transform3D = rest["Hips"]
	var h := root_rest.origin
	var ratio := legacy.scale.y / skin_scene.scale.y
	h.y += -.076 if low_catch else (source_hip.origin.y - Chars.Teen.JOINT["hips"].y) * ratio * (.12 if guard else (.23 if field_ready else lerpf(1.0, .56, drive)))
	# Zero horizontal root motion. All run-up and chasing comes from gameplay.
	rig.set_bone_pose_position(ids["Hips"], h)
	var hip_turn := Basis(Vector3.UP, -.31) if guard else (Basis.IDENTITY if low_catch else source_hip.basis)
	var torso_turn := Basis(Vector3.UP, -.43) * Basis(Vector3.RIGHT, .126) if guard else (Basis(Vector3.RIGHT, .19) if low_catch else old("spine").basis)
	if field_ready:
		torso_turn = Basis(Vector3.RIGHT, .15)
	if gait_weight > .001:
		var lean := Basis(Vector3.RIGHT, lerpf(.08, .27, gait_run)) * Basis(Vector3.FORWARD, sin(gait_phase * TAU) * .052)
		if guard:
			lean = Basis(Vector3.UP, -.29) * Basis(Vector3.RIGHT, .14)
		torso_turn = torso_turn.slerp(lean, gait_weight).orthonormalized()
	if drive > .001:
		torso_turn = Basis(Vector3.RIGHT, .18 * drive) * torso_turn
	put("Hips", hip_turn * root_rest.basis)
	put("Spine1", torso_turn * (rest["Spine1"] as Transform3D).basis)
	put("Head", old("head").basis * (rest["Head"] as Transform3D).basis)
	if guard:
		look_to_bowler()
	for sides in ARM_MAP:
		var s: String = sides[0]
		var old_side: String = sides[1]
		var up := old("sh" + old_side)
		var el := old("el" + old_side)
		var wr := old("wr" + old_side)
		# Start from a stable rest on every sample, avoiding accumulated roll.
		put(s + "Arm", old("spine").basis * (rest[s + "Arm"] as Transform3D).basis)
		var arm := el.origin - up.origin
		var forearm := wr.origin - el.origin
		if role in ["bowler", "fielder"] and gait_weight > .001:
			var swing := sin(gait_phase * TAU) * (1.0 if s == "Left" else -1.0)
			var pump := gait_direction * swing
			arm = arm.normalized().lerp(Vector3(0.13 * (1.0 if s == "Left" else -1.0), -.91, 0.0) + pump * lerpf(.27, .69, gait_run), gait_weight)
			forearm = forearm.normalized().lerp(Vector3(0, lerpf(-.82, -.52, gait_run), lerpf(.20, .66, gait_run)) + pump * .61, gait_weight)
		point_bone(s + "Arm", s + "ForeArm", arm)
		rig.set_bone_pose_rotation(ids[s + "ForeArm"], rig.get_bone_rest(ids[s + "ForeArm"]).basis.get_rotation_quaternion())
		point_bone(s + "ForeArm", s + "Hand", forearm)
		rig.set_bone_pose_rotation(ids[s + "Hand"], rig.get_bone_rest(ids[s + "Hand"]).basis.get_rotation_quaternion())
		var hip := old("hip" + old_side)
		var knee := old("kn" + old_side)
		put(s + "UpLeg", hip_turn * (rest[s + "UpLeg"] as Transform3D).basis)
		var stance_sign := -1.0 if s == "Right" else 1.0
		var thigh := Vector3(.14 * stance_sign, -.98, .18 + .09 * stance_sign) if guard or field_ready else knee.origin - hip.origin
		if guard:
			thigh = Vector3(.083 * stance_sign, -.994, .071 + .027 * stance_sign)
		if low_catch:
			thigh = Vector3(.34 * stance_sign, -.70, .68)
		if drive > .001:
			var front := Vector3(.19 * stance_sign, -.9, .51 if s == "Left" else -.26)
			thigh = thigh.normalized().lerp(front.normalized(), drive * .73)
		point_bone(s + "UpLeg", s + "Leg", thigh)
		rig.set_bone_pose_rotation(ids[s + "Leg"], rig.get_bone_rest(ids[s + "Leg"]).basis.get_rotation_quaternion())
		var shin := Vector3(.09 * stance_sign, -.98, -.19 + .075 * stance_sign) if guard or field_ready else -knee.basis.y
		if guard:
			shin = Vector3(.066 * stance_sign, -.995, -.073 + .021 * stance_sign)
		if low_catch:
			shin = Vector3(.06 * stance_sign, -.88, -.42)
		if drive > .001:
			var lower := Vector3(.09 * stance_sign, -.98, -.21 if s == "Left" else -.05)
			shin = shin.normalized().lerp(lower.normalized(), drive * .73)
		point_bone(s + "Leg", s + "Foot", shin)
		var tilt := Quaternion(Vector3.UP, -.39) if guard else Quaternion.IDENTITY.slerp(knee.basis.get_rotation_quaternion(), .26)
		if low_catch:
			tilt = Quaternion(Vector3.UP, .16 * stance_sign)
		put(s + "Foot", Basis(tilt) * (rest[s + "Foot"] as Transform3D).basis)
	# Ground the lowest foot relative to the actor, retaining actor-driven jumps.
	var floor_motion := minf(pose("LeftToeBase").origin.y - (rest["LeftToeBase"] as Transform3D).origin.y, pose("RightToeBase").origin.y - (rest["RightToeBase"] as Transform3D).origin.y)
	h.y -= clampf(floor_motion, -.18, .11)
	rig.set_bone_pose_position(ids["Hips"], h)
	if gait_weight > .001:
		var standing: Vector3 = root_rest.origin
		standing.y -= lerpf(.033, .061, gait_run) + cos(gait_phase * TAU * 2.0) * lerpf(.008, .018, gait_run)
		standing += Vector3.RIGHT * (sin(gait_phase * TAU) * .023 * gait_side)
		h = h.lerp(standing, gait_weight)
		rig.set_bone_pose_position(ids["Hips"], h)
		footstep("Left", h, guard)
		footstep("Right", h, guard)
	if role == "batter":
		var old_bat: Node3D = actor.get_meta("bat")
		flame_bat.visible = old_bat.visible
		if flame_bat.visible:
			var strike := Chars.bat_transform(actor)
			var local := rig.global_transform.affine_inverse() * (strike * Chars.Teen.BLADE_CENTER)
			var turn := rig.global_basis.orthonormalized().inverse() * strike.basis.orthonormalized() * BLADE_ALIGN
			if guard:
				# A quiet, upright cricket guard, with the bat poised low and the
				# bat forward of the pad. This never changes the physics blade.
				var beat := ap.current_animation_position
				var lift := 0.0
				var touch_ground := 0.0
				if clip == "bat_tap":
					for mark: float in Chars.Teen.BAT_TAP_MARKS:
						lift = maxf(lift, smoothstep(mark - .19, mark - .10, beat) * (1.0 - smoothstep(mark - .10, mark, beat)))
						touch_ground = maxf(touch_ground, 1.0 - smoothstep(.0, .085, absf(beat - mark)))
				var step_lift := gait_weight * (.033 + .016 * sin(TAU * gait_phase))
				touch_ground *= 1.0 - gait_weight
				lean_with_feet_planted(Vector3(0.0, -.092 * touch_ground, .037 * touch_ground))
				local = Vector3(.230 + gait_weight * .035, .114 + .006 * sin(beat * 3.2) + .190 * lift + step_lift, .215 - .026 * touch_ground)
				turn = Basis(Vector3.FORWARD, -.12 - gait_weight * .12 + .22 * lift) * Basis(Vector3.RIGHT, -.10) * Basis(Vector3.UP, .32)
			elif gait_weight > .001:
				# Carry the visible bat in both hands on the run, instead of
				# retargeting the legacy plate swinging through the pads.
				var carry := Vector3(.16, .38 + sin(TAU * gait_phase) * .035, .32)
				local = local.lerp(carry, gait_weight)
				turn = turn.slerp(Basis(Vector3.FORWARD, -.93) * Basis(Vector3.RIGHT, -.20), gait_weight).orthonormalized()
			var wrist_turn := (turn * BAT_BASIS.inverse()).orthonormalized()
			var attachment := BAT_POS + BAT_BASIS * (BLADE_CENTER * BAT_SCALE)
			var wrist := local - wrist_turn * attachment
			var hand_gap := BAT_POS + BAT_BASIS * Vector3(0.0, .10 * BAT_SCALE, 0.0)
			var lead := wrist + wrist_turn * hand_gap
			var lean := deficit("Right", wrist)
			lean += deficit("Left", lead) * .55
			if guard:
				lean.y = maxf(lean.y, -.023)
				lean = lean.limit_length(.061 + gait_weight * .082)
			elif drive > .001:
				lean.y = maxf(lean.y, lerpf(-.19, -.07, drive))
			lean_with_feet_planted(lean.limit_length(.17 if guard else .23))
			var right_elbow := pose("RightForeArm").origin + (Vector3(-.22, -.13, .16) if guard else Vector3(-.12, -.10, .05))
			fit_arm("Right", wrist, wrist_turn, true, right_elbow)
			var handle := pose("RightHand") * (BAT_POS + BAT_BASIS * Vector3(0.0, .10 * BAT_SCALE, 0.0))
			var left_elbow := pose("LeftForeArm").origin + (Vector3(.22, -.20, .15) if guard else Vector3(.20, -.17, .03))
			fit_arm("Left", handle, wrist_turn, true, left_elbow)
	else:
		var firing := role == "bowler" and Chars.Teen.BOWL_ACTIONS.has(clip.trim_prefix("bowl_"))
		var collecting := "keeper_take" in clip or "catch" in clip or "scoop" in clip or "gather" in clip
		var visible_ball := is_instance_valid(logical_ball) and logical_ball.visible
		var amount := 1.0 if visible_ball or firing else (0.8 if collecting else 0.0)
		reach_weight = move_toward(reach_weight, amount, dt * 20.0) if dt > 0.0 else amount
		if role == "keeper":
			# Leave a visible gap in guard. Step the visual shell in as the
			# unchanged catch logic takes over, so the ball meets the gloves.
			position = Vector3(-KEEPER_SIDE, 0.0, -KEEPER_DEPTH) * (1.0 - reach_weight * .82)
		if is_instance_valid(logical_ball):
			var point := legacy.global_transform * old("wrR") * logical_ball.position
			grip_gloves(reach_weight, point)
			if low_catch:
				var flight_ball := actor.get_parent().get("ball") as Node3D
				watch_catch(flight_ball.global_position if not visible_ball and flight_ball and flight_ball.visible else point, 1.0)
			if hand_visual_ball:
				hand_visual_ball.visible = visible_ball
				if role == "keeper" and visible_ball:
					# This marker is presentation only; catches, throw paths and
					# release origins still query the hidden legacy hand marker.
					var l := pose("LeftHand") * Vector3(0.0, .067, 0.0)
					var r := pose("RightHand") * Vector3(0.0, .067, 0.0)
					hand_visual_ball.global_position = rig.global_transform * ((l + r) * .5 + Vector3(0.0, .008, .033))
				else:
					hand_visual_ball.global_position = point
	if starts_from_address:
		var settle := smoothstep(0.0, .12, ap.current_animation_position)
		if settle >= 1.0 or not clip.begins_with("bat_"):
			starts_from_address = false
		else:
			var swing_bat := pose("RightHand") * flame_bat.transform
			for i in range(RIG_BONES.size()):
				var bone: int = ids[RIG_BONES[i]]
				rig.set_bone_pose_rotation(bone, address_start[i].slerp(rig.get_bone_pose_rotation(bone), settle))
			rig.set_bone_pose_position(ids["Hips"], address_hip.lerp(rig.get_bone_pose_position(ids["Hips"]), settle))
			flame_bat.transform = pose("RightHand").affine_inverse() * address_bat.interpolate_with(swing_bat, settle)
	if role == "batter" and flame_bat.visible:
		var actor_body := pose("Spine1").basis.orthonormalized()
		hold_bat(pose("RightHand") * flame_bat.transform, actor_body)
	rig.force_update_all_bone_transforms()
