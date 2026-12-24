extends Node3D
## Render-only Mixamo skin. The legacy rig is the authoring/physics rig:
## nothing in this node can move a gameplay actor, the hit zone, or the ball.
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

var hand_visual_ball: MeshInstance3D
var logical_ball: MeshInstance3D
var reach_weight := 0.0
var far_pose_clock := 0.0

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
		if role == "keeper":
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
	var guard := role == "batter" and (clip.begins_with("bat_idle") or clip == "bat_backup_ready")
	var low_catch := role == "keeper" and ("keeper_take" in clip or "catch" in clip or "scoop" in clip or "gather" in clip)
	var drive := 0.0
	if role == "batter" and clip.ends_with("drive"):
		var t := ap.current_animation_position
		drive = smoothstep(.14, .27, t) * (1.0 - smoothstep(.35, .68, t))
	var source_hip := old("hips")
	var root_rest: Transform3D = rest["Hips"]
	var h := root_rest.origin
	var ratio := legacy.scale.y / skin_scene.scale.y
	h.y += -.076 if low_catch else (source_hip.origin.y - Chars.Teen.JOINT["hips"].y) * ratio * (.40 if guard else lerpf(1.0, .56, drive))
	# Zero horizontal root motion. All run-up and chasing comes from gameplay.
	rig.set_bone_pose_position(ids["Hips"], h)
	var hip_turn := Basis(Vector3.UP, -.38) if guard else (Basis.IDENTITY if low_catch else source_hip.basis)
	var torso_turn := Basis(Vector3.UP, -.52) * Basis(Vector3.RIGHT, .30) if guard else (Basis(Vector3.RIGHT, .19) if low_catch else old("spine").basis)
	if drive > .001:
		torso_turn = Basis(Vector3.RIGHT, .18 * drive) * torso_turn
	put("Hips", hip_turn * root_rest.basis)
	put("Spine1", torso_turn * (rest["Spine1"] as Transform3D).basis)
	put("Head", old("head").basis * (rest["Head"] as Transform3D).basis)
	for sides in ARM_MAP:
		var s: String = sides[0]
		var old_side: String = sides[1]
		var up := old("sh" + old_side)
		var el := old("el" + old_side)
		var wr := old("wr" + old_side)
		# Start from a stable rest on every sample, avoiding accumulated roll.
		put(s + "Arm", old("spine").basis * (rest[s + "Arm"] as Transform3D).basis)
		point_bone(s + "Arm", s + "ForeArm", el.origin - up.origin)
		rig.set_bone_pose_rotation(ids[s + "ForeArm"], rig.get_bone_rest(ids[s + "ForeArm"]).basis.get_rotation_quaternion())
		point_bone(s + "ForeArm", s + "Hand", wr.origin - el.origin)
		rig.set_bone_pose_rotation(ids[s + "Hand"], rig.get_bone_rest(ids[s + "Hand"]).basis.get_rotation_quaternion())
		var hip := old("hip" + old_side)
		var knee := old("kn" + old_side)
		put(s + "UpLeg", hip_turn * (rest[s + "UpLeg"] as Transform3D).basis)
		var stance_sign := -1.0 if s == "Right" else 1.0
		var thigh := Vector3(.14 * stance_sign, -.98, .18 + .09 * stance_sign) if guard else knee.origin - hip.origin
		if low_catch:
			thigh = Vector3(.34 * stance_sign, -.70, .68)
		if drive > .001:
			var front := Vector3(.19 * stance_sign, -.9, .51 if s == "Left" else -.26)
			thigh = thigh.normalized().lerp(front.normalized(), drive * .73)
		point_bone(s + "UpLeg", s + "Leg", thigh)
		rig.set_bone_pose_rotation(ids[s + "Leg"], rig.get_bone_rest(ids[s + "Leg"]).basis.get_rotation_quaternion())
		var shin := Vector3(.09 * stance_sign, -.98, -.19 + .075 * stance_sign) if guard else -knee.basis.y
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
				var breath := sin(ap.current_animation_position * 3.2) * .006
				local = Vector3(.227, .208 + breath, .173)
				turn = Basis(Vector3.FORWARD, -.67) * Basis(Vector3.RIGHT, .15) * Basis(Vector3.UP, .34)
			var wrist_turn := (turn * BAT_BASIS.inverse()).orthonormalized()
			var attachment := BAT_POS + BAT_BASIS * (BLADE_CENTER * BAT_SCALE)
			var wrist := local - wrist_turn * attachment
			var hand_gap := BAT_POS + BAT_BASIS * Vector3(0.0, .10 * BAT_SCALE, 0.0)
			var lead := wrist + wrist_turn * hand_gap
			var lean := deficit("Right", wrist)
			lean += deficit("Left", lead) * .55
			if guard:
				lean.y = maxf(lean.y, -.052)
			elif drive > .001:
				lean.y = maxf(lean.y, lerpf(-.19, -.07, drive))
			lean_with_feet_planted(lean.limit_length(.17 if guard else .23))
			fit_arm("Right", wrist, wrist_turn, true, pose("RightForeArm").origin + Vector3(-.12, -.10, .05))
			var handle := pose("RightHand") * (BAT_POS + BAT_BASIS * Vector3(0.0, .10 * BAT_SCALE, 0.0))
			fit_arm("Left", handle, wrist_turn, true, pose("LeftForeArm").origin + Vector3(.20, -.17, .03))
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
	rig.force_update_all_bone_transforms()
