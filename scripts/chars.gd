extends RefCounted
# Rooftop XI character rig (glb from branch aarav-3d). Visual only.
# make(i, cap) -> Node3D with meta "chars"=true. Recolor by material name. Clips: idle swing run bowl catch keeper_ready.
const GLB = "res://character/rooftop-char.glb"
const SKINS = [Color(0.78, 0.55, 0.38), Color(0.62, 0.42, 0.28), Color(0.88, 0.68, 0.50), Color(0.50, 0.33, 0.22), Color(0.72, 0.50, 0.34), Color(0.93, 0.74, 0.58)]
const HAIRS = [Color(0.10, 0.07, 0.06), Color(0.25, 0.14, 0.08), Color(0.05, 0.04, 0.04), Color(0.35, 0.22, 0.10)]
const HAIR_NODES = ["hair_mop", "hair_braid", "hair_headband", "hair_wavy", "hair_cap"]
const LOOPING = ["idle", "run", "keeper_ready"]
const SCALE = 2.0
static var scene: PackedScene
static var counter := 0
static var hair_counter := 0  # #136: non-cap hair cycles per kid made, not by global index, so every squad shows all four styles

const Teen = preload("res://scripts/teen.gd")
const USE_TEEN = true

static var legacy_libraries := {}

static func shared_libraries(ap: AnimationPlayer):
	for label in ap.get_animation_library_list():
		var original := ap.get_animation_library(label)
		var key := original.resource_path if not original.resource_path.is_empty() else str(label)
		if not legacy_libraries.has(key):
			# Import normalization happens once; don't mutate the GLB resource per instance.
			var lib := AnimationLibrary.new()
			for id in original.get_animation_list():
				var animation := original.get_animation(id)
				if id in LOOPING:
					animation = animation.duplicate()
					animation.loop_mode = Animation.LOOP_LINEAR
				lib.add_animation(id,animation)
			legacy_libraries[key] = lib
		ap.remove_animation_library(label)
		ap.add_animation_library(label,legacy_libraries[key])

static func available() -> bool:
	if USE_TEEN:
		return true
	if scene == null:
		scene = load(GLB)
	return scene != null

static func make(cap := false, hair_kind := "") -> Node3D:
	if not available():
		return null
	var i = counter
	counter += 1
	if USE_TEEN:
		var tr = Node3D.new()
		var tskin = SKINS[i % SKINS.size()]  # #135: round-robin so all six tones show evenly (the old stride skipped half)
		var thair = HAIRS[i % HAIRS.size()]
		var hk = hair_kind
		if not cap and hk == "":
			hk = ["hair_mop", "hair_braid", "hair_headband", "hair_wavy"][hair_counter % 4]
			hair_counter += 1
		var tm: Node3D = Teen.make(i, cap, hk, tskin, thair)
		tm.scale = Vector3(Teen.SCALE, Teen.SCALE, Teen.SCALE) * (0.94 + (i % 4) * 0.04)  # #126: kid heights vary a little
		tr.add_child(tm)
		tr.set_meta("chars", true)
		tr.set_meta("teen", true)
		tr.set_meta("i", i)
		tr.set_meta("model", tm)
		tr.set_meta("anim", tm.get_meta("anim"))
		tr.set_meta("bat", tm.get_meta("bat_node"))
		tr.set_meta("gloves", null)
		play(tr, "idle", 1.0, randf() * 2.0)
		return tr
	var root = Node3D.new()
	var c: Node3D = scene.instantiate()
	c.scale = Vector3(SCALE, SCALE, SCALE)
	root.add_child(c)
	root.set_meta("chars", true)
	root.set_meta("model", c)
	var skel: Node = c.find_child("Skeleton3D", true, false)
	for n in ["skin_swatches"]:
		var s = c.find_child(n, true, false)
		if s: s.visible = false
	var kind = hair_kind
	if kind == "":
		kind = "hair_cap" if cap else ["hair_mop", "hair_braid", "hair_headband", "hair_wavy"][i % 4]
	for h in HAIR_NODES:
		var hn = c.find_child(h, true, false)
		if hn: hn.visible = (h == kind)
	var g = c.find_child("glasses", true, false)
	if g: g.visible = (i % 5 == 2)
	var kg = c.find_child("keeper_gloves", true, false)
	if kg: kg.visible = false
	var bt = c.find_child("bat", true, false)
	if bt: bt.visible = false
	root.set_meta("bat", bt)
	root.set_meta("gloves", kg)
	var skin = SKINS[(i + 2) % SKINS.size()]  # #135: offset round-robin so kids do not mirror the teen tones
	var hair = HAIRS[i % HAIRS.size()]
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		for s in range(mi.mesh.get_surface_count()):
			var src = mi.get_active_material(s)
			if src:
				var d = src.duplicate()
				mi.set_surface_override_material(s, d)
				match src.resource_name:
					"skin": d.albedo_color = skin
					"hair": d.albedo_color = hair
	var ap: AnimationPlayer = c.find_child("AnimationPlayer", true, false)
	if ap:
		shared_libraries(ap)
		root.set_meta("anim", ap)
		play(root, "idle", 1.0, randf() * 2.0)
	return root

static func play(k: Node3D, clip: String, speed := 1.0, start := 0.0):
	if not k or not k.has_meta("anim"):
		return
	var ap: AnimationPlayer = k.get_meta("anim")
	if clip == "idle" and k.has_meta("idle_alias"):
		clip = k.get_meta("idle_alias")
	if ap.has_animation(clip):
		if start <= 0.0 and ap.is_playing() and ap.current_animation == clip and ap.get_animation(clip).loop_mode != Animation.LOOP_NONE and ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE and is_equal_approx(ap.get_playing_speed(),speed):
			return
		_clear_oneshot(k, ap)
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		ap.play(clip, 0.12, speed)
		if start > 0.0:
			ap.seek(start, true)

# Start an externally clocked clip. Sample its authored pose without a paused crossfade.
static func play_controlled(k: Node3D, clip: String):
	if not k or not k.has_meta("anim"):
		return
	var ap: AnimationPlayer = k.get_meta("anim")
	if ap.has_animation(clip):
		_clear_oneshot(k, ap)
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		ap.play(clip, 0.0, 0.0)
		ap.advance(0.0)
		ap.seek(0.0, true)

# BoneAttachment transforms may lag one frame behind a manually sampled clip.
static func bat_transform(k: Node3D) -> Transform3D:
	var model: Node3D = k.get_meta("model")
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	var bat: Node3D = k.get_meta("bat")
	return model.global_transform * sk.get_bone_global_pose(sk.find_bone("elR")) * bat.transform

static func blade_contact(k: Node3D, center: Vector3, radius: float) -> Dictionary:
	var blade := bat_transform(k)
	var local := blade.affine_inverse() * center - Teen.BLADE_CENTER
	var half := Teen.BLADE_SIZE * 0.5
	var spot := local.clamp(-half, half)
	var world := blade * (Teen.BLADE_CENTER + spot)
	return {"point": world, "distance": center.distance_to(world), "touch": center.distance_squared_to(world) <= radius * radius, "across": local.x / half.x, "along": local.z / half.z}

static func field_hand_to(k: Node3D, goal: Vector3, weight: float):
	var model: Node3D = k.get_meta("model")
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	var hb: Node3D = model.get_meta("hand_ball")
	var elbow_id := sk.find_bone("elR")
	var shoulder_id := sk.find_bone("shR")
	var elbow := sk.get_bone_global_pose(elbow_id)
	var wrist := elbow * Vector3(0, -0.30, 0)
	var world_goal := model.global_transform.affine_inverse() * goal
	world_goal -= elbow.basis * (hb.position - Vector3(0, -0.30, 0))
	_fit_wrist(sk, shoulder_id, elbow_id, wrist.lerp(world_goal, weight), Basis.IDENTITY, null)
	sk.force_update_all_bone_transforms()

static func pad_touch(k: Node3D, center: Vector3, radius: float) -> bool:
	var model: Node3D = k.get_meta("model")
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	for pad: MeshInstance3D in model.get_meta("pad_nodes"):
		var bone_id := sk.find_bone(pad.get_parent().bone_name)
		var pose := model.global_transform * sk.get_bone_global_pose(bone_id) * pad.transform
		var local := pose.affine_inverse() * center
		var half: Vector3 = pad.mesh.size * 0.5
		if center.distance_squared_to(pose * local.clamp(-half, half)) <= radius * radius:
			return true
	return false

# Move the visible grip to the same ball the physics sees. Use fixed-length
# shoulder/elbow bones and let the hips lend a short, bounded reach adjustment.
static func guide_blade(k: Node3D, ball_goal: Vector3, weight: float, reverse_grip: bool):
	if weight <= 0.0:
		return
	var model: Node3D = k.get_meta("model")
	var sk: Skeleton3D = model.get_node("Skeleton3D")
	var bat: Node3D = k.get_meta("bat")
	var hips_id := sk.find_bone("hips")
	var el_id := sk.find_bone("elR")
	var sh_id := sk.find_bone("shR")
	var lead_el := sk.find_bone("elL")
	var lead_sh := sk.find_bone("shL")
	var inverse := model.global_transform.affine_inverse()
	var authored := sk.get_bone_global_pose(el_id) * bat.transform
	var shift := inverse * ball_goal - authored * Teen.BLADE_CENTER
	var normal := authored.basis.y.normalized()
	# Contact is on the incoming face, not through the center of the blade.
	if (model.global_transform.basis * normal).z > 0.0:
		normal = -normal
	shift -= normal * (0.16 / model.global_transform.basis.x.length() + Teen.BLADE_SIZE.y * 0.5 - 0.005)
	var body := Vector3(shift.x * 0.72, shift.y * 0.58, shift.z * 0.58).clamp(Vector3(-0.68, -0.37, -0.42), Vector3(0.68, 0.29, 0.42))
	sk.set_bone_pose_position(hips_id, sk.get_bone_pose_position(hips_id) + body * weight)
	var wrist := authored.origin + shift * weight
	var rotation := authored.basis.orthonormalized()
	_fit_wrist(sk, sh_id, el_id, wrist, rotation, bat)
	var grip := sk.get_bone_global_pose(el_id) * bat.transform
	var leading := grip.origin + grip.basis.z * (-0.075 if reverse_grip else 0.075)
	var original := sk.get_bone_global_pose(lead_el) * Vector3(0, -0.30, 0)
	_fit_wrist(sk, lead_sh, lead_el, original.lerp(leading, weight), Basis.IDENTITY, null)
	sk.force_update_all_bone_transforms()

static func _fit_wrist(sk: Skeleton3D, sh_id: int, el_id: int, wrist: Vector3, blade_basis: Basis, bat: Node3D):
	var shoulder := sk.get_bone_global_pose(sh_id)
	var elbow := sk.get_bone_global_pose(el_id)
	var dp := wrist - shoulder.origin
	if dp.length_squared() < 0.000001:
		return
	var upper := (elbow.origin - shoulder.origin).length()
	var lower := 0.30
	var axis := dp.normalized()
	var dist := clampf(dp.length(), 0.067, upper + lower - 0.003)
	var projection := (upper * upper + dist * dist - lower * lower) / (2.0 * dist)
	var upper_authored := (elbow.origin - shoulder.origin).normalized()
	var side := (upper_authored - axis * upper_authored.dot(axis)).normalized()
	if side.length_squared() < 0.5:
		side = axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	var upper_goal := (axis * projection + side * sqrt(maxf(0.0, upper * upper - projection * projection))).normalized()
	var shoulder_goal := Basis(Quaternion(upper_authored, upper_goal)) * shoulder.basis
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(sh_id))
	sk.set_bone_pose_rotation(sh_id, (parent.basis.inverse() * shoulder_goal).get_rotation_quaternion())
	var elbow_new := sk.get_bone_global_pose(el_id)
	var lower_goal := (shoulder.origin + axis * dist - elbow_new.origin).normalized()
	var elbow_goal := Basis(Quaternion(-elbow_new.basis.y.normalized(), lower_goal)) * elbow_new.basis
	sk.set_bone_pose_rotation(el_id, (shoulder_goal.inverse() * elbow_goal).get_rotation_quaternion())
	if bat:
		bat.basis = (elbow_goal.inverse() * blade_basis).orthonormalized()

static func _clear_oneshot(k: Node3D, ap: AnimationPlayer):
	var prev: Callable = k.get_meta("oneshot_callback", Callable())
	if prev.is_valid() and ap.animation_finished.is_connected(prev):
		ap.animation_finished.disconnect(prev)
	k.remove_meta("oneshot_callback")

static func play_oneshot_then_idle(k: Node3D, clip: String, then := "idle", speed := 1.0):
	if not k or not k.has_meta("anim"):
		return
	var ap: AnimationPlayer = k.get_meta("anim")
	if not ap.has_animation(clip):
		return
	play(k, clip, speed)
	var done := _oneshot_done.bind(ap, k, clip, then)
	k.set_meta("oneshot_callback", done)
	ap.animation_finished.connect(done, CONNECT_ONE_SHOT)

static func _oneshot_done(_n: StringName, ap: AnimationPlayer, k: Node3D, clip: String, then: String):
	if is_instance_valid(k) and is_instance_valid(ap):
		k.remove_meta("oneshot_callback")
		if String(_n) == clip:
			play(k, then, 1.0, randf() * 0.4)

static func set_role(k: Node3D, role: String):
	if not k.has_meta("chars"):
		return
	if k.has_meta("teen"):
		var tm: Node3D = k.get_meta("model")
		var bt0 = k.get_meta("bat")
		if bt0: bt0.visible = (role == "bat")
		for g in tm.get_meta("glove_nodes"):
			g.visible = (role == "keeper")
		if tm.has_meta("pad_nodes"):
			for p in tm.get_meta("pad_nodes"):
				p.visible = (role == "bat" or role == "keeper")  # #129: the keeper pads up too
				p.material_override.albedo_color = Color(0.55, 0.72, 0.85) if role == "keeper" else Color(0.92, 0.93, 0.9)  # #129: slate blue vs batter white
		if role == "bat":
			k.set_meta("idle_alias", ["bat_idle", "bat_idle_open", "bat_idle_crouch"][int(k.get_meta("i", 0)) % 3])  # #112: stance variety per kid
			play(k, "idle")
		elif role == "keeper":
			k.set_meta("idle_alias", "keeper_ready")
			play(k, "keeper_ready")
		return
	var bt = k.get_meta("bat")
	if bt: bt.visible = (role == "bat")
	var gl = k.get_meta("gloves")
	if gl: gl.visible = (role == "keeper")
	if role == "keeper":
		play(k, "keeper_ready")

static func apply_kit(k: Node3D, kit: Dictionary):
	if k.has_meta("teen"):
		Teen.apply_kit(k.get_meta("model"), kit)
		return
	var c: Node3D = k.get_meta("model")
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("chest_logo"):
			var lm = StandardMaterial3D.new()
			lm.albedo_color = kit["badge"]
			lm.emission_enabled = true
			lm.emission = kit["badge"]
			lm.emission_energy_multiplier = 0.4
			mi.material_override = lm
			continue
		for s in range(mi.mesh.get_surface_count()):
			var m = mi.get_surface_override_material(s)
			if m == null:
				continue
			var nm = mi.mesh.surface_get_material(s).resource_name if mi.mesh.surface_get_material(s) else ""
			match nm:
				"team_primary": m.albedo_color = kit["shirt"]
				"team_secondary": m.albedo_color = kit["stripe"]
				"pants": m.albedo_color = kit["pants"]
