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
		for a in LOOPING:
			if ap.has_animation(a):
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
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
		_clear_oneshot(k, ap)
		ap.play(clip, 0.12, speed)
		if start > 0.0:
			ap.seek(start, true)

# play a one-shot clip at its impact moment (crossfade in), used when the ball meets the bat
static func play_at(k: Node3D, clip: String, speed: float, start: float):
	if not k or not k.has_meta("anim"):
		return
	var ap: AnimationPlayer = k.get_meta("anim")
	if ap.has_animation(clip):
		_clear_oneshot(k, ap)
		ap.play(clip, 0.07, speed)
		ap.seek(start, true)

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
